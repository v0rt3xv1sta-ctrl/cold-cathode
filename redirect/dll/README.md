# Redirect DLL (`version.dll` proxy)

Repoints the Rec Room client's `*.rec.net` lookups at your local Cold Cathode
server, without touching Windows-wide settings. This is the self-contained
alternative to the hosts-file method in `../hosts`.

## How it works

1. Windows loads a non-system `version.dll` from the **game folder** before the
   real one in System32 (`version.dll` isn't a protected "KnownDLL").
2. Our proxy forwards every genuine `version.*` call to a renamed copy of the
   real DLL, so the game behaves normally (see `version.def`).
3. On load it IAT-hooks `getaddrinfo` / `GetAddrInfoW` and rewrites any hostname
   ending in `rec.net` to the IP in `redirect.ini` (default `127.0.0.1`).

## Build

64-bit, MSVC. Either:

```cmd
cmake -B build -A x64
cmake --build build --config Release
```

…or from an **x64 Native Tools Command Prompt**:

```cmd
cl /LD /O2 /EHsc src/dllmain.cpp src/hooks.cpp /Fe:version.dll ^
   /link /DEF:version.def ws2_32.lib
```

Output: `version.dll`.

## Install

1. Copy `C:\Windows\System32\version.dll` into the game folder (next to
   `RecRoom.exe`) and **rename it `version_orig.dll`**. (The proxy forwards real
   calls there.)
2. Drop the built `version.dll` and `redirect.ini` next to `RecRoom.exe`.
3. Edit `redirect.ini` if the server is on another machine.
4. Start the Cold Cathode server, then launch the game.

To confirm it loaded, watch `OutputDebugString` (e.g. DebugView) for
`[ColdCathode] redirect installed`.

## Honest caveats

- **IAT hooking only catches imports resolved through the import table.** If a
  particular build resolves `getaddrinfo` dynamically (via `GetProcAddress`),
  this won't intercept it. In that case use the **hosts-file method**
  (`../hosts/apply-hosts.ps1`) — it works at the OS resolver level and is the
  reliable fallback. Both do the same job; pick whichever lands.
- `version.dll` is loaded by most processes, but if a given build doesn't load
  it, rename the proxy to another non-system DLL the game *does* load (e.g.
  `dxgi.dll`/`winhttp.dll`) and forward its exports instead.
- HTTPS still needs the client to trust the local cert — see `../../tools/gen-cert`.
