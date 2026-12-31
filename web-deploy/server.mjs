import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  checkRateLimit,
  clearAuthFailures,
  createSessionCookieValue,
  getDashboardStats,
  isValidAdminKey,
  recordApkDownload,
  recordAppCheckIn,
  recordAuthFailure,
  verifySessionCookieValue,
} from "./lib/analytics.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.join(__dirname, "public");
const INDEX_HTML_TEMPLATE = fs.readFileSync(
  path.join(PUBLIC_DIR, "index.html"),
  "utf8"
);
const STATS_HTML = fs.existsSync(path.join(PUBLIC_DIR, "stats.html"))
  ? fs.readFileSync(path.join(PUBLIC_DIR, "stats.html"), "utf8")
  : null;

const STATS_ADMIN_KEY = process.env.STATS_ADMIN_KEY || "";
const SESSION_COOKIE_NAME = "islam_stats_session";

const MIME_TYPES = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".webp": "image/webp",
  ".svg": "image/svg+xml",
  ".ico": "image/x-icon",
  ".apk": "application/vnd.android.package-archive",
};

const SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "Referrer-Policy": "strict-origin-when-cross-origin",
  "X-Frame-Options": "SAMEORIGIN",
  "Permissions-Policy": "geolocation=(), camera=(), microphone=(), accelerometer=()",
};

function parseCookies(cookieHeader) {
  const out = {};
  if (!cookieHeader) return out;
  for (const part of String(cookieHeader).split(";")) {
    const idx = part.indexOf("=");
    if (idx <= 0) continue;
    const key = part.slice(0, idx).trim();
    const val = part.slice(idx + 1).trim();
    out[key] = decodeURIComponent(val);
  }
  return out;
}

function getClientIpKey(req) {
  const fwd = String(req.headers["x-forwarded-for"] || "")
    .split(",")[0]
    .trim();
  return fwd || req.socket.remoteAddress || "unknown";
}

function readJsonBody(req, maxBytes = 4096) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > maxBytes) {
        reject(new Error("Payload too large"));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on("end", () => {
      try {
        const raw = Buffer.concat(chunks).toString("utf8").trim();
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        reject(new Error("Invalid JSON"));
      }
    });
    req.on("error", reject);
  });
}

function sendJson(res, statusCode, payload, extraHeaders = {}) {
  const body = Buffer.from(JSON.stringify(payload), "utf8");
  res.writeHead(statusCode, {
    ...SECURITY_HEADERS,
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": body.length,
    "Cache-Control": "no-store, no-cache, must-revalidate",
    ...extraHeaders,
  });
  res.end(body);
}

function isAuthenticatedAdmin(req) {
  if (!STATS_ADMIN_KEY) return false;
  const authHeader = String(req.headers.authorization || "");
  if (authHeader.startsWith("Bearer ")) {
    const token = authHeader.slice(7).trim();
    if (isValidAdminKey(token, STATS_ADMIN_KEY)) return true;
  }
  const cookies = parseCookies(req.headers.cookie);
  return verifySessionCookieValue(cookies[SESSION_COOKIE_NAME], STATS_ADMIN_KEY);
}

function getSafeOrigin(req) {
  const rawHost = String(req.headers["x-forwarded-host"] || req.headers.host || "localhost:8080")
    .split(",")[0]
    .trim();
  const safeHost = /^[a-zA-Z0-9.:-]+$/.test(rawHost) ? rawHost : "localhost:8080";
  const rawProto = String(
    req.headers["x-forwarded-proto"] || (process.env.K_SERVICE ? "https" : "http")
  )
    .split(",")[0]
    .trim()
    .toLowerCase();
  const safeProto = rawProto === "https" || rawProto === "http" ? rawProto : "https";
  return `${safeProto}://${safeHost}`;
}

function sendHtmlIndex(req, res, isHead) {
  const origin = getSafeOrigin(req);
  const pageUrl = `${origin}/`;
  const html = INDEX_HTML_TEMPLATE
    .replaceAll("https://ghalllab-it.github.io/islam/", pageUrl)
    .replaceAll(
      "https%3A%2F%2Fghalllab-it.github.io%2Fislam%2F",
      encodeURIComponent(pageUrl)
    );
  const body = Buffer.from(html, "utf8");
  res.writeHead(200, {
    ...SECURITY_HEADERS,
    "Content-Type": "text/html; charset=utf-8",
    "Content-Length": body.length,
    "Cache-Control": "public, max-age=300",
  });
  if (isHead) {
    res.end();
  } else {
    res.end(body);
  }
}

async function serveStaticFile(req, res, filePath, isHead, pathname) {
  let stat;
  try {
    stat = fs.statSync(filePath);
    if (!stat.isFile()) {
      res.writeHead(404, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
      res.end("Not Found");
      return;
    }
  } catch {
    res.writeHead(404, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
    res.end("Not Found");
    return;
  }

  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_TYPES[ext] || "application/octet-stream";
  const isApk = ext === ".apk";
  const fileName = path.basename(filePath);
  const isLiveJson = fileName === "version.json" || fileName === "app-config.json";
  const totalSize = stat.size;
  const rangeHeader = req.headers.range;

  // تسجيل إحصائيات مجهولة تماماً دون تعطيل الاستجابة للمستخدم
  if (!isHead) {
    if (isApk && (fileName === "islam-android-arm64.apk" || fileName === "islam-android-armv7.apk")) {
      const isInitialChunk = !rangeHeader || /^bytes=0-/.test(rangeHeader);
      if (isInitialChunk) {
        const variant = fileName.includes("armv7") ? "armv7" : "arm64";
        await recordApkDownload(variant).catch((err) => {
          console.error("Analytics APK download error:", err.message);
        });
      }
    } else if (pathname === "/version.json") {
      await recordAppCheckIn({
        installId: req.headers["x-islam-install-id"],
        version: req.headers["x-islam-app-version"],
        abi: req.headers["x-islam-app-abi"],
        userAgent: req.headers["user-agent"],
      }).catch((err) => {
        console.error("Analytics check-in error:", err.message);
      });
    }
  }

  const baseHeaders = {
    ...SECURITY_HEADERS,
    "Content-Type": contentType,
    "Accept-Ranges": "bytes",
    "Cache-Control": isLiveJson
      ? "no-store, no-cache, must-revalidate"
      : isApk
        ? "no-cache"
        : ext === ".html"
          ? "public, max-age=300"
          : "public, max-age=86400",
  };

  if (isApk) {
    baseHeaders["Content-Disposition"] = `attachment; filename="${fileName}"`;
  }

  if (rangeHeader && /^bytes=\d*-\d*$/.test(rangeHeader)) {
    const [rawStart, rawEnd] = rangeHeader.replace("bytes=", "").split("-");
    let start = rawStart ? Number.parseInt(rawStart, 10) : 0;
    let end = rawEnd ? Number.parseInt(rawEnd, 10) : totalSize - 1;

    if (!rawStart && rawEnd) {
      const suffixLen = Number.parseInt(rawEnd, 10);
      start = Math.max(0, totalSize - suffixLen);
      end = totalSize - 1;
    }

    if (
      Number.isNaN(start) ||
      Number.isNaN(end) ||
      start < 0 ||
      end >= totalSize ||
      start > end
    ) {
      res.writeHead(416, {
        ...SECURITY_HEADERS,
        "Content-Range": `bytes */${totalSize}`,
      });
      res.end();
      return;
    }

    const chunkSize = end - start + 1;
    res.writeHead(206, {
      ...baseHeaders,
      "Content-Range": `bytes ${start}-${end}/${totalSize}`,
      "Content-Length": chunkSize,
    });
    if (isHead) {
      res.end();
      return;
    }
    const stream = fs.createReadStream(filePath, { start, end });
    stream.on("error", () => {
      if (!res.headersSent) res.writeHead(500);
      res.end();
    });
    stream.pipe(res);
    return;
  }

  res.writeHead(200, {
    ...baseHeaders,
    "Content-Length": totalSize,
  });
  if (isHead) {
    res.end();
    return;
  }
  const stream = fs.createReadStream(filePath);
  stream.on("error", () => {
    if (!res.headersSent) res.writeHead(500);
    res.end();
  });
  stream.pipe(res);
}

const server = http.createServer(async (req, res) => {
  const method = req.method || "GET";
  const isHead = method === "HEAD";

  let pathname;
  try {
    pathname = decodeURIComponent(new URL(req.url || "/", "http://localhost").pathname);
  } catch {
    res.writeHead(400, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
    res.end("Bad Request");
    return;
  }

  // نقاط API الخاصة بلوحة الإحصائيات المحمية برمز المشرف
  if (pathname === "/api/stats/login" && method === "POST") {
    if (!STATS_ADMIN_KEY) {
      sendJson(res, 503, { error: "لوحة الإحصائيات غير مهيأة بعد" });
      return;
    }
    const ipKey = getClientIpKey(req);
    const limit = checkRateLimit(ipKey);
    if (!limit.allowed) {
      sendJson(
        res,
        429,
        { error: `محاولات كثيرة. انتظر ${limit.retryAfterSec} ثانية.` },
        { "Retry-After": String(limit.retryAfterSec) }
      );
      return;
    }
    let body;
    try {
      body = await readJsonBody(req);
    } catch {
      sendJson(res, 400, { error: "طلب غير صالح" });
      return;
    }
    if (!isValidAdminKey(String(body?.key || ""), STATS_ADMIN_KEY)) {
      recordAuthFailure(ipKey);
      sendJson(res, 401, { error: "رمز الدخول غير صحيح" });
      return;
    }
    clearAuthFailures(ipKey);
    const cookieVal = createSessionCookieValue(STATS_ADMIN_KEY);
    const isSecure = Boolean(process.env.K_SERVICE);
    const cookieFlags = `Path=/; HttpOnly; SameSite=Strict; Max-Age=86400${isSecure ? "; Secure" : ""}`;
    sendJson(
      res,
      200,
      { ok: true },
      { "Set-Cookie": `${SESSION_COOKIE_NAME}=${encodeURIComponent(cookieVal)}; ${cookieFlags}` }
    );
    return;
  }

  if (pathname === "/api/stats/logout" && method === "POST") {
    const isSecure = Boolean(process.env.K_SERVICE);
    const cookieFlags = `Path=/; HttpOnly; SameSite=Strict; Max-Age=0${isSecure ? "; Secure" : ""}`;
    sendJson(
      res,
      200,
      { ok: true },
      {
        "Set-Cookie": `${SESSION_COOKIE_NAME}=; ${cookieFlags}`,
        "Clear-Site-Data": '"cookies"',
      }
    );
    return;
  }

  if (pathname === "/api/stats" && method === "GET") {
    if (!isAuthenticatedAdmin(req)) {
      sendJson(res, 401, { error: "غير مصرّح" });
      return;
    }
    try {
      const stats = await getDashboardStats();
      sendJson(res, 200, stats);
    } catch (err) {
      console.error("Failed to fetch dashboard stats:", err.message);
      sendJson(res, 502, { error: "تعذّر قراءة الإحصائيات من قاعدة البيانات حالياً" });
    }
    return;
  }

  if (method !== "GET" && method !== "HEAD") {
    res.writeHead(405, { ...SECURITY_HEADERS, Allow: "GET, HEAD" });
    res.end("Method Not Allowed");
    return;
  }

  if (pathname === "/healthz") {
    const payload = Buffer.from('{"status":"ok"}', "utf8");
    res.writeHead(200, {
      ...SECURITY_HEADERS,
      "Content-Type": "application/json; charset=utf-8",
      "Content-Length": payload.length,
    });
    res.end(isHead ? undefined : payload);
    return;
  }

  if (pathname === "/stats" || pathname === "/stats.html") {
    if (!STATS_HTML) {
      res.writeHead(404, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
      res.end("Not Found");
      return;
    }
    const body = Buffer.from(STATS_HTML, "utf8");
    res.writeHead(200, {
      ...SECURITY_HEADERS,
      "Content-Type": "text/html; charset=utf-8",
      "Content-Length": body.length,
      "Cache-Control": "no-store, no-cache, must-revalidate",
    });
    res.end(isHead ? undefined : body);
    return;
  }

  if (pathname === "/" || pathname === "/index.html") {
    sendHtmlIndex(req, res, isHead);
    return;
  }

  const relativePath = pathname.replace(/^\/+/, "");
  const resolved = path.resolve(PUBLIC_DIR, relativePath);
  if (!resolved.startsWith(PUBLIC_DIR + path.sep)) {
    res.writeHead(403, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
    res.end("Forbidden");
    return;
  }

  await serveStaticFile(req, res, resolved, isHead, pathname);
});

const port = Number(process.env.PORT) || 8080;
const host = process.env.K_SERVICE ? "0.0.0.0" : "127.0.0.1";

server.listen(port, host, () => {
  console.log(`Server listening on http://localhost:${port}`);
});
