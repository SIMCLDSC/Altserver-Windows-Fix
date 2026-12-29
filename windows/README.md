# AltServer for Linux on Windows

Since 25 and 26 December 2026, Apple refuses Apple ID sign-ins that don't name the app they are for. The official
AltServer for Windows (1.8.7) doesn't name one, so sideloading fails with:

> Your account information was entered incorrectly. (-20970)

([altstoreio/AltStore#1924](https://github.com/altstoreio/AltStore/issues/1924)). There's no fixed official build
yet. AltServer for Windows is only open source up to 1.7.5; an experimental native build of that source with the
fix is in [windows-native/](../windows-native/README.md).

AltServer for Linux has the fix: the patched AltServer (patches `0008` and `0009` in
[`altserver/`](../altserver/README.md) name Xcode in every sign-in request), new anisette identities with the serial
number Apple accepts (`-29004`), and the patched AltStore for the phone (menu option `i`). This folder runs that
same AltServer for Linux on Windows, inside **WSL 2** (Windows Subsystem for Linux). **usbipd-win** passes the
phone's USB connection through to it. Nothing on Windows itself is patched, and the official AltServer stays
installed: you only quit it while you use this.

> **Status:** USB is the supported way on Windows. Wi-Fi mode depends on WSL's mirrored networking and is
> experimental. None of this has been tested on a real Windows PC yet; please report what works.

## What you need

- Windows 10 version 2004 (build 19041) or later, or Windows 11. Wi-Fi mode needs Windows 11 22H2 or later.
- Virtualization turned on in the PC's firmware (most PCs have it on; WSL tells you if not).
- Your iPhone or iPad, its USB cable, and your Apple account.
- About 2 GB of free disk space for Ubuntu.

## Set it up (once)

1. Download this project: **Code → Download ZIP** on GitHub, then extract it, or `git clone` it.
2. Quit the official AltServer from the system tray.
3. Double-click **`Setup AltServer for Windows.bat`** in the project folder. It:
   - installs WSL 2 and Ubuntu if you don't have them (Ubuntu asks you to choose a Linux user name and password;
     if Windows asks to restart, restart and run setup again);
   - installs [usbipd-win](https://github.com/dorssel/usbipd-win) with winget;
   - installs the same Linux packages as the main [README](../README.md#ubuntu--debian) inside Ubuntu, turns on
     systemd there if it's off (Avahi needs it), and downloads AltServer for Linux to `~/AltServer-Linux` in Ubuntu.

   Windows asks before each step that needs administrator rights. You can run setup again at any time; it skips
   what's already done.

For Wi-Fi mode too, open PowerShell in the project folder and run
`& '.\Setup AltServer for Windows.bat' -WiFi`. That also asks before it turns on WSL's mirrored networking in your
`.wslconfig` (it saves a copy as `.wslconfig.bak`) and before it adds a firewall rule that lets devices with
private network addresses reach WSL.

## Use it

1. Quit the official AltServer from the system tray.
2. Plug in your iPhone and unlock it.
3. Double-click **`Start AltServer.bat`**.
   - The first time, Windows asks to allow **usbipd** to share the phone with WSL. Later starts don't ask.
   - A minimized usbipd window keeps the phone connected to WSL, also after you tap Trust or it reconnects.
   - AltServer for Linux starts in the same window, with the same menu as on Linux. Ubuntu asks for your Linux
     password, because AltServer starts usbmuxd and netmuxd with `sudo`.
4. AltServer starts in Wi-Fi mode. **For USB, press `t`** (USB tethered mode).
5. On the phone, tap **Trust** if it asks, then:
   - press `i` to install the patched AltStore (it signs in with the fix), or `f` to install another `.ipa`;
   - if the phone shows `-29004` ("possible environment mismatch"), press `a`, then try again.
6. Press `e` to stop AltServer. The phone goes back to Windows (iTunes and the official AltServer can see it again).

While AltServer for Linux runs, AltStore on the phone can refresh apps over the USB cable. With Wi-Fi mode set up,
press `w` instead of `t` to refresh over Wi-Fi, as described in the main [README](../README.md#wi-fi-refresh).

## Troubleshooting

**"Device busy" or "used by Windows".** Apple Mobile Device Service (from iTunes) holds the phone. Start AltServer
offers to force-share it (`usbipd bind --force --busid <BUSID>`, as administrator). While it's force-shared, iTunes
and the official AltServer don't see the phone; `usbipd unbind --busid <BUSID>` as administrator gives it back.

**The phone isn't found.** Unlock it and try another cable or port. In PowerShell, `usbipd list` should show
`05ac:12..  Apple Mobile Device USB ...`. If sharing fails because another program holds the phone, run
`usbipd bind --force --busid <BUSID>` in an administrator PowerShell window (it uses the BUSID from `usbipd list`),
then start again.

**The phone is attached but AltServer doesn't list it.** In AltServer press `t` (USB mode only sees a phone in
tethered mode). In Ubuntu, `lsusb` should list an Apple device and `idevice_id -l` your phone's UDID. If not, run
`wsl --update` in PowerShell, restart WSL with `wsl --shutdown`, and start again.

**Setup said systemd was turned on.** Restart WSL (setup offers to, or run `wsl --shutdown`) before you start
AltServer.

**Wi-Fi mode doesn't find the phone.** Check that `.wslconfig` has `networkingMode=mirrored` under `[wsl2]` and
that WSL was restarted afterwards. Guest networks and client isolation block it, as on Linux. If it still doesn't
work, use USB.

**Apple sign-in fails.** See [Apple sign-in and Anisette](../README.md#apple-sign-in-and-anisette) and
[docs/apple-sign-in.md](../docs/apple-sign-in.md); the codes mean the same on Windows.

## Undo it

- Remove the phone's sharing: `usbipd unbind --all` in an administrator PowerShell window.
- Remove the firewall rule (Wi-Fi mode only): `Remove-NetFirewallHyperVRule -Name AltServerWSL-LocalNetwork` as administrator.
- Restore networking: put back `%USERPROFILE%\.wslconfig.bak`, or delete the `networkingMode=mirrored` line.
- Remove the project from Ubuntu: `rm -rf ~/AltServer-Linux` in Ubuntu. Uninstall Ubuntu and usbipd-win from
  Windows Settings → Apps if nothing else uses them.

## How the Windows files work

| File | What it does |
|---|---|
| `Setup AltServer for Windows.bat` | Runs `windows/setup.ps1` without changing PowerShell's script policy. |
| `Start AltServer.bat` | Runs `windows/start.ps1` the same way. |
| `windows/setup.ps1` | Checks Windows, installs WSL 2 + Ubuntu and usbipd-win, runs `wsl-setup.sh` in Ubuntu, and optionally sets up Wi-Fi mode. |
| `windows/wsl-setup.sh` | Inside Ubuntu: installs the Linux packages, turns on systemd if needed, clones or updates `~/AltServer-Linux`. |
| `windows/start.ps1` | Finds the phone (USB vendor `05ac`, the product IDs usbmuxd handles), shares and attaches it to WSL with usbipd, runs `main.py`, and detaches the phone when it ends. |
| `windows/common.ps1` | Helpers the two scripts share. |
