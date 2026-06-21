// version.dll proxy entry point.
//
// Placed next to RecRoom.exe, Windows loads THIS version.dll before the real one
// (current-directory / app-dir precedence). The .def file forwards every genuine
// version.dll export to C:\Windows\System32\version.dll, so the game's real calls
// still work. On load we kick off the network redirect on a background thread
// (DllMain must not do heavy work / load libraries inline).

#include <windows.h>
#include "hooks.h"

static DWORD WINAPI InitThread(LPVOID) {
    InstallRedirect();
    return 0;
}

BOOL APIENTRY DllMain(HMODULE hModule, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        DisableThreadLibraryCalls(hModule);
        HANDLE t = CreateThread(nullptr, 0, InitThread, nullptr, 0, nullptr);
        if (t) CloseHandle(t);
    }
    return TRUE;
}
