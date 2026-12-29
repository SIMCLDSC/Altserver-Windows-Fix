<#
.SYNOPSIS
    Sets up AltServer for Linux to run on Windows, inside WSL 2.

.DESCRIPTION
    Since 25 and 26 December 2026 Apple refuses sign-ins that don't name the app they are for (-20970), and the
    official AltServer for Windows (1.8.7) fails with it. AltServer for Linux has the fix (patches 0008 and 0009,
    the anisette identity fixes for -29004 and the patched AltStore), so this runs it on Windows in WSL 2
    (Windows Subsystem for Linux), with usbipd-win passing the iPhone's USB connection through to it.

    Run it from a normal PowerShell window, not as administrator. Windows asks before each step that needs
    administrator rights. You can run it again at any time: it skips what is already done.

.PARAMETER Distro
    The WSL distribution to use. Ubuntu by default.

.PARAMETER WiFi
    Also set up Wi-Fi mode (experimental on Windows): WSL's mirrored networking and a firewall rule that lets
    phones on your local network reach AltServer in WSL. Needs Windows 11 22H2 or later.
#>
[CmdletBinding()]
param(
    [string]$Distro = "Ubuntu",
    [string]$Repository = "https://github.com/IStoleThis/Testing.git",
    [string]$Branch = "rewrite",
    [switch]$WiFi
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "common.ps1")

function Write-Step([string]$Text) { Write-Host ""; Write-Host "== $Text" -ForegroundColor Cyan }

function Confirm-Step([string]$Question) {
    $answer = Read-Host "$Question [y/N]"
    return $answer -match '^(y|yes)$'
}

if (Test-Administrator) {
    Write-Warning ("This window runs as administrator. WSL distributions belong to the Windows account that " +
        "installs them, so run setup from a normal PowerShell window unless this is the account you use.")
}

$build = [Environment]::OSVersion.Version.Build
if ($build -lt 19041) {
    throw "WSL 2 needs Windows 10 version 2004 (build 19041) or later. This PC has build $build."
}

# 1. WSL and the Linux distribution
Write-Step "WSL 2 and $Distro"
if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
    throw "wsl.exe isn't on this PC. Update Windows, then run setup again."
}
$distribution = Get-WslDistributions | Where-Object { $_.Name -eq $Distro } | Select-Object -First 1
if (-not $distribution) {
    Write-Host "Installing WSL and $Distro. Windows asks to allow it."
    Write-Host "When $Distro opens, choose a Linux user name and password (they don't have to match Windows)."
    Write-Host "If Windows asks to restart, restart, then run setup again."
    & wsl.exe --install --distribution $Distro
    if ($LASTEXITCODE -ne 0) { throw "wsl --install failed (exit code $LASTEXITCODE)." }
    $distribution = Get-WslDistributions | Where-Object { $_.Name -eq $Distro } | Select-Object -First 1
    if (-not $distribution) {
        Write-Host ""
        Write-Host "Restart Windows if it asked you to, open $Distro once from the Start menu to finish it, then run setup again."
        exit 0
    }
}
if ($distribution.Version -ne 2) {
    Write-Host "$Distro runs on WSL 1, which can't use USB devices. Converting it to WSL 2."
    & wsl.exe --set-version $Distro 2
    if ($LASTEXITCODE -ne 0) { throw "wsl --set-version $Distro 2 failed (exit code $LASTEXITCODE)." }
}
# USB passthrough needs a WSL kernel from 5.10.60.1 on, which any current WSL has
Write-Host "Updating WSL (Windows may ask to allow it)."
& wsl.exe --update
Write-Host "$Distro is installed on WSL 2."

# 2. usbipd-win, which passes the phone's USB connection to WSL
Write-Step "usbipd-win (USB for WSL)"
$usbipd = Find-Usbipd
if (-not $usbipd) {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        throw ("winget isn't available. Install usbipd-win from https://github.com/dorssel/usbipd-win/releases, " +
            "then run setup again.")
    }
    Write-Host "Installing usbipd-win with winget. winget may ask you to accept its source's terms, and Windows asks to allow the installer."
    & winget.exe install --exact --id dorssel.usbipd-win
    $usbipd = Find-Usbipd
    if (-not $usbipd) { throw "usbipd-win didn't install. Install it from https://github.com/dorssel/usbipd-win/releases, then run setup again." }
}
Write-Host "usbipd-win: $(& $usbipd --version)"

# 3. Linux packages and the project, inside WSL
Write-Step "AltServer for Linux inside $Distro"
# Started in this folder, so the script's path needs no quoting. tr removes Windows line endings, in case a ZIP
# download or Git for Windows added them. (No double quotes inside the arguments: Windows PowerShell 5.1 passes
# them to programs wrongly.)
& wsl.exe -d $Distro --cd $PSScriptRoot --exec bash -c 'bash <(tr -d \\r < wsl-setup.sh) $0 $1' $Repository $Branch
if ($LASTEXITCODE -ne 0) { throw "Setting up $Distro failed (exit code $LASTEXITCODE). The messages above say why." }
$restartNeeded = (& wsl.exe -d $Distro --exec bash -c 'test -e ~/.altserver-wsl-restart-needed && rm ~/.altserver-wsl-restart-needed && echo yes') -eq "yes"

# 4. Wi-Fi mode (optional, experimental)
if ($WiFi) {
    Write-Step "Wi-Fi mode (experimental)"
    if ($build -lt 22621) {
        Write-Warning "Wi-Fi mode needs WSL's mirrored networking, which needs Windows 11 22H2 or later. Skipping it; USB still works."
    }
    else {
        $configPath = Join-Path $env:USERPROFILE ".wslconfig"
        $config = ""
        if (Test-Path $configPath) { $config = Get-Content -Raw $configPath }
        if ($config -match '(?im)^\s*networkingMode\s*=\s*mirrored\s*$') {
            Write-Host "WSL already uses mirrored networking."
        }
        elseif ($config -match '(?im)^\s*networkingMode\s*=\s*(\S+)') {
            Write-Warning "$configPath sets networkingMode=$($Matches[1]). Wi-Fi mode needs networkingMode=mirrored; change it yourself if nothing else needs the current mode."
        }
        elseif (Confirm-Step "Turn on WSL's mirrored networking in $configPath, so phones on your network can reach AltServer?") {
            if (Test-Path $configPath) { Copy-Item $configPath "$configPath.bak" -Force; Write-Host "Saved a copy as $configPath.bak" }
            if ($config -match '(?im)^\s*\[wsl2\]\s*$') {
                $config = $config -replace '(?im)^(\s*\[wsl2\]\s*)$', "`$1`r`nnetworkingMode=mirrored"
            }
            else {
                $config = $config.TrimEnd() + "`r`n`r`n[wsl2]`r`nnetworkingMode=mirrored`r`n"
            }
            Set-Content -Path $configPath -Value $config.TrimStart() -NoNewline -Encoding ASCII
            $restartNeeded = $true
        }

        # AltServer listens on a port the system picks, and phones announce themselves with mDNS (UDP 5353), so the
        # rule allows the private address ranges rather than one port. It applies to WSL only.
        $ruleName = "AltServerWSL-LocalNetwork"
        if (Get-NetFirewallHyperVRule -Name $ruleName -ErrorAction SilentlyContinue) {
            Write-Host "The firewall rule for phones on your local network is already there."
        }
        elseif (Confirm-Step "Add a firewall rule that lets devices on your local network (private addresses only) reach WSL?") {
            $command = "New-NetFirewallHyperVRule -Name '$ruleName' -DisplayName 'AltServer for Linux (WSL): local network' " +
                "-Direction Inbound -VMCreatorId '$WslVmCreatorId' -Action Allow " +
                "-RemoteAddresses 10.0.0.0/8,172.16.0.0/12,192.168.0.0/16,169.254.0.0/16"
            $exitCode = Invoke-Elevated -FilePath "powershell.exe" -ArgumentList @("-NoProfile", "-Command", $command)
            if ($exitCode -ne 0) { Write-Warning "Adding the firewall rule failed (exit code $exitCode). Wi-Fi mode may not find your phone." }
        }
    }
}

# 5. Restart WSL if a setting changed
if ($restartNeeded) {
    Write-Step "Restart WSL"
    Write-Host "The new WSL settings start after WSL restarts. This closes every open WSL window."
    if (Confirm-Step "Restart WSL now?") {
        & wsl.exe --shutdown
    }
    else {
        Write-Host "Run 'wsl --shutdown' later, before you start AltServer."
    }
}

Write-Step "Done"
Write-Host "Start AltServer with 'Start AltServer.bat' in the project folder."
Write-Host "Before you do, quit the official AltServer from the system tray, so only one AltServer talks to your phone."
