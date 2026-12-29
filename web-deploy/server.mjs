import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PUBLIC_DIR = path.join(__dirname, "public");
const INDEX_HTML_TEMPLATE = fs.readFileSync(
  path.join(PUBLIC_DIR, "index.html"),
  "utf8"
);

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
};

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

function serveStaticFile(req, res, filePath, isHead) {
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

  const rangeHeader = req.headers.range;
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

const server = http.createServer((req, res) => {
  const method = req.method || "GET";
  if (method !== "GET" && method !== "HEAD") {
    res.writeHead(405, { ...SECURITY_HEADERS, Allow: "GET, HEAD" });
    res.end("Method Not Allowed");
    return;
  }
  const isHead = method === "HEAD";

  let pathname;
  try {
    pathname = decodeURIComponent(new URL(req.url || "/", "http://localhost").pathname);
  } catch {
    res.writeHead(400, { ...SECURITY_HEADERS, "Content-Type": "text/plain; charset=utf-8" });
    res.end("Bad Request");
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

  serveStaticFile(req, res, resolved, isHead);
});

const port = Number(process.env.PORT) || 8080;
const host = process.env.K_SERVICE ? "0.0.0.0" : "127.0.0.1";

server.listen(port, host, () => {
  console.log(`Server listening on http://localhost:${port}`);
});
