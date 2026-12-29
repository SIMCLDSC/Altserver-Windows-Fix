# Shared by setup.ps1 and start.ps1. Works in Windows PowerShell 5.1 and PowerShell 7.

# wsl.exe writes UTF-16 unless told otherwise, which breaks reading its output
$env:WSL_UTF8 = "1"

# The Hyper-V firewall's ID for WSL virtual machines (from Microsoft's WSL networking documentation)
$WslVmCreatorId = "{40E0AC32-46A5-438A-A0B2-2B479E8F2E90}"

function Find-Usbipd {
    $command = Get-Command usbipd.exe -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    # winget puts it here, but the PATH of an open window only changes after it is reopened
    $path = Join-Path $env:ProgramFiles "usbipd-win\usbipd.exe"
    if (Test-Path $path) { return $path }
    return $null
}

function Get-WslDistributions {
    # Returns the installed distributions with their WSL version, from `wsl --list --verbose`
    # (Continue: with Stop, Windows PowerShell 5.1 throws on anything a program writes to its error output)
    $ErrorActionPreference = "Continue"
    $output = & wsl.exe --list --verbose 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $output) { return @() }
    $distributions = @()
    foreach ($line in $output) {
        # "* Ubuntu    Running         2" (the * marks the default distribution)
        if ($line -match '^\s*\*?\s*(\S+)\s+(\S+)\s+([12])\s*$' -and $Matches[1] -ne "NAME") {
            $distributions += [pscustomobject]@{ Name = $Matches[1]; State = $Matches[2]; Version = [int]$Matches[3] }
        }
    }
    return $distributions
}

function ConvertFrom-UsbipdList {
    # Finds iPhones, iPads and iPod touches in the output of `usbipd list`, for example
    #   BUSID  VID:PID    DEVICE                                                        STATE
    #   2-3    05ac:12a8  Apple Mobile Device USB Composite Device, Apple Mobile Dev...  Not shared
    # 05ac is Apple; 1290 to 12af are the product IDs usbmuxd's udev rule handles (as main.py's USBPhonePresent).
    param([string[]]$Lines)
    $devices = @()
    foreach ($line in $Lines) {
        if ($line -match '^\s*(\d+-\d+)\s+05ac:(12[89a][0-9a-f])\s+(.+?)\s{2,}(Not shared|Shared|Shared \(forced\)|Attached)\s*$') {
            $devices += [pscustomobject]@{
                BusId       = $Matches[1]
                ProductId   = $Matches[2]
                Description = $Matches[3].Trim()
                State       = $Matches[4]
            }
        }
    }
    return $devices
}

function Get-AppleDevice {
    param([string]$Usbipd)
    $ErrorActionPreference = "Continue"
    $lines = & $Usbipd list 2>$null
    $devices = @(ConvertFrom-UsbipdList -Lines $lines)
    if ($devices.Count -gt 0) { return $devices[0] }
    return $null
}

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-Elevated {
    # Runs one command as administrator. Windows asks the user to allow it.
    param([string]$FilePath, [string[]]$ArgumentList)
    $process = Start-Process -FilePath $FilePath -ArgumentList $ArgumentList -Verb RunAs -Wait -PassThru
    return $process.ExitCode
}
