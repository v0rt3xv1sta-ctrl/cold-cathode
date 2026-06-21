// Dead-simple JSON-file persistence for accounts and rooms. No database, no
// dependencies — the goal is "runs with `node server` and nothing else".
// Swap this out for SQLite/Postgres once the protocol is better understood.

const fs = require("fs");
const path = require("path");

const DATA_DIR = path.join(__dirname, "..", "data");
const STATE_FILE = path.join(DATA_DIR, "state.json");
const SEED_FILE = path.join(DATA_DIR, "seed.json");

function load() {
  try {
    return JSON.parse(fs.readFileSync(STATE_FILE, "utf8"));
  } catch {
    // First run: clone the seed so we never mutate the checked-in seed file.
    const seed = JSON.parse(fs.readFileSync(SEED_FILE, "utf8"));
    save(seed);
    return seed;
  }
}

function save(state) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  fs.writeFileSync(STATE_FILE, JSON.stringify(state, null, 2));
}

const state = load();

module.exports = {
  accounts: state.accounts,
  rooms: state.rooms,
  // Look an account up by name, creating it on the fly. Old builds largely trust
  // whatever the auth endpoint hands back, so "log in as anyone" is fine for now.
  getOrCreateAccount(username) {
    let acct = state.accounts.find((a) => a.username.toLowerCase() === String(username).toLowerCase());
    if (!acct) {
      acct = {
        accountId: state.accounts.length + 1,
        username: String(username || "Player"),
        displayName: String(username || "Player"),
        createdAt: new Date().toISOString(),
        platform: "Steam",
      };
      state.accounts.push(acct);
      save(state);
    }
    return acct;
  },
  persist: () => save(state),
};
