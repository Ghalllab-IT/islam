import crypto from "node:crypto";

const PROJECT_ID =
  process.env.GOOGLE_CLOUD_PROJECT ||
  process.env.GCLOUD_PROJECT ||
  "natural-outlet-t4flp";
const DATABASE_ID = process.env.FIRESTORE_DATABASE_ID || "islam-stats-db";
const FIRESTORE_BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/${DATABASE_ID}`;
const DOCS_BASE = `${FIRESTORE_BASE}/documents`;
const DB_DOC_PREFIX = `projects/${PROJECT_ID}/databases/${DATABASE_ID}/documents`;
const METADATA_TOKEN_URL =
  "http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token";

const INSTALL_ID_RE = /^[a-f0-9]{32}$/;
const VERSION_RE = /^\d{1,3}\.\d{1,3}\.\d{1,3}$/;
const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;

const yemenDateFormatter = new Intl.DateTimeFormat("en-CA", {
  timeZone: "Asia/Aden",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
});

let cachedToken = null;
let cachedTokenExpMs = 0;
let cachedGhStats = null;
let cachedGhAtMs = 0;

// ذاكرة مؤقتة لمنع المحاولات العنيفة على صفحة الدخول
const failedAuthAttempts = new Map();
const MAX_AUTH_FAILURES = 8;
const AUTH_WINDOW_MS = 15 * 60 * 1000;

export function getTodayYemen(date = new Date()) {
  const parts = yemenDateFormatter.formatToParts(date);
  const y = parts.find((p) => p.type === "year")?.value ?? "2026";
  const m = parts.find((p) => p.type === "month")?.value ?? "01";
  const d = parts.find((p) => p.type === "day")?.value ?? "01";
  return `${y}-${m}-${d}`;
}

export function getPastDaysYemen(count = 14) {
  const days = [];
  const now = Date.now();
  for (let i = 0; i < count; i++) {
    days.push(getTodayYemen(new Date(now - i * 86400 * 1000)));
  }
  return days;
}

export function sanitizeVersionKey(version) {
  return `v_${version.replaceAll(".", "_")}`;
}

export function unsanitizeVersionKey(key) {
  if (!key.startsWith("v_")) return key;
  return key.slice(2).replaceAll("_", ".");
}

export function sanitizeAbi(rawAbi) {
  const val = String(rawAbi || "").toLowerCase();
  if (val.includes("arm64")) return "arm64";
  if (val.includes("armv7") || val.includes("armeabi")) return "armv7";
  return "other";
}

export function isValidAdminKey(provided, expected) {
  if (typeof provided !== "string" || typeof expected !== "string") return false;
  if (!provided || !expected) return false;
  const h1 = crypto.createHash("sha256").update(provided, "utf8").digest();
  const h2 = crypto.createHash("sha256").update(expected, "utf8").digest();
  return crypto.timingSafeEqual(h1, h2);
}

export function createSessionCookieValue(adminKey, nowSec = Math.floor(Date.now() / 1000)) {
  const exp = nowSec + 86400; // صالح 24 ساعة
  const payload = String(exp);
  const sig = crypto
    .createHmac("sha256", adminKey)
    .update(`islam-stats:${payload}`)
    .digest("hex");
  return `${payload}.${sig}`;
}

export function verifySessionCookieValue(cookieVal, adminKey, nowSec = Math.floor(Date.now() / 1000)) {
  if (!cookieVal || !adminKey) return false;
  const parts = String(cookieVal).split(".");
  if (parts.length !== 2) return false;
  const [expStr, sigHex] = parts;
  if (!/^\d+$/.test(expStr) || !/^[a-f0-9]{64}$/.test(sigHex)) return false;
  const exp = Number.parseInt(expStr, 10);
  if (!Number.isFinite(exp) || exp < nowSec) return false;
  const expectedHex = crypto
    .createHmac("sha256", adminKey)
    .update(`islam-stats:${expStr}`)
    .digest("hex");
  return crypto.timingSafeEqual(
    Buffer.from(sigHex, "hex"),
    Buffer.from(expectedHex, "hex")
  );
}

export function checkRateLimit(clientKey) {
  const now = Date.now();
  const rec = failedAuthAttempts.get(clientKey);
  if (!rec || now - rec.firstAt > AUTH_WINDOW_MS) {
    return { allowed: true, retryAfterSec: 0 };
  }
  if (rec.count >= MAX_AUTH_FAILURES) {
    const retryAfterSec = Math.ceil((AUTH_WINDOW_MS - (now - rec.firstAt)) / 1000);
    return { allowed: false, retryAfterSec: Math.max(1, retryAfterSec) };
  }
  return { allowed: true, retryAfterSec: 0 };
}

export function recordAuthFailure(clientKey) {
  const now = Date.now();
  const rec = failedAuthAttempts.get(clientKey);
  if (!rec || now - rec.firstAt > AUTH_WINDOW_MS) {
    failedAuthAttempts.set(clientKey, { count: 1, firstAt: now });
  } else {
    rec.count += 1;
  }
  // تنظيف دوري للذاكرة
  if (failedAuthAttempts.size > 500) {
    for (const [k, v] of failedAuthAttempts) {
      if (now - v.firstAt > AUTH_WINDOW_MS) failedAuthAttempts.delete(k);
    }
  }
}

export function clearAuthFailures(clientKey) {
  failedAuthAttempts.delete(clientKey);
}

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
    signal: AbortSignal.timeout(1500),
  });
  if (!res.ok) {
    throw new Error(`Metadata token HTTP ${res.status}`);
  }
  const data = await res.json();
  cachedToken = data.access_token;
  cachedTokenExpMs = now + (Number(data.expires_in) || 300) * 1000;
  return cachedToken;
}

async function firestoreFetch(subPath, options = {}) {
  const token = await getAccessToken();
  const url = `${FIRESTORE_BASE}${subPath}`;
  const res = await fetch(url, {
    ...options,
    headers: {
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
      ...(options.headers || {}),
    },
    signal: AbortSignal.timeout(options.timeoutMs || 2000),
  });
  return res;
}

function fromFsValue(v) {
  if (!v) return null;
  if ("integerValue" in v) return Number(v.integerValue);
  if ("doubleValue" in v) return Number(v.doubleValue);
  if ("stringValue" in v) return String(v.stringValue);
  if ("booleanValue" in v) return Boolean(v.booleanValue);
  if ("timestampValue" in v) return String(v.timestampValue);
  if ("mapValue" in v) {
    const out = {};
    const fields = v.mapValue?.fields || {};
    for (const [k, fv] of Object.entries(fields)) {
      out[k] = fromFsValue(fv);
    }
    return out;
  }
  return null;
}

function fromFsDoc(doc) {
  if (!doc || !doc.fields) return {};
  const out = {};
  for (const [k, v] of Object.entries(doc.fields)) {
    out[k] = fromFsValue(v);
  }
  return out;
}

function intInc(fieldPath, delta) {
  return {
    fieldPath,
    increment: { integerValue: String(delta) },
  };
}

/** تسجيل تحميل ملف APK (arm64 أو armv7) دون تخزين أي بيانات شخصية */
export async function recordApkDownload(variant) {
  const safeVariant = variant === "armv7" ? "armv7" : "arm64";
  const today = getTodayYemen();
  const summaryDoc = `${DB_DOC_PREFIX}/analytics/summary`;
  const dailyDoc = `${DB_DOC_PREFIX}/analytics_daily/${today}`;

  const writes = [
    {
      transform: {
        document: summaryDoc,
        fieldTransforms: [
          intInc("totalApkDownloads", 1),
          intInc(safeVariant === "armv7" ? "armv7Downloads" : "arm64Downloads", 1),
          { fieldPath: "updatedAt", setToServerValue: "REQUEST_TIME" },
        ],
      },
    },
    {
      transform: {
        document: dailyDoc,
        fieldTransforms: [
          intInc("apkDownloads", 1),
          intInc(safeVariant === "armv7" ? "armv7Downloads" : "arm64Downloads", 1),
        ],
      },
    },
  ];

  const res = await firestoreFetch("/documents:commit", {
    method: "POST",
    body: JSON.stringify({ writes }),
  });
  if (!res.ok) {
    const txt = await res.text().catch(() => "");
    throw new Error(`recordApkDownload HTTP ${res.status}: ${txt.slice(0, 120)}`);
  }
}

/** تسجيل فحص تحديث مجهول من التطبيق (v1.4.3+ عبر معرّف عشوائي، والإصدارات الأقدم كعداد فحوصات فقط) */
export async function recordAppCheckIn({ installId, version, abi, userAgent }) {
  const today = getTodayYemen();
  const summaryDoc = `${DB_DOC_PREFIX}/analytics/summary`;
  const dailyDoc = `${DB_DOC_PREFIX}/analytics_daily/${today}`;

  const cleanId = String(installId || "").trim().toLowerCase();
  const cleanVer = String(version || "").trim();
  const cleanAbi = sanitizeAbi(abi);

  if (!INSTALL_ID_RE.test(cleanId)) {
    // فحص من إصدار أقدم (1.3.2–1.4.2) بدون معرّف عشوائي
    const ua = String(userAgent || "");
    if (!ua.includes("Dart/")) return;
    const writes = [
      {
        transform: {
          document: summaryDoc,
          fieldTransforms: [
            intInc("legacyChecksTotal", 1),
            { fieldPath: "updatedAt", setToServerValue: "REQUEST_TIME" },
          ],
        },
      },
      {
        transform: {
          document: dailyDoc,
          fieldTransforms: [
            intInc("legacyChecks", 1),
          ],
        },
      },
    ];
    await firestoreFetch("/documents:commit", {
      method: "POST",
      body: JSON.stringify({ writes }),
    });
    return;
  }

  const safeVer = VERSION_RE.test(cleanVer) ? cleanVer : "0.0.0";
  const deviceDocPath = `${DB_DOC_PREFIX}/analytics_devices/${cleanId}`;

  // قراءة سجل الجهاز المجهول فقط (لا IP ولا اسم ولا موقع)
  const existingRes = await firestoreFetch(
    `/documents/analytics_devices/${cleanId}`
  );
  let existing = null;
  if (existingRes.status === 200) {
    existing = fromFsDoc(await existingRes.json());
  } else if (existingRes.status !== 404) {
    throw new Error(`read device HTTP ${existingRes.status}`);
  }

  // إذا ظهر نفس الجهاز اليوم وعلى نفس الإصدار والمعالج، لا نحتاج لأي كتابة إضافية!
  if (
    existing &&
    existing.lastDay === today &&
    existing.v === safeVer &&
    existing.abi === cleanAbi
  ) {
    return;
  }

  const writes = [];
  const summaryTransforms = [
    { fieldPath: "updatedAt", setToServerValue: "REQUEST_TIME" },
  ];
  const dailyTransforms = [];

  if (!existing) {
    writes.push({
      update: {
        name: deviceDocPath,
        fields: {
          v: { stringValue: safeVer },
          abi: { stringValue: cleanAbi },
          firstDay: { stringValue: today },
          lastDay: { stringValue: today },
        },
      },
      updateTransforms: [
        { fieldPath: "lastAt", setToServerValue: "REQUEST_TIME" },
      ],
    });
    summaryTransforms.push(
      intInc("totalDevices", 1),
      intInc(`versions.${sanitizeVersionKey(safeVer)}`, 1),
      intInc(`abis.${cleanAbi}`, 1)
    );
    dailyTransforms.push(intInc("newDevices", 1), intInc("activeDevices", 1));
  } else {
    writes.push({
      update: {
        name: deviceDocPath,
        fields: {
          v: { stringValue: safeVer },
          abi: { stringValue: cleanAbi },
          firstDay: { stringValue: DAY_RE.test(existing.firstDay) ? existing.firstDay : today },
          lastDay: { stringValue: today },
        },
      },
      updateTransforms: [
        { fieldPath: "lastAt", setToServerValue: "REQUEST_TIME" },
      ],
    });

    if (existing.lastDay !== today) {
      dailyTransforms.push(intInc("activeDevices", 1));
    }
    if (existing.v && existing.v !== safeVer) {
      summaryTransforms.push(
        intInc(`versions.${sanitizeVersionKey(String(existing.v))}`, -1),
        intInc(`versions.${sanitizeVersionKey(safeVer)}`, 1)
      );
    } else if (!existing.v) {
      summaryTransforms.push(intInc(`versions.${sanitizeVersionKey(safeVer)}`, 1));
    }
    if (existing.abi && existing.abi !== cleanAbi) {
      summaryTransforms.push(
        intInc(`abis.${sanitizeAbi(existing.abi)}`, -1),
        intInc(`abis.${cleanAbi}`, 1)
      );
    }
  }

  writes.push({
    transform: {
      document: summaryDoc,
      fieldTransforms: summaryTransforms,
    },
  });
  if (dailyTransforms.length > 0) {
    writes.push({
      transform: {
        document: dailyDoc,
        fieldTransforms: dailyTransforms,
      },
    });
  }

  const commitRes = await firestoreFetch("/documents:commit", {
    method: "POST",
    body: JSON.stringify({ writes }),
  });
  if (!commitRes.ok) {
    const txt = await commitRes.text().catch(() => "");
    throw new Error(`recordAppCheckIn commit HTTP ${commitRes.status}: ${txt.slice(0, 120)}`);
  }
}

async function countDevicesSince(dayStr) {
  const body = {
    structuredAggregationQuery: {
      structuredQuery: {
        from: [{ collectionId: "analytics_devices" }],
        where: {
          fieldFilter: {
            field: { fieldPath: "lastDay" },
            op: "GREATER_THAN_OR_EQUAL",
            value: { stringValue: dayStr },
          },
        },
      },
      aggregations: [{ alias: "total", count: {} }],
    },
  };
  const res = await firestoreFetch("/documents:runAggregationQuery", {
    method: "POST",
    body: JSON.stringify(body),
    timeoutMs: 3000,
  });
  if (!res.ok) return null;
  const arr = await res.json();
  const val = arr?.[0]?.result?.aggregateFields?.total?.integerValue;
  return val != null ? Number(val) : 0;
}

async function getGitHubReleaseCounts() {
  const now = Date.now();
  if (cachedGhStats && now - cachedGhAtMs < 5 * 60 * 1000) {
    return cachedGhStats;
  }
  try {
    const res = await fetch(
      "https://api.github.com/repos/Ghalllab-IT/islam/releases/tags/latest-apk",
      {
        headers: {
          Accept: "application/vnd.github+json",
          "User-Agent": "islam-app-stats-server",
        },
        signal: AbortSignal.timeout(2500),
      }
    );
    if (!res.ok) return cachedGhStats;
    const data = await res.json();
    const assets = Array.isArray(data.assets) ? data.assets : [];
    let total = 0;
    const files = {};
    for (const a of assets) {
      const cnt = Number(a.download_count) || 0;
      files[a.name] = cnt;
      total += cnt;
    }
    cachedGhStats = { total, files };
    cachedGhAtMs = now;
    return cachedGhStats;
  } catch {
    return cachedGhStats;
  }
}

/** قراءة ملخّص لوحة الإحصائيات الخاصة بالمشرف */
export async function getDashboardStats() {
  const today = getTodayYemen();
  const days = getPastDaysYemen(14);
  const sevenDaysAgo = days[6];
  const thirtyDaysAgo = getTodayYemen(new Date(Date.now() - 29 * 86400 * 1000));

  const docPaths = [
    `${DB_DOC_PREFIX}/analytics/summary`,
    ...days.map((d) => `${DB_DOC_PREFIX}/analytics_daily/${d}`),
  ];

  const [batchRes, wau, mau, github] = await Promise.all([
    firestoreFetch("/documents:batchGet", {
      method: "POST",
      body: JSON.stringify({ documents: docPaths }),
      timeoutMs: 4000,
    }),
    countDevicesSince(sevenDaysAgo).catch(() => null),
    countDevicesSince(thirtyDaysAgo).catch(() => null),
    getGitHubReleaseCounts(),
  ]);

  if (!batchRes.ok) {
    const txt = await batchRes.text().catch(() => "");
    throw new Error(`batchGet HTTP ${batchRes.status}: ${txt.slice(0, 160)}`);
  }

  const rows = await batchRes.json();
  let summary = {};
  const dailyMap = new Map();

  for (const row of rows) {
    if (!row.found) continue;
    const name = String(row.found.name || "");
    const data = fromFsDoc(row.found);
    if (name.endsWith("/analytics/summary")) {
      summary = data;
    } else {
      const dayKey = name.split("/").pop();
      if (dayKey) dailyMap.set(dayKey, data);
    }
  }

  const rawVersions = summary.versions && typeof summary.versions === "object"
    ? summary.versions
    : {};
  const versions = Object.entries(rawVersions)
    .map(([k, v]) => ({ version: unsanitizeVersionKey(k), count: Math.max(0, Number(v) || 0) }))
    .filter((x) => x.count > 0)
    .sort((a, b) => b.count - a.count || b.version.localeCompare(a.version));

  const rawAbis = summary.abis && typeof summary.abis === "object" ? summary.abis : {};
  const abis = {
    arm64: Math.max(0, Number(rawAbis.arm64) || 0),
    armv7: Math.max(0, Number(rawAbis.armv7) || 0),
    other: Math.max(0, Number(rawAbis.other) || 0),
  };

  const daily = days.map((day) => {
    const d = dailyMap.get(day) || {};
    return {
      day,
      activeDevices: Math.max(0, Number(d.activeDevices) || 0),
      newDevices: Math.max(0, Number(d.newDevices) || 0),
      apkDownloads: Math.max(0, Number(d.apkDownloads) || 0),
      arm64Downloads: Math.max(0, Number(d.arm64Downloads) || 0),
      armv7Downloads: Math.max(0, Number(d.armv7) || 0),
      legacyChecks: Math.max(0, Number(d.legacyChecks) || 0),
    };
  });

  const todayRow = daily[0];

  return {
    generatedAt: new Date().toISOString(),
    todayYemen: today,
    totals: {
      uniqueDevices: Math.max(0, Number(summary.totalDevices) || 0),
      activeToday: todayRow.activeDevices,
      active7d: wau ?? todayRow.activeDevices,
      active30d: mau ?? Math.max(wau ?? 0, Number(summary.totalDevices) || 0),
      apkDownloads: Math.max(0, Number(summary.totalApkDownloads) || 0),
      arm64Downloads: Math.max(0, Number(summary.arm64Downloads) || 0),
      armv7Downloads: Math.max(0, Number(summary.armv7Downloads) || 0),
      legacyChecksTotal: Math.max(0, Number(summary.legacyChecksTotal) || 0),
    },
    versions,
    abis,
    daily,
    github: github || { total: 0, files: {} },
  };
}
