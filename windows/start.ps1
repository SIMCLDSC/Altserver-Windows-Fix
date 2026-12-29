<#
.SYNOPSIS
    Starts AltServer for Linux in WSL and passes your iPhone's USB connection to it.

.DESCRIPTION
    Run setup.ps1 once first. While this window is open, the phone belongs to AltServer in WSL and Windows
    programs (iTunes, the official AltServer) don't see it. Closing AltServer (e in its menu, or closing the
    window) gives the phone back to Windows.

.PARAMETER Distro
    The WSL distribution setup.ps1 used. Ubuntu by default.
#>
[CmdletBinding()]
param(
    [string]$Distro = "Ubuntu",
    [string]$Folder = "AltServer-Linux"
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "common.ps1")

$usbipd = Find-Usbipd
if (-not $usbipd) { throw "usbipd-win isn't installed. Run setup.ps1 first." }
if (-not (Get-WslDistributions | Where-Object { $_.Name -eq $Distro })) { throw "WSL has no $Distro. Run setup.ps1 first." }

if (Get-Process -Name AltServer -ErrorAction SilentlyContinue) {
    Write-Warning "The official AltServer is running. Quit it from the system tray first, so only one AltServer talks to your phone."
}

# Keeps WSL running, because usbipd can only attach a device to a running WSL
$keepAlive = Start-Process -FilePath wsl.exe -ArgumentList @("-d", $Distro, "--exec", "sleep", "infinity") -WindowStyle Hidden -PassThru
$attach = $null
$device = $null
$busId = $null

try {
    Write-Host "Looking for your iPhone or iPad on USB. Plug it in and unlock it."
    $deadline = (Get-Date).AddSeconds(30)
    while (-not ($device = Get-AppleDevice -Usbipd $usbipd) -and (Get-Date) -lt $deadline) { Start-Sleep -Seconds 2 }

    if (-not $device) {
        Write-Host "No iPhone or iPad found on USB. AltServer starts anyway, for phones set up for Wi-Fi mode."
    }
    else {
        $busId = $device.BusId
        Write-Host "Found $($device.Description) on USB port $busId."
        if ($device.State -eq "Not shared") {
            # Sharing a device with WSL needs administrator rights once per device and port; usbipd remembers it
            Write-Host "Sharing it with WSL for the first time. Windows asks to allow usbipd."
            $exitCode = Invoke-Elevated -FilePath $usbipd -ArgumentList @("bind", "--busid", $device.BusId)
            if ($exitCode -ne 0) {
                throw ("usbipd couldn't share the phone (exit code $exitCode). If another program holds it, try " +
                    "'usbipd bind --force --busid $($device.BusId)' in an administrator PowerShell window.")
            }
        }

        # One attach first, in this window, so that a failure shows usbipd's reason instead of only "Failed to attach"
        $ErrorActionPreference = "Continue"
        $firstAttach = & $usbipd attach --wsl --busid $busId 2>&1
        $firstExit = $LASTEXITCODE
        $ErrorActionPreference = "Stop"
        if ($firstExit -ne 0 -and ($firstAttach -join " ") -match "used by Windows|--force") {
            # Apple Mobile Device Service (iTunes) holds the phone. A forced share gives it to WSL instead; iTunes and
            # the official AltServer then don't see it until 'usbipd unbind --busid <port>'.
            Write-Host ""
            Write-Host "Windows (Apple Mobile Device Service, from iTunes) is holding the phone, so WSL can't have it."
            Write-Host "A forced share gives the phone to WSL. iTunes won't see it until you run 'usbipd unbind --busid $busId' as administrator."
            $answer = Read-Host "Force-share the phone with WSL? Windows asks to allow usbipd [y/N]"
            if ($answer -match '^(y|yes)$') {
                $exitCode = Invoke-Elevated -FilePath $usbipd -ArgumentList @("bind", "--force", "--busid", $busId)
                if ($exitCode -ne 0) { Write-Warning "usbipd bind --force failed (exit code $exitCode)." }
                else {
                    Write-Host "Unplug the phone and plug it back in now, then press Enter."
                    [void](Read-Host)
                    $ErrorActionPreference = "Continue"
                    $firstAttach = & $usbipd attach --wsl --busid $busId 2>&1
                    $firstExit = $LASTEXITCODE
                    $ErrorActionPreference = "Stop"
                }
            }
        }
        if ($firstExit -ne 0) {
            Write-Warning "usbipd couldn't attach the phone to WSL (exit code $firstExit). What it said:"
            $firstAttach | ForEach-Object { Write-Host "  $_" }
        }

        # --auto-attach attaches it again when the phone reconnects (after Trust, a restart or a new cable)
        $attach = Start-Process -FilePath $usbipd -ArgumentList @("attach", "--wsl", "--busid", $device.BusId, "--auto-attach") `
            -WindowStyle Minimized -PassThru
        $deadline = (Get-Date).AddSeconds(20)
        do {
            Start-Sleep -Seconds 1
            $device = Get-AppleDevice -Usbipd $usbipd
        } while ($device -and $device.State -ne "Attached" -and (Get-Date) -lt $deadline -and -not $attach.HasExited)

        if ($device -and $device.State -eq "Attached") {
            Write-Host "The phone is connected to WSL."
        }
        else {
            Write-Warning "The phone didn't attach to WSL. The minimized usbipd window says why; AltServer starts anyway."
        }
    }

    Write-Host ""
    & wsl.exe -d $Distro --cd "~" --exec bash -lc "cd ~/$Folder && exec python3 main.py"
}
finally {
    if ($attach -and -not $attach.HasExited) { Stop-Process -Id $attach.Id -ErrorAction SilentlyContinue }
    if ($busId) {
        # Gives the phone back to Windows. It stays shared, so next time needs no administrator rights.
        $ErrorActionPreference = "Continue"
        & $usbipd detach --busid $busId 2>$null | Out-Null
    }
    if ($keepAlive -and -not $keepAlive.HasExited) { Stop-Process -Id $keepAlive.Id -ErrorAction SilentlyContinue }
}
