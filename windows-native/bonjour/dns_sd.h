/*
 * The part of Apple's DNS Service Discovery API (dns_sd.h) that AltServer uses: registering the
 * _altserver._tcp service so AltStore finds it on the network. AltServer for Windows is built against the
 * Bonjour SDK, which needs an Apple developer download; this header and dnssd_stub.c take its place.
 * The types, values and calling convention match Apple's documented API, so AltServer's code compiles
 * unchanged and calls the Bonjour service (dnssd.dll) that iTunes and iCloud install.
 */
#ifndef ALTSERVER_DNS_SD_H
#define ALTSERVER_DNS_SD_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32)
#define DNSSD_API __stdcall
#else
#define DNSSD_API
#endif

typedef struct _DNSServiceRef_t *DNSServiceRef;
typedef uint32_t DNSServiceFlags;
typedef int32_t DNSServiceErrorType;

enum
{
    kDNSServiceErr_NoError = 0,
    kDNSServiceErr_Unknown = -65537,
    kDNSServiceErr_ServiceNotRunning = -65563
};

typedef void (DNSSD_API *DNSServiceRegisterReply)(
    DNSServiceRef sdRef,
    DNSServiceFlags flags,
    DNSServiceErrorType errorCode,
    const char *name,
    const char *regtype,
    const char *domain,
    void *context);

DNSServiceErrorType DNSSD_API DNSServiceRegister(
    DNSServiceRef *sdRef,
    DNSServiceFlags flags,
    uint32_t interfaceIndex,
    const char *name,
    const char *regtype,
    const char *domain,
    const char *host,
    uint16_t port,
    uint16_t txtLen,
    const void *txtRecord,
    DNSServiceRegisterReply callBack,
    void *context);

int DNSSD_API DNSServiceRefSockFD(DNSServiceRef sdRef);

#ifdef __cplusplus
}
#endif

#endif
