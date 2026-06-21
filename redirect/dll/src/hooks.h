#pragma once
#include <windows.h>

// Installs the network redirect. Reads the target IP from redirect.ini next to
// the DLL (default 127.0.0.1), then IAT-hooks getaddrinfo / GetAddrInfoW in every
// loaded module so that any lookup ending in "rec.net" resolves to that IP.
void InstallRedirect();
