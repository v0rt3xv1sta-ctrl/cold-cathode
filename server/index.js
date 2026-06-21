// Cold Cathode — local Rec Room preservation server.
//
// Listens on HTTP (80) and, if certs exist, HTTPS (443). One HTTPS listener
// serves every *.rec.net subdomain because the cert SAN covers the wildcard.
// Requests are dispatched by Host header to handlers in routes/, and everything
// — handled or not — is logged to captures/requests.jsonl for reverse-engineering.

const http = require("http");
const https = require("https");
const fs = require("fs");

const config = require("./config");
const capture = require("./lib/capture");
const { handlers } = require("./routes");

// Read the full request body (handlers want POST'd credentials, etc.).
function readBody(req) {
  return new Promise((resolve) => {
    const chunks = [];
    req.on("data", (c) => chunks.push(c));
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", () => resolve(Buffer.alloc(0)));
  });
}

async function dispatch(req, res) {
  const rawBody = await readBody(req);
  const host = String(req.headers.host || "").split(":")[0].toLowerCase();

  // Parse the body as JSON or form-encoded so handlers can read fields uniformly.
  let parsedBody = {};
  const ctype = req.headers["content-type"] || "";
  try {
    if (ctype.includes("application/json")) parsedBody = JSON.parse(rawBody.toString("utf8") || "{}");
    else if (ctype.includes("form-urlencoded"))
      parsedBody = Object.fromEntries(new URLSearchParams(rawBody.toString("utf8")));
  } catch {
    /* leave parsedBody empty; raw body is still captured */
  }

  const ctx = {
    body: parsedBody,
    query: new URL(req.url, "http://x").searchParams,
  };

  let handled = false;
  try {
    const handler = handlers[host];
    if (handler) handled = handler(req, res, ctx) === true;
  } catch (err) {
    console.error(`[error] ${host}${req.url}:`, err.message);
  }

  // Fall-through: permissive capture keeps the client progressing.
  if (!handled && !res.headersSent) {
    if (config.permissiveCapture) {
      const body = Buffer.from("{}");
      res.writeHead(200, { "Content-Type": "application/json", "Content-Length": body.length });
      res.end(body);
    } else {
      res.writeHead(404, { "Content-Type": "application/json" });
      res.end("{}");
    }
  }

  capture.record(req, { host, body: rawBody, handled, status: res.statusCode });
}

// HTTP ----------------------------------------------------------------------
http
  .createServer((req, res) => void dispatch(req, res))
  .listen(config.httpPort, config.bindHost, () =>
    console.log(`HTTP  listening on ${config.bindHost}:${config.httpPort}`)
  )
  .on("error", (e) => console.error(`HTTP  failed (${e.code}). Need admin for :80?`));

// HTTPS (only if certs are present) -----------------------------------------
if (fs.existsSync(config.tls.key) && fs.existsSync(config.tls.cert)) {
  https
    .createServer(
      { key: fs.readFileSync(config.tls.key), cert: fs.readFileSync(config.tls.cert) },
      (req, res) => void dispatch(req, res)
    )
    .listen(config.httpsPort, config.bindHost, () =>
      console.log(`HTTPS listening on ${config.bindHost}:${config.httpsPort}`)
    )
    .on("error", (e) => console.error(`HTTPS failed (${e.code}). Need admin for :443?`));
} else {
  console.log("HTTPS disabled — no certs yet. Run tools/gen-cert to enable it.");
}

console.log("Capturing to", config.captureFile);
console.log("Watch the [MISS] lines: those are endpoints still needing a handler.\n");
