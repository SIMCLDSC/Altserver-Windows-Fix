/*
 * dnssd.lib for the native AltServer for Windows build: forwards the two DNS-SD calls AltServer makes to the
 * Bonjour service's dnssd.dll, which iTunes and iCloud install, loading it when first needed. Like the Bonjour
 * SDK's own static library, AltServer then starts without Bonjour and only Wi-Fi discovery needs it.
 * Build: cl /c /O2 /W4 dnssd_stub.c && lib /OUT:dnssd.lib dnssd_stub.obj
 */
#include <windows.h>
#include "dns_sd.h"

typedef DNSServiceErrorType (DNSSD_API *RegisterFunction)(DNSServiceRef *, DNSServiceFlags, uint32_t, const char *,
    const char *, const char *, const char *, uint16_t, uint16_t, const void *, DNSServiceRegisterReply, void *);
typedef int (DNSSD_API *SockFDFunction)(DNSServiceRef);

static FARPROC LoadDNSSDFunction(const char *name)
{
    static HMODULE library = NULL;
    if (library == NULL)
    {
        library = LoadLibraryA("dnssd.dll");
        if (library == NULL)
        {
            return NULL;
        }
    }
    return GetProcAddress(library, name);
}

DNSServiceErrorType DNSSD_API DNSServiceRegister(DNSServiceRef *sdRef, DNSServiceFlags flags, uint32_t interfaceIndex,
    const char *name, const char *regtype, const char *domain, const char *host, uint16_t port, uint16_t txtLen,
    const void *txtRecord, DNSServiceRegisterReply callBack, void *context)
{
    RegisterFunction function = (RegisterFunction)LoadDNSSDFunction("DNSServiceRegister");
    if (function == NULL)
    {
        return kDNSServiceErr_ServiceNotRunning;
    }
    return function(sdRef, flags, interfaceIndex, name, regtype, domain, host, port, txtLen, txtRecord, callBack, context);
}

int DNSSD_API DNSServiceRefSockFD(DNSServiceRef sdRef)
{
    SockFDFunction function = (SockFDFunction)LoadDNSSDFunction("DNSServiceRefSockFD");
    if (function == NULL)
    {
        return -1;
    }
    return function(sdRef);
}
