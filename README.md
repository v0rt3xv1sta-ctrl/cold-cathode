# Cold Cathode

A local **Rec Room preservation server** and **client redirect** for keeping the
game playable after its official shutdown.

> Rec Room's servers were permanently shut down on **June 1, 2026**. Cold Cathode
> is a non-commercial, fan-made preservation project. It is **not affiliated with
> Rec Room Inc.** and **does not redistribute any game code or assets** — you bring
> your own Steam-licensed copy of the client.

## What this is (and isn't, yet)

A *fully playable* re-implementation of Rec Room's backend is a large
reverse-engineering effort — the community project [RestoRoom](https://github.com/RestoRoom/RestoRoom)
is still in the research phase. Cold Cathode gives you the **skeleton plus the
tooling that makes the RE tractable**:

| Piece | Status |
| --- | --- |
| Multi-host server answering every `*.rec.net` subdomain | ✅ runs |
| **Request capture** — logs everything the client asks for | ✅ runs |
| Auth/token, account, room-list scaffolds | ✅ placeholder responses |
| Client redirect via hosts file | ✅ works |
| Client redirect via `version.dll` proxy | ✅ builds; see caveats |
| TLS cert tooling for HTTPS | ✅ works |
| Steam build fetch (your own license) | ✅ script |
| Real protocol bodies (inventory, Photon realtime, voice, etc.) | ❌ needs captures |

The honest path forward: redirect the client here, watch the `[MISS]` lines and
`captures/requests.jsonl` to see exactly what the client expects, and fill in
handlers in `server/routes/`. That loop is the whole game.

## Architecture

```
            ┌────────────────┐      *.rec.net redirected to 127.0.0.1
RecRoom.exe │ redirect layer │────────────────────────────────┐
            │ hosts OR DLL   │                                 ▼
            └────────────────┘                      ┌──────────────────────┐
                                                     │ Cold Cathode server  │
                                                     │  HTTP :80 / HTTPS :443│
                                                     │  routes by Host header│
                                                     │  auth / accounts /    │
                                                     │  rooms / api / ...     │
                                                     │  → captures/*.jsonl    │
                                                     └──────────────────────┘
```

The Rec Room client splits its backend across ~20 `rec.net` subdomains (auth,
accounts, api, rooms, match, econ, cdn, …). One HTTPS listener serves them all
because the generated cert's SAN covers `*.rec.net`.

## Quick start

Server side (any machine with Node 18+):

```bash
npm start                 # plain HTTP on :80 (run elevated for :80/:443)
bash tools/gen-cert.sh    # generate the rec.net TLS cert, then `npm start` again for HTTPS
```

Game side (Windows):

1. **Get the build** — `tools/download-build.ps1 -Username <yourSteam>` pulls
   app `471710`, manifest `7935806666775951302` with DepotDownloader (your copy).
2. **Trust the cert** — run `tools/gen-cert.ps1` elevated, or import `certs/rec.net.crt`
   into *Trusted Root Certification Authorities*.
3. **Redirect** — pick one:
   - **Hosts (easiest):** elevated PowerShell → `redirect/hosts/apply-hosts.ps1`
     (use `-Ip` if the server is on the LAN; `-Remove` to undo).
   - **DLL:** build `redirect/dll` and drop `version.dll` + `redirect.ini` next to
     `RecRoom.exe` (see `redirect/dll/README.md`).
4. Start the server, launch the game, watch the server console.

For testing without admin/ports 80-443:

```bash
PORT_HTTP=8080 PORT_HTTPS=8443 node server/index.js
```

## Reverse-engineering workflow

1. Redirect the client here and launch it.
2. Every request is logged — `[ok ]` = a handler answered, `[MISS]` = fell through.
3. Open `captures/requests.jsonl`; each line is one request (host, method, url,
   headers, body).
4. Add/extend a handler in `server/routes/index.js` for the next `[MISS]`.
5. Repeat. `CAPTURE_PERMISSIVE=0` makes misses return 404 instead of `{}` if you
   need to see hard failures.

## Troubleshooting: "error code SUMMER"

In Rec Room, **SUMMER means the client couldn't reach the rec.net backend** — so
it's the pass/fail indicator for this whole connection layer. Diagnose it in two
steps:

**First, from the game machine, run the connectivity test before launching:**

```powershell
tools\test-connection.ps1                      # local server
tools\test-connection.ps1 -ExpectedIp <serverIP>   # hosted server
```

It checks every subdomain and tells you exactly where the chain breaks:

| Result | Meaning | Fix |
| --- | --- | --- |
| `UNREACHABLE` | redirect not applied, server down, or port blocked | apply the redirect; start the server; open 80/443 |
| wrong IP | redirect points somewhere other than your server | fix `redirect.ini` / `-Ip` |
| `UNTRUSTED` | server reachable but cert not trusted | import `certs/rec.net.crt` into Trusted Root |
| `OK` | connection layer is fine | the problem is in the **responses** → |

**If the test is all-OK but the game still SUMMERs**, the client connected but
didn't accept a response. Use the capture log as the oracle:

- **No lines in `captures/requests.jsonl`** → the client still isn't reaching us
  (often TLS pinning on that build, or a subdomain not in the redirect list).
- **Requests appear, then SUMMER** → look at the *last* request before it gave
  up; that endpoint's response is what the client rejected. Implement it in
  `server/routes/index.js`.

## Layout

```
server/            Node server (no dependencies)
  index.js         HTTP/HTTPS listeners + dispatch + capture
  config.js        ports, cert paths, known rec.net hosts
  routes/index.js  host→handler scaffolds (the RE surface)
  lib/             capture log + JSON store
  data/seed.json   starter accounts + rooms
redirect/
  hosts/           hosts-file redirect (apply-hosts.ps1)
  dll/             version.dll proxy redirect (CMake + MSVC)
tools/
  gen-cert.sh/.ps1 TLS cert for rec.net + *.rec.net
  download-build.ps1  DepotDownloader wrapper (app 471710 + manifest)
```

## Plug into the community

This is meant to feed, not fork, the wider effort. If you capture or implement
something real, share it with:

- **RestoRoom** — current-build server reimplementation: <https://github.com/RestoRoom/RestoRoom>
- **RebornRec** — local server for old 2016–2020 builds: <https://github.com/aqquad/RebornRec>

## Legal & ethics

Preservation of a shut-down game via a clean-room server and your own licensed
client is the same well-trodden ground as SWGEmu, City of Heroes: Homecoming, and
similar. Cold Cathode redistributes no Rec Room code or assets. Don't use it to
impersonate Rec Room Inc., and remember a private server has none of the official
moderation/safety systems — if you host one publicly, that responsibility is yours.

## Sources

- [Rec Room shutdown announcement (blog)](https://blog.recroom.com/posts/schools-out-for-rec-room)
- [Rec Room (video game) — Wikipedia](https://en.wikipedia.org/wiki/Rec_Room_(video_game))
- [RestoRoom subdomain notes](https://github.com/RestoRoom/RestoRoom/blob/main/docs/api/subdomains.md)
