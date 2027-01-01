import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_CONFIG_PATH = path.join(__dirname, "..", "firebase-web-config.json");

export const ADMIN_EMAIL = (process.env.ADMIN_EMAIL || "ghalab8989@gmail.com")
  .trim()
  .toLowerCase();

export function loadFirebaseWebConfig() {
  if (fs.existsSync(WEB_CONFIG_PATH)) {
    try {
      return JSON.parse(fs.readFileSync(WEB_CONFIG_PATH, "utf8"));
    } catch {
      return null;
    }
  }
  return null;
}

export function isAdminEmail(email) {
  return typeof email === "string" && email.trim().toLowerCase() === ADMIN_EMAIL;
}

/**
 * Verifies a Firebase Auth ID token using Firebase Identity Toolkit accounts:lookup.
 * Zero external dependencies, cryptographically verified by Google's backend.
 */
export async function verifyFirebaseIdToken(idToken, apiKeyOverride = null) {
  if (typeof idToken !== "string" || idToken.trim().length < 20) {
    throw new Error("رمز الدخول غير صالح");
  }
  const webCfg = loadFirebaseWebConfig();
  const apiKey = apiKeyOverride || process.env.FIREBASE_WEB_API_KEY || webCfg?.apiKey;
  if (!apiKey) {
    throw new Error("إعدادات Firebase غير مكتملة على الخادم");
  }

  const res = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ idToken: idToken.trim() }),
    }
  );
  if (!res.ok) {
    const errText = await res.text().catch(() => "");
    throw new Error(`فشل التحقق من حساب جوجل (${res.status}): ${errText.slice(0, 120)}`);
  }

  const data = await res.json();
  const user = Array.isArray(data?.users) ? data.users[0] : null;
  if (!user || !user.localId || !user.email) {
    throw new Error("تعذّر قراءة بيانات حساب جوجل");
  }

  const providers = Array.isArray(user.providerUserInfo) ? user.providerUserInfo : [];
  const hasGoogleProvider = providers.some((p) => p?.providerId === "google.com");
  if (!user.emailVerified && !hasGoogleProvider) {
    throw new Error("يجب تأكيد البريد الإلكتروني أولاً");
  }

  const email = String(user.email).trim().toLowerCase();
  return {
    uid: String(user.localId),
    email,
    name: String(user.displayName || email.split("@")[0] || ""),
    photoUrl: String(user.photoUrl || ""),
    isAdmin: isAdminEmail(email),
  };
}

function toBase64Url(input) {
  return Buffer.from(input, "utf8")
    .toString("base64")
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replace(/=+$/, "");
}

function fromBase64Url(b64u) {
  const padded = b64u.replaceAll("-", "+").replaceAll("_", "/") +
    "=".repeat((4 - (b64u.length % 4)) % 4);
  return Buffer.from(padded, "base64").toString("utf8");
}

/**
 * Creates an HMAC-SHA256 signed app session token (30 days validity).
 */
export function createAppSessionToken(
  user,
  secret,
  nowSec = Math.floor(Date.now() / 1000),
  ttlSec = 30 * 86400
) {
  if (!secret || typeof secret !== "string") {
    throw new Error("Session secret missing");
  }
  const payload = {
    uid: String(user.uid),
    email: String(user.email).trim().toLowerCase(),
    name: String(user.name || ""),
    photoUrl: String(user.photoUrl || ""),
    isAdmin: isAdminEmail(user.email),
    iat: nowSec,
    exp: nowSec + ttlSec,
  };
  const encoded = toBase64Url(JSON.stringify(payload));
  const sig = crypto
    .createHmac("sha256", secret)
    .update(`islam-app-auth:${encoded}`)
    .digest("hex");
  return `${encoded}.${sig}`;
}

/**
 * Verifies an HMAC-SHA256 signed app session token and returns the decoded user or null.
 */
export function verifyAppSessionToken(
  token,
  secret,
  nowSec = Math.floor(Date.now() / 1000)
) {
  if (!token || !secret || typeof token !== "string") return null;
  const parts = token.trim().split(".");
  if (parts.length !== 2) return null;
  const [encoded, sigHex] = parts;
  if (!encoded || !/^[a-f0-9]{64}$/.test(sigHex)) return null;

  const expectedHex = crypto
    .createHmac("sha256", secret)
    .update(`islam-app-auth:${encoded}`)
    .digest("hex");

  const validSig = crypto.timingSafeEqual(
    Buffer.from(sigHex, "hex"),
    Buffer.from(expectedHex, "hex")
  );
  if (!validSig) return null;

  try {
    const parsed = JSON.parse(fromBase64Url(encoded));
    if (!parsed || typeof parsed.uid !== "string" || typeof parsed.email !== "string") {
      return null;
    }
    if (!Number.isFinite(parsed.exp) || parsed.exp < nowSec) {
      return null;
    }
    const email = parsed.email.trim().toLowerCase();
    return {
      uid: parsed.uid,
      email,
      name: String(parsed.name || ""),
      photoUrl: String(parsed.photoUrl || ""),
      isAdmin: isAdminEmail(email),
      exp: parsed.exp,
    };
  } catch {
    return null;
  }
}
