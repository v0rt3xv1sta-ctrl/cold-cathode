// Request capture: the single most useful thing for advancing the emulator.
// Every request the game client makes is appended to captures/requests.jsonl as
// one JSON object per line, and echoed to the console. Diff this file against
// your handlers to see exactly what to implement next.

const fs = require("fs");
const path = require("path");
const config = require("../config");

let stream = null;

function ensureStream() {
  if (stream) return stream;
  fs.mkdirSync(path.dirname(config.captureFile), { recursive: true });
  stream = fs.createWriteStream(config.captureFile, { flags: "a" });
  return stream;
}

// Records one request. `handled` indicates whether a real handler answered it
// (false means it fell through to the permissive-capture default).
function record(req, { host, body, handled, status }) {
  const entry = {
    t: new Date().toISOString(),
    host,
    method: req.method,
    url: req.url,
    handled: !!handled,
    status,
    headers: req.headers,
    body: body && body.length ? body.toString("utf8").slice(0, 8192) : "",
  };

  try {
    ensureStream().write(JSON.stringify(entry) + "\n");
  } catch (err) {
    console.error("[capture] failed to write:", err.message);
  }

  const tag = handled ? "ok " : "MISS";
  console.log(`[${tag}] ${req.method.padEnd(4)} ${host}${req.url}`);
}

module.exports = { record };
