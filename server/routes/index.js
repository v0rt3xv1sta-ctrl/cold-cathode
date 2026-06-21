// Host-based router. The Rec Room backend is split across subdomains, so we
// dispatch on the Host header first, then on a loose path match. These handlers
// are SCAFFOLDS: enough structure for the client's startup handshake, with the
// exact shapes still to be confirmed from captures (see captures/requests.jsonl).
//
// Returning the right thing here is the actual reverse-engineering work. Each
// handler notes what's known vs. guessed.

const store = require("../lib/store");

// Helpers -------------------------------------------------------------------

function json(res, status, obj) {
  const body = Buffer.from(JSON.stringify(obj));
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": body.length,
  });
  res.end(body);
}

// A throwaway bearer token. Old builds generally don't verify a real signature;
// when we learn the expected JWT shape, mint a proper one here.
function fakeToken(accountId) {
  return Buffer.from(`coldcathode:${accountId}:${Date.now()}`).toString("base64url");
}

// Handlers by host ----------------------------------------------------------
// Each returns true if it handled the request, false to fall through to capture.

const handlers = {
  // auth.rec.net — issue a token for whatever credentials are presented.
  "auth.rec.net"(req, res, ctx) {
    if (/token|oauth|login|signin/i.test(req.url)) {
      const username =
        ctx.query.get("username") || ctx.body.username || "Player";
      const acct = store.getOrCreateAccount(username);
      json(res, 200, {
        access_token: fakeToken(acct.accountId),
        token_type: "Bearer",
        expires_in: 86400,
        accountId: acct.accountId,
      });
      return true;
    }
    return false;
  },

  // accounts.rec.net / api.rec.net — "who am I" and general account reads.
  "accounts.rec.net": accountLike,
  "api.rec.net": accountLike,
  "apim.rec.net": accountLike,

  // rooms.rec.net / discovery.rec.net — room listings.
  "rooms.rec.net": roomLike,
  "discovery.rec.net": roomLike,

  // lists.rec.net — friends / blocks. Empty lists are a valid first answer.
  "lists.rec.net"(req, res) {
    json(res, 200, []);
    return true;
  },
};

function accountLike(req, res, ctx) {
  if (/\/(me|account|profile|self)\b/i.test(req.url) || req.url === "/") {
    const acct = store.accounts[0];
    json(res, 200, acct);
    return true;
  }
  if (/config|bootstrap|init|settings/i.test(req.url)) {
    // Client config blob. Real keys unknown; empty object keeps it moving.
    json(res, 200, {});
    return true;
  }
  return false;
}

function roomLike(req, res, ctx) {
  if (/room|hotspot|featured|search|list/i.test(req.url)) {
    json(res, 200, store.rooms);
    return true;
  }
  return false;
}

module.exports = { handlers };
