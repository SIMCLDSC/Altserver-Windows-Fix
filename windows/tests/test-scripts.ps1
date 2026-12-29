# Checks the Windows scripts without a phone or WSL: they parse, and common.ps1 reads usbipd's and wsl's output.
# Runs in CI on windows-latest with Windows PowerShell 5.1 and PowerShell 7.
$ErrorActionPreference = "Stop"
$windows = Split-Path $PSScriptRoot -Parent
$failures = 0

function Assert-Equal($Actual, $Expected, [string]$What) {
    if ($Actual -ne $Expected) {
        Write-Host "FAIL: $What : expected '$Expected', got '$Actual'"
        $script:failures++
    }
    else { Write-Host "ok: $What" }
}

foreach ($file in Get-ChildItem $windows -Filter *.ps1 -Recurse) {
    $tokens = $null; $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    Assert-Equal $errors.Count 0 "$($file.Name) parses"
    foreach ($parseError in $errors) { Write-Host "  $($parseError.Extent.StartLineNumber): $($parseError.Message)" }
}

. (Join-Path $windows "common.ps1")

$list = @(
    "Connected:",
    "BUSID  VID:PID    DEVICE                                                        STATE",
    "1-4    046d:c52b  Logitech USB Input Device, USB Input Device                   Not shared",
    "2-3    05ac:12a8  Apple Mobile Device USB Composite Device, Apple Mobile Dev...  Not shared",
    "",
    "Persisted:",
    "GUID                                  DEVICE",
    "6a5e4c34-1fb3-4b1d-a1e2-6c3d8d6b8f0a  Apple Mobile Device USB Composite Device"
)
$devices = @(ConvertFrom-UsbipdList -Lines $list)
Assert-Equal $devices.Count 1 "usbipd list: one Apple phone"
Assert-Equal $devices[0].BusId "2-3" "usbipd list: bus ID"
Assert-Equal $devices[0].ProductId "12a8" "usbipd list: product ID"
Assert-Equal $devices[0].State "Not shared" "usbipd list: state"

foreach ($state in "Shared", "Shared (forced)", "Attached") {
    $device = @(ConvertFrom-UsbipdList -Lines @("10-1   05AC:12AB  Apple Mobile Device USB Composite Device                     $state"))
    Assert-Equal $device.Count 1 "usbipd list: matches state '$state' and an upper-case vendor"
    Assert-Equal $device[0].State $state "usbipd list: reads state '$state'"
}

# An Apple keyboard (05ac:024f) is not a phone
Assert-Equal @(ConvertFrom-UsbipdList -Lines @("1-2    05ac:024f  Apple Keyboard                                                Not shared")).Count 0 "usbipd list: skips non-phones"

function wsl.exe { @("  NAME            STATE           VERSION", "* Ubuntu          Running         2", "  Debian          Stopped         1"); $global:LASTEXITCODE = 0 }
$distributions = @(Get-WslDistributions)
Assert-Equal $distributions.Count 2 "wsl --list --verbose: two distributions"
Assert-Equal $distributions[0].Name "Ubuntu" "wsl --list --verbose: default distribution's name"
Assert-Equal $distributions[0].Version 2 "wsl --list --verbose: WSL 2"
Assert-Equal $distributions[1].Version 1 "wsl --list --verbose: WSL 1"

if ($failures -gt 0) { Write-Host "$failures failed"; exit 1 }
Write-Host "All passed"
