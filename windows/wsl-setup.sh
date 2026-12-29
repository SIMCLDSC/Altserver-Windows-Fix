#!/usr/bin/env bash
# Runs inside WSL (setup.ps1 starts it): installs what AltServer for Linux needs on Ubuntu and gets the project.
# Usage: bash wsl-setup.sh [repository] [branch]
set -euo pipefail

REPOSITORY="${1:-https://github.com/IStoleThis/Testing.git}"
BRANCH="${2:-rewrite}"
TARGET="$HOME/AltServer-Linux"

if ! command -v apt-get >/dev/null; then
    echo "This setup is written for Ubuntu or Debian in WSL. Install the packages listed in README.md yourself."
    exit 1
fi

echo
echo "Installing the Linux packages AltServer needs. Ubuntu asks for the password you made for it."
sudo apt-get update

# Some library packages have different names in different Ubuntu releases (Ubuntu 26.04 renamed libimobiledevice6
# to libimobiledevice-1.0-6), so this takes the first name of each group that the release has.
first_available() {
    local name
    for name in "$@"; do
        if [ -n "$(apt-cache policy "$name" 2>/dev/null | awk '/Candidate:/ && $2 != "(none)" {print $2}')" ]; then
            echo "$name"
            return 0
        fi
    done
    return 1
}

# The same packages as README.md's Ubuntu / Debian step, plus usbutils (lsusb) to check that the phone arrived.
# libimobiledevice-utils brings the libimobiledevice library itself, whatever it's called.
packages=(python3 python3-requests curl git usbmuxd libimobiledevice-utils avahi-daemon usbutils)
# AltServer's Wi-Fi announcements need Avahi's DNS-SD compatibility library
if dnssd=$(first_available libavahi-compat-libdnssd1 libavahi-compat-libdnssd-dev); then
    packages+=("$dnssd")
else
    echo "This Ubuntu release has no Avahi DNS-SD compatibility library. Skipping it; Wi-Fi mode may not work."
fi
sudo apt-get install -y "${packages[@]}"

# AltServer announces itself to AltStore with Avahi, which systemd starts. WSL turns systemd on for new Ubuntu
# installs, but not for older ones.
if [ "$(ps -p 1 -o comm= 2>/dev/null)" != "systemd" ]; then
    if grep -qs '^\s*systemd\s*=\s*true' /etc/wsl.conf; then
        echo "systemd is turned on in /etc/wsl.conf but isn't running yet."
    else
        echo "Turning on systemd in /etc/wsl.conf, so Avahi starts with Ubuntu."
        if grep -qs '^\s*\[boot\]' /etc/wsl.conf; then
            sudo sed -i '/^\s*\[boot\]/a systemd=true' /etc/wsl.conf
        else
            printf '\n[boot]\nsystemd=true\n' | sudo tee -a /etc/wsl.conf >/dev/null
        fi
    fi
    echo "It starts after WSL restarts: setup.ps1 offers to restart it at the end."
    touch "$HOME/.altserver-wsl-restart-needed"
else
    sudo systemctl enable --now avahi-daemon >/dev/null 2>&1 || true
fi

echo
if [ -d "$TARGET/.git" ]; then
    echo "Updating AltServer for Linux in ~/AltServer-Linux"
    git -C "$TARGET" pull --ff-only
else
    echo "Downloading AltServer for Linux to ~/AltServer-Linux"
    git clone --branch "$BRANCH" "$REPOSITORY" "$TARGET"
fi

echo
echo "Linux side ready. main.py downloads its helper programs the first time it starts."
