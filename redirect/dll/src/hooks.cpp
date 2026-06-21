// Network redirect via IAT hooking.
//
// Rec Room (Unity) resolves *.rec.net through ws2_32's getaddrinfo/GetAddrInfoW.
// We walk every loaded module's import table, find those two imports, and swap
// the function pointer for ours. Our version checks the hostname: if it ends in
// "rec.net" we substitute the configured target IP before calling the real
// resolver, so the client connects to the local Cold Cathode server instead.
//
// NOTE: IAT hooking only catches imports resolved through the import table. If a
// build resolves getaddrinfo dynamically via GetProcAddress, this won't catch it
// and you should use the hosts-file method (redirect/hosts) instead. Both achieve
// the same result; the hosts method is the reliable fallback.

#include "hooks.h"
#include <ws2tcpip.h>
#include <tlhelp32.h>
#include <string>
#include <cstring>

#pragma comment(lib, "ws2_32.lib")

namespace {

char g_targetIp[64] = "127.0.0.1";

using getaddrinfo_t = int(WSAAPI*)(PCSTR, PCSTR, const ADDRINFOA*, PADDRINFOA*);
using GetAddrInfoW_t = int(WSAAPI*)(PCWSTR, PCWSTR, const ADDRINFOW*, PADDRINFOW*);

getaddrinfo_t  real_getaddrinfo  = nullptr;
GetAddrInfoW_t real_GetAddrInfoW = nullptr;

// Case-insensitive "does host end with rec.net" test.
bool IsRecNet(const std::string& host) {
    static const std::string suffix = "rec.net";
    if (host.size() < suffix.size()) return false;
    std::string tail = host.substr(host.size() - suffix.size());
    for (auto& c : tail) c = (char)tolower((unsigned char)c);
    // Match "rec.net" and "*.rec.net" (the char before the suffix is '.').
    if (tail != suffix) return false;
    return host.size() == suffix.size() || host[host.size() - suffix.size() - 1] == '.';
}

int WSAAPI Hook_getaddrinfo(PCSTR node, PCSTR service, const ADDRINFOA* hints, PADDRINFOA* res) {
    if (node && IsRecNet(node)) {
        OutputDebugStringA(("[ColdCathode] redirect (A): " + std::string(node) + "\n").c_str());
        return real_getaddrinfo(g_targetIp, service, hints, res);
    }
    return real_getaddrinfo(node, service, hints, res);
}

int WSAAPI Hook_GetAddrInfoW(PCWSTR node, PCWSTR service, const ADDRINFOW* hints, PADDRINFOW* res) {
    if (node) {
        std::wstring wnode(node);
        std::string narrow(wnode.begin(), wnode.end());
        if (IsRecNet(narrow)) {
            OutputDebugStringA(("[ColdCathode] redirect (W): " + narrow + "\n").c_str());
            std::wstring wip(g_targetIp, g_targetIp + strlen(g_targetIp));
            return real_GetAddrInfoW(wip.c_str(), service, hints, res);
        }
    }
    return real_GetAddrInfoW(node, service, hints, res);
}

// Replace the IAT entry for `dll!func` in `module` with `replacement`, returning
// the original pointer (so we only capture the real resolver once).
void* HookIat(HMODULE module, const char* dll, const char* func, void* replacement) {
    auto base = (BYTE*)module;
    auto dos = (IMAGE_DOS_HEADER*)base;
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) return nullptr;
    auto nt = (IMAGE_NT_HEADERS*)(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE) return nullptr;

    auto importDirRva = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress;
    if (!importDirRva) return nullptr;
    auto imports = (IMAGE_IMPORT_DESCRIPTOR*)(base + importDirRva);

    void* original = nullptr;
    for (; imports->Name; ++imports) {
        const char* modName = (const char*)(base + imports->Name);
        if (_stricmp(modName, dll) != 0) continue;

        auto thunk = (IMAGE_THUNK_DATA*)(base + imports->FirstThunk);
        auto origThunk = (IMAGE_THUNK_DATA*)(base + (imports->OriginalFirstThunk ? imports->OriginalFirstThunk
                                                                                 : imports->FirstThunk));
        for (; origThunk->u1.AddressOfData; ++thunk, ++origThunk) {
            if (origThunk->u1.Ordinal & IMAGE_ORDINAL_FLAG) continue; // imported by ordinal
            auto byName = (IMAGE_IMPORT_BY_NAME*)(base + origThunk->u1.AddressOfData);
            if (strcmp((const char*)byName->Name, func) != 0) continue;

            DWORD old;
            VirtualProtect(&thunk->u1.Function, sizeof(void*), PAGE_READWRITE, &old);
            original = (void*)thunk->u1.Function;
            thunk->u1.Function = (ULONGLONG)replacement;
            VirtualProtect(&thunk->u1.Function, sizeof(void*), old, &old);
        }
    }
    return original;
}

// Read target IP from redirect.ini next to this DLL: [redirect] ip=...
void LoadConfig(HMODULE self) {
    char path[MAX_PATH];
    GetModuleFileNameA(self, path, MAX_PATH);
    std::string dir(path);
    dir = dir.substr(0, dir.find_last_of("\\/"));
    std::string ini = dir + "\\redirect.ini";
    GetPrivateProfileStringA("redirect", "ip", "127.0.0.1", g_targetIp, sizeof(g_targetIp), ini.c_str());
}

} // namespace

void InstallRedirect() {
    HMODULE self = nullptr;
    GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                       GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                       (LPCSTR)&InstallRedirect, &self);
    LoadConfig(self);

    // Capture the genuine resolvers up front.
    HMODULE ws2 = LoadLibraryA("ws2_32.dll");
    real_getaddrinfo  = (getaddrinfo_t)GetProcAddress(ws2, "getaddrinfo");
    real_GetAddrInfoW = (GetAddrInfoW_t)GetProcAddress(ws2, "GetAddrInfoW");
    if (!real_getaddrinfo || !real_GetAddrInfoW) return;

    // Hook the import in every currently-loaded module.
    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPMODULE, GetCurrentProcessId());
    if (snap == INVALID_HANDLE_VALUE) return;
    MODULEENTRY32 me{ sizeof(me) };
    for (BOOL ok = Module32First(snap, &me); ok; ok = Module32Next(snap, &me)) {
        if (me.hModule == self) continue; // don't hook ourselves
        HookIat(me.hModule, "ws2_32.dll", "getaddrinfo",  (void*)Hook_getaddrinfo);
        HookIat(me.hModule, "ws2_32.dll", "GetAddrInfoW", (void*)Hook_GetAddrInfoW);
    }
    CloseHandle(snap);
    OutputDebugStringA(("[ColdCathode] redirect installed -> " + std::string(g_targetIp) + "\n").c_str());
}
