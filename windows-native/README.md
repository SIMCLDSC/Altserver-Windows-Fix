# AltServer for Windows, community build

A native AltServer for Windows with the fix for Apple's `-20970` sign-in error, built from AltStore's own
AltServer for Windows source. It runs like the official app, from the system tray, with no WSL.

> **Status:** experimental and not yet tested on a real PC. The GitHub Actions build hasn't run yet either. If
> you'd rather have what the Linux version has today, use [WSL instead](../windows/README.md).

## Why

Since 25 and 26 December 2026, Apple refuses Apple ID sign-ins that don't name the app they are for. The official
AltServer for Windows 1.8.7 doesn't name one, so sideloading fails with "Your account information was entered
incorrectly. (-20970)" ([altstoreio/AltStore#1924](https://github.com/altstoreio/AltStore/issues/1924)).

AltStore has published AltServer for Windows' source only up to 1.7.5
([rileytestut/AltServer-Windows](https://github.com/rileytestut/AltServer-Windows), branch `arm_1.7.5_jayce`,
September 2026). This build is that source with two patches:

- `patches/0001-…`: names Xcode in every sign-in request, as
  [rileytestut/AltSign#68](https://github.com/rileytestut/AltSign/pull/68) and the Linux build's patches `0008` and
  `0009` do: `"capp": "Xcode"` in the client data of the password and app-token steps, and
  `X-Apple-Client-App-Name` and `X-Apple-I-Client-Bundle-Id` in the sign-in and two-factor requests.
- `patches/0002-…`: turns off the official auto-update, which would replace this build with 1.8.7 and bring the
  error back. **Check for Updates** says where to find new community builds instead.

The rest of the Linux build's sign-in patches don't carry over. On Windows, AltServer gets its anisette data from
iCloud for Windows on your PC, not from an anisette server, and 1.7.5 already sends each sign-in request on its own
connection.

## What it lacks compared with the official 1.8.7

From [AltStore's release notes](https://faq.altstore.io/release-notes/altserver):

| Official release | Change | In this build |
|---|---|---|
| 1.8 | Remote AltServer setup | No |
| 1.8 | ARM on Windows | No (x86 only, which runs on ARM PCs through emulation) |
| 1.8.3 | Fixes 503 and -80046 errors | Unknown: the change isn't public |
| 1.8.4 | Fixes 415 errors | Unknown: the change isn't public |
| 1.8.6 | Fixes repeated two-factor prompts, "A Mac with macOS 10.13 or later is required" and codes by text message | Unknown: the change isn't public (1.7.5 already supports codes by text message) |

AltServer 1.7.5 also finds iCloud's sign-in functions at fixed places in iCloud for Windows. If a newer iCloud
moved them, sign-in fails with an anisette error; the official 1.8.x may have updated this.

## Use it

You need iTunes and iCloud for Windows from Apple's website (not the Microsoft Store versions), as for the official
AltServer.

1. Download `AltServer-Windows-community.zip` from this repository's
   [`altserver-windows-community` release](https://github.com/IStoleThis/Testing/releases/tag/altserver-windows-community)
   and extract it.
2. Quit the official AltServer from the system tray, and turn off its **Launch at Login**.
3. Open `AltServer.exe`. Windows SmartScreen says it doesn't know the app, because the build isn't signed: choose
   **More info → Run anyway** only if you trust this repository's build.
4. Install AltStore with it as usual. Then install the **patched AltStore** on the phone, because the official
   AltStore signs in on the phone the old way and gets `-20970` too: download `AltStore-patched.ipa` from the
   [`altstore-patched` release](https://github.com/IStoleThis/Testing/releases/tag/altstore-patched) and use
   **Sideload .ipa** in AltServer's tray menu.

To go back, quit this build and open the official AltServer again.

## Build it yourself

On Windows with Visual Studio 2022 (Desktop development with C++, plus C++ Clang tools for Windows), Git and
[vcpkg](https://github.com/microsoft/vcpkg):

```powershell
.\windows-native\prepare.ps1 -Destination C:\src\AltServer-Windows
# vcpkg 2026.05.25 or older: later releases dropped cpprestsdk
vcpkg install --triplet x86-windows cpprestsdk openssl libiconv zlib dirent getopt
vcpkg integrate install
# In a "x86 Native Tools Command Prompt for VS 2022", build the Bonjour stub as the workflow does, then:
msbuild C:\src\AltServer-Windows\AltServer.sln -t:AltServer -p:Configuration=Release -p:Platform=x86
```

`.github/workflows/build-altserver-windows.yml` does the same on GitHub's Windows runners and publishes the zip.

`bonjour/` replaces Apple's Bonjour SDK, which needs an Apple developer download: `dns_sd.h` declares the two
DNS-SD functions AltServer uses, and `dnssd_stub.c` passes them to the Bonjour service (`dnssd.dll`) that iTunes and
iCloud install.

## Files

| File | What it is |
|---|---|
| `versions.env` | The AltServer-Windows commit it builds and the release it publishes to. |
| `prepare.ps1` | Gets that source, applies the patches and the libimobiledevice sources, and adjusts the projects for Visual Studio 2022 and vcpkg. |
| `patches/` | The changes to AltServer-Windows, as `git format-patch` files. |
| `bonjour/` | The Bonjour SDK stand-in. |
