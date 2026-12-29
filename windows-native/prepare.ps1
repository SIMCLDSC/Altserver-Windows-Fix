<#
.SYNOPSIS
    Gets AltServer for Windows 1.7.5 and applies this repository's patches, ready to build.

.DESCRIPTION
    Used by .github/workflows/build-altserver-windows.yml, and by anyone who builds it themselves (see README.md).
    It clones rileytestut/AltServer-Windows at the commit in versions.env, applies patches/*.patch, gets the
    libimobiledevice sources libimobiledevice-vs builds from, and makes the projects buildable with Visual Studio
    2022: the v143 toolset in place of v142 and v145, and vcpkg's packages in place of paths on Riley's PC.

.PARAMETER Destination
    An empty or missing folder.
#>
param(
    [Parameter(Mandatory = $true)][string]$Destination
)

$ErrorActionPreference = "Stop"
$here = $PSScriptRoot

$versions = @{}
foreach ($line in Get-Content (Join-Path $here "versions.env")) {
    if ($line -match '^\s*([A-Z_]+)=(\S+)\s*$') { $versions[$Matches[1]] = $Matches[2] }
}
$commit = $versions["ALTSERVER_WINDOWS_COMMIT"]
if (-not $commit) { throw "versions.env has no ALTSERVER_WINDOWS_COMMIT" }

if ((Test-Path $Destination) -and (Get-ChildItem $Destination -Force | Select-Object -First 1)) {
    throw "$Destination is not empty"
}

function Invoke-Git {
    & git @args
    if ($LASTEXITCODE -ne 0) { throw "git $args failed (exit code $LASTEXITCODE)" }
}

# Keep the sources' line endings exactly, so the patches (CRLF, from AltServer-Windows) apply
Invoke-Git -c core.autocrlf=false init -q $Destination
Push-Location $Destination
try {
    Invoke-Git config core.autocrlf false
    Invoke-Git fetch -q --depth 1 https://github.com/rileytestut/AltServer-Windows $commit
    Invoke-Git -c advice.detachedHead=false checkout -q FETCH_HEAD
    Invoke-Git submodule update -q --init --recursive

    foreach ($patch in Get-ChildItem (Join-Path $here "patches") -Filter *.patch | Sort-Object Name) {
        Write-Host "Applying $($patch.Name)"
        Invoke-Git apply --whitespace=nowarn $patch.FullName
    }

    # The libimobiledevice sources (libimobiledevice-win32's msvc branches) that libimobiledevice-vs builds
    Push-Location "Dependencies\libimobiledevice-vs"
    try {
        foreach ($repository in "libplist", "libusbmuxd", "libimobiledevice") {
            Invoke-Git clone -q --depth 1 --single-branch --branch msvc/master "https://github.com/libimobiledevice-win32/$repository"
            Write-Host "$repository at $(& git -C $repository rev-parse HEAD)"
        }
    }
    finally { Pop-Location }

    foreach ($project in Get-ChildItem -Recurse -Filter *.vcxproj) {
        $text = [IO.File]::ReadAllText($project.FullName)
        $changed = $text -replace '<PlatformToolset>v14[0-25]</PlatformToolset>', '<PlatformToolset>v143</PlatformToolset>'
        # Riley's own vcpkg folder; vcpkg's MSBuild integration adds the packages instead
        $changed = $changed -replace 'C:\\Users\\User\\Documents\\vcpkg\\packages\\cpprestsdk_x86-windows\\lib;', ''
        if ($changed -ne $text) {
            [IO.File]::WriteAllText($project.FullName, $changed)
            Write-Host "Adjusted $($project.Name) for Visual Studio 2022"
        }
    }

    # Dependencies\Libraries holds OpenSSL 1.1 import libraries, which ldid would link against with OpenSSL 3's headers.
    # Riley's PC found OpenSSL 3 first; here vcpkg's OpenSSL 3 takes their place.
    foreach ($library in "libcrypto.lib", "libssl.lib", "libeay32.lib", "ssleay32.lib") {
        Remove-Item "Dependencies\Libraries\$library" -ErrorAction SilentlyContinue
    }

    # Resource.rc points at icons on Riley's PC; use the copies in the repository (paths relative to AltServer\)
    $rc = "AltServer\Resource.rc"
    $reader = New-Object IO.StreamReader((Resolve-Path $rc).Path, $true)
    $text = $reader.ReadToEnd(); $encoding = $reader.CurrentEncoding; $reader.Close()
    $text = $text.Replace('C:\\Users\\Riley\\OneDrive\\Developer\\AltServer\\Resources\\Icon.ico', '..\\Resources\\Icon.ico')
    $text = $text.Replace('C:\\Users\\Riley\\OneDrive\\Developer\\menubaricon_dark.ico', 'MenuBarIcon.ico')
    if ($text.Contains('C:\\Users\\Riley')) { throw "Resource.rc still points at files on Riley's PC" }
    [IO.File]::WriteAllText((Resolve-Path $rc).Path, $text, $encoding)
}
finally { Pop-Location }

Write-Host "AltServer for Windows with the community patches is ready in $Destination"
