import crypto from "node:crypto";

const PROJECT_ID =
  process.env.GOOGLE_CLOUD_PROJECT ||
  process.env.GCLOUD_PROJECT ||
  "natural-outlet-t4flp";
const DATABASE_ID = process.env.FIRESTORE_DATABASE_ID || "islam-stats-db";
const FIRESTORE_BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE_ID}`;
const DOCS_BASE = `${FIRESTORE_BASE}/documents`;
const DB_DOC_PREFIX = `projects/${PROJECT_ID}/databases/${DATABASE_ID}/documents`;
const FCM_SEND_URL = `https://fcm.googleapis.com/v1/projects/${PROJECT_ID}/messages:send`;
const METADATA_TOKEN_URL =
  "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token";

export const FCM_TOPIC_ALL = "islam_all_users";

export const ALLOWED_ADHKAR_CATEGORIES = new Set([
  "morning",
  "evening",
  "after_prayer",
  "sleep",
  "waking",
  "dynamic",
]);

let cachedToken = null;
let cachedTokenExpMs = 0;

async function getAccessToken() {
  if (process.env.GOOGLE_TEST_TOKEN) {
    return process.env.GOOGLE_TEST_TOKEN;
  }
  const now = Date.now();
  if (cachedToken && now < cachedTokenExpMs - 60_000) {
    return cachedToken;
  }
  const res = await fetch(METADATA_TOKEN_URL, {
    headers: { "Metadata-Flavor": "Google" },
  });
  if (!res.ok) {
    throw new Error(`Metadata token error ${res.status}`);
  }
  const data = await res.json();
  cachedToken = data.access_token;
  cachedTokenExpMs = now + (data.expires_in || 3000) * 1000;
  return cachedToken;
}

async function fsRequest(url, options = {}) {
  const token = await getAccessToken();
  const res = await fetch(url, {
    ...options,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      ...(options.headers || {}),
    },
  });
  return res;
}

function toFsValue(val) {
  if (val === null || val === undefined) return { nullValue: null };
  if (typeof val === "boolean") return { booleanValue: val };
  if (typeof val === "number") {
    return Number.isInteger(val)
      ? { integerValue: String(val) }
      : { doubleValue: val };
  }
  if (typeof val === "string") return { stringValue: val };
  if (Array.isArray(val)) {
    return { arrayValue: { values: val.map(toFsValue) } };
  }
  if (typeof val === "object") {
    const fields = {};
    for (const [k, v] of Object.entries(val)) {
      if (v !== undefined) fields[k] = toFsValue(v);
    }
    return { mapValue: { fields } };
  }
  return { stringValue: String(val) };
}

function fromFsValue(v) {
  if (!v || typeof v !== "object") return null;
  if ("nullValue" in v) return null;
  if ("booleanValue" in v) return Boolean(v.booleanValue);
  if ("integerValue" in v) return Number.parseInt(v.integerValue, 10) || 0;
  if ("doubleValue" in v) return Number(v.doubleValue) || 0;
  if ("stringValue" in v) return v.stringValue;
  if ("timestampValue" in v) return v.timestampValue;
  if ("arrayValue" in v) {
    return (v.arrayValue?.values || []).map(fromFsValue);
  }
  if ("mapValue" in v) {
    const out = {};
    for (const [k, val] of Object.entries(v.mapValue?.fields || {})) {
      out[k] = fromFsValue(val);
    }
    return out;
  }
  return null;
}

function docToObject(doc) {
  if (!doc || !doc.fields) return null;
  const id = String(doc.name || "").split("/").pop() || "";
  const out = { id };
  for (const [k, v] of Object.entries(doc.fields)) {
    out[k] = fromFsValue(v);
  }
  return out;
}

function objectToFields(obj) {
  const fields = {};
  for (const [k, v] of Object.entries(obj)) {
    if (v !== undefined) fields[k] = toFsValue(v);
  }
  return fields;
}

function makeDocId(prefix) {
  return `${prefix}_${Date.now().toString(36)}_${crypto.randomBytes(4).toString("hex")}`;
}

export async function getContentVersion() {
  const res = await fsRequest(`${DOCS_BASE}/meta/content_version`);
  if (res.status === 404) return 1;
  if (!res.ok) throw new Error(`Firestore read version error ${res.status}`);
  const doc = await res.json();
  return fromFsValue(doc.fields?.version) || 1;
}

export async function bumpContentVersion() {
  const res = await fsRequest(`${DOCS_BASE}:commit`, {
    method: "POST",
    body: JSON.stringify({
      writes: [
        {
          transform: {
            document: `${DB_DOC_PREFIX}/meta/content_version`,
            fieldTransforms: [
              { fieldPath: "version", increment: { integerValue: "1" } },
              { fieldPath: "updatedAt", setToServerValue: "REQUEST_TIME" },
            ],
          },
        },
      ],
    }),
  });
  if (!res.ok) {
    throw new Error(`Failed to bump content version (${res.status})`);
  }
  return getContentVersion();
}

export async function listDynamicAdhkar() {
  const res = await fsRequest(`${DOCS_BASE}/dynamic_adhkar?pageSize=200`);
  if (res.status === 404) return [];
  if (!res.ok) throw new Error(`Failed to list dynamic_adhkar (${res.status})`);
  const data = await res.json();
  const items = (data.documents || [])
    .map(docToObject)
    .filter(Boolean)
    .sort((a, b) => String(b.createdAt || "").localeCompare(String(a.createdAt || "")));
  return items;
}

export function validateDhikrInput(body) {
  const categoryId = String(body?.categoryId || "dynamic").trim();
  const safeCat = ALLOWED_ADHKAR_CATEGORIES.has(categoryId) ? categoryId : "dynamic";
  const text = String(body?.text || "").trim();
  if (text.length < 3 || text.length > 2000) {
    throw new Error("نص الذكر يجب أن يكون بين 3 و 2000 حرف");
  }
  const rawCount = Number.parseInt(String(body?.count ?? 1), 10);
  const count = Number.isFinite(rawCount) ? Math.min(1000, Math.max(1, rawCount)) : 1;
  const virtue = String(body?.virtue || "").trim().slice(0, 600);
  const reference = String(body?.reference || "").trim().slice(0, 200);
  const sendPush = Boolean(body?.sendPush);
  return { categoryId: safeCat, text, count, virtue, reference, sendPush };
}

export async function createDynamicDhikr(input, adminEmail) {
  const clean = validateDhikrInput(input);
  const id = makeDocId("dhk");
  const nowIso = new Date().toISOString();
  const record = {
    categoryId: clean.categoryId,
    text: clean.text,
    count: clean.count,
    virtue: clean.virtue,
    reference: clean.reference,
    createdBy: adminEmail,
    createdAt: nowIso,
    updatedAt: nowIso,
  };

  const res = await fsRequest(`${DOCS_BASE}/dynamic_adhkar/${encodeURIComponent(id)}`, {
    method: "PATCH",
    body: JSON.stringify({ fields: objectToFields(record) }),
  });
  if (!res.ok) {
    throw new Error(`Failed to save dhikr (${res.status})`);
  }
  const contentVersion = await bumpContentVersion();

  let fcmResult = null;
  if (clean.sendPush) {
    fcmResult = await sendTopicPushNotification({
      title: "ذكر جديد أُضيف إلى تطبيق إسلام",
      body: clean.text.length > 110 ? `${clean.text.slice(0, 107)}...` : clean.text,
      data: {
        type: "adhkar",
        categoryId: clean.categoryId,
        dhikrId: id,
      },
    });
  }

  return {
    item: { id, ...record },
    contentVersion,
    fcm: fcmResult,
  };
}

export async function updateDynamicDhikr(id, input, adminEmail) {
  if (!/^[a-zA-Z0-9_-]{3,80}$/.test(String(id || ""))) {
    throw new Error("معرّف الذكر غير صالح");
  }
  const clean = validateDhikrInput(input);
  const existingRes = await fsRequest(`${DOCS_BASE}/dynamic_adhkar/${encodeURIComponent(id)}`);
  if (existingRes.status === 404) {
    return null;
  }
  const existingDoc = existingRes.ok ? docToObject(await existingRes.json()) : null;
  const nowIso = new Date().toISOString();
  const record = {
    categoryId: clean.categoryId,
    text: clean.text,
    count: clean.count,
    virtue: clean.virtue,
    reference: clean.reference,
    createdBy: existingDoc?.createdBy || adminEmail,
    createdAt: existingDoc?.createdAt || nowIso,
    updatedAt: nowIso,
  };

  const res = await fsRequest(`${DOCS_BASE}/dynamic_adhkar/${encodeURIComponent(id)}`, {
    method: "PATCH",
    body: JSON.stringify({ fields: objectToFields(record) }),
  });
  if (!res.ok) {
    throw new Error(`Failed to update dhikr (${res.status})`);
  }
  const contentVersion = await bumpContentVersion();
  return { item: { id, ...record }, contentVersion };
}

export async function deleteDynamicDhikr(id) {
  if (!/^[a-zA-Z0-9_-]{3,80}$/.test(String(id || ""))) {
    throw new Error("معرّف الذكر غير صالح");
  }
  const res = await fsRequest(`${DOCS_BASE}/dynamic_adhkar/${encodeURIComponent(id)}`, {
    method: "DELETE",
  });
  if (!res.ok && res.status !== 404) {
    throw new Error(`Failed to delete dhikr (${res.status})`);
  }
  const contentVersion = await bumpContentVersion();
  return { ok: true, contentVersion };
}

export async function listAnnouncements(limit = 30) {
  const res = await fsRequest(`${DOCS_BASE}/admin_announcements?pageSize=${Math.min(100, limit)}`);
  if (res.status === 404) return [];
  if (!res.ok) throw new Error(`Failed to list announcements (${res.status})`);
  const data = await res.json();
  return (data.documents || [])
    .map(docToObject)
    .filter(Boolean)
    .sort((a, b) => String(b.createdAt || "").localeCompare(String(a.createdAt || "")))
    .slice(0, limit);
}

export async function sendTopicPushNotification({ title, body, data = {} }) {
  const safeData = {};
  for (const [k, v] of Object.entries(data || {})) {
    if (v !== undefined && v !== null) safeData[k] = String(v);
  }
  try {
    const res = await fsRequest(FCM_SEND_URL, {
      method: "POST",
      body: JSON.stringify({
        message: {
          topic: FCM_TOPIC_ALL,
          notification: {
            title: String(title || "").slice(0, 120),
            body: String(body || "").slice(0, 500),
          },
          android: {
            priority: "high",
            notification: {
              channel_id: "islam_admin_channel",
              sound: "default",
            },
          },
          data: safeData,
        },
      }),
    });
    if (!res.ok) {
      const errBody = await res.text().catch(() => "");
      return {
        sent: false,
        status: res.status,
        error: errBody.slice(0, 240),
      };
    }
    const respJson = await res.json().catch(() => ({}));
    return { sent: true, messageName: respJson.name || "" };
  } catch (err) {
    return { sent: false, error: err.message };
  }
}

export async function createAnnouncement(input, adminEmail) {
  const type = input?.type === "update" ? "update" : "general";
  const title = String(input?.title || "").trim();
  const body = String(input?.body || "").trim();
  const targetVersion = String(input?.targetVersion || "").trim().slice(0, 24);
  if (title.length < 2 || title.length > 120) {
    throw new Error("عنوان الإشعار يجب أن يكون بين 2 و 120 حرفاً");
  }
  if (body.length < 2 || body.length > 600) {
    throw new Error("نص الإشعار يجب أن يكون بين 2 و 600 حرف");
  }

  const id = makeDocId("ann");
  const nowIso = new Date().toISOString();
  const fcm = await sendTopicPushNotification({
    title,
    body,
    data: {
      type,
      announcementId: id,
      targetVersion,
    },
  });

  const record = {
    type,
    title,
    body,
    targetVersion,
    createdBy: adminEmail,
    createdAt: nowIso,
    fcmSent: Boolean(fcm?.sent),
    fcmError: fcm?.sent ? "" : String(fcm?.error || "").slice(0, 200),
  };

  const res = await fsRequest(
    `${DOCS_BASE}/admin_announcements/${encodeURIComponent(id)}`,
    {
      method: "PATCH",
      body: JSON.stringify({ fields: objectToFields(record) }),
    }
  );
  if (!res.ok) {
    throw new Error(`Failed to save announcement (${res.status})`);
  }
  const contentVersion = await bumpContentVersion();
  return { item: { id, ...record }, contentVersion, fcm };
}

export async function deleteAnnouncement(id) {
  if (!/^[a-zA-Z0-9_-]{3,80}$/.test(String(id || ""))) {
    throw new Error("معرّف الإشعار غير صالح");
  }
  const res = await fsRequest(
    `${DOCS_BASE}/admin_announcements/${encodeURIComponent(id)}`,
    { method: "DELETE" }
  );
  if (!res.ok && res.status !== 404) {
    throw new Error(`Failed to delete announcement (${res.status})`);
  }
  const contentVersion = await bumpContentVersion();
  return { ok: true, contentVersion };
}

export async function getSyncPayload(sinceVersion = 0) {
  const currentVersion = await getContentVersion();
  if (sinceVersion > 0 && sinceVersion >= currentVersion) {
    return {
      unchanged: true,
      contentVersion: currentVersion,
    };
  }
  const [adhkar, announcements] = await Promise.all([
    listDynamicAdhkar(),
    listAnnouncements(20),
  ]);
  return {
    unchanged: false,
    contentVersion: currentVersion,
    adhkar: adhkar.map((d) => ({
      id: d.id,
      categoryId: d.categoryId || "dynamic",
      text: d.text || "",
      count: d.count || 1,
      virtue: d.virtue || "",
      reference: d.reference || "",
      createdAt: d.createdAt || "",
    })),
    announcements: announcements.map((a) => ({
      id: a.id,
      type: a.type || "general",
      title: a.title || "",
      body: a.body || "",
      targetVersion: a.targetVersion || "",
      createdAt: a.createdAt || "",
    })),
  };
}

function safeUserDocId(uid) {
  if (!/^[a-zA-Z0-9_-]{4,128}$/.test(String(uid || ""))) {
    throw new Error("معرّف المستخدم غير صالح");
  }
  return encodeURIComponent(uid);
}

export async function getUserBackup(uid) {
  const res = await fsRequest(`${DOCS_BASE}/user_backups/${safeUserDocId(uid)}`);
  if (res.status === 404) {
    return { exists: false, data: null };
  }
  if (!res.ok) {
    throw new Error(`Failed to read user backup (${res.status})`);
  }
  const obj = docToObject(await res.json());
  return {
    exists: true,
    updatedAt: obj?.updatedAt || null,
    data: obj?.payloadJson ? JSON.parse(obj.payloadJson) : null,
  };
}

export async function saveUserBackup(uid, email, payload) {
  const serialized = JSON.stringify(payload || {});
  if (serialized.length > 60_000) {
    throw new Error("حجم النسخة الاحتياطية تجاوز الحد المسموح (60 كيلوبايت)");
  }
  const nowIso = new Date().toISOString();
  const record = {
    uid,
    email,
    payloadJson: serialized,
    updatedAt: nowIso,
  };
  const res = await fsRequest(`${DOCS_BASE}/user_backups/${safeUserDocId(uid)}`, {
    method: "PATCH",
    body: JSON.stringify({ fields: objectToFields(record) }),
  });
  if (!res.ok) {
    throw new Error(`Failed to save user backup (${res.status})`);
  }
  return { ok: true, updatedAt: nowIso };
}

export async function deleteUserBackup(uid) {
  const res = await fsRequest(`${DOCS_BASE}/user_backups/${safeUserDocId(uid)}`, {
    method: "DELETE",
  });
  if (!res.ok && res.status !== 404) {
    throw new Error(`Failed to delete user backup (${res.status})`);
  }
  return { ok: true };
}
