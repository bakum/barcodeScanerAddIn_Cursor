#Requires -Version 5.1
<#
.SYNOPSIS
  Build Win32 + x64 Release and recreate dist\barcodeScanerAddIn.zip (1C native add-in layout).

.DESCRIPTION
  Runs cmake presets win32-release and x64-release, then zips to dist\barcodeScanerAddIn.zip:
  MANIFEST.xml, barcodeScanerAddInWin32.dll, barcodeScanerAddInWin64.dll (flat paths inside the zip).

  Optional Linux .so: run scripts/docker-build-linux.ps1 (Docker) for x64, or docker-build-linux.ps1 -Arch i386
  for Lin32; artifacts go to build/linux-release and build/linux32-release. Or pass -LinuxLin64So / -LinuxLin32So,
  or place .so files under those dirs manually.
  If Linux binaries are missing, Linux <component> entries are removed from the copied MANIFEST so
  the zip stays valid for Windows-only installs.

  Requires: CMake on PATH, VS 2022 (see CMakePresets.json), Boost headers.
  CMake default: BOOST_ROOT E:\boost\boost_1_84_0.
  Override with -BoostRoot or env BOOST_ROOT.

.EXAMPLE
  .\Pack-BarcodeScanerAddInZip.ps1 -BoostRoot D:\libs\boost_1_84_0
.EXAMPLE
  .\Pack-BarcodeScanerAddInZip.ps1 -LinuxLin64So \\wsl$\Ubuntu\home\me\barcodeScanerAddIn\build\linux-release\barcodeScanerAddInLin64.so
.EXAMPLE
  .\Pack-BarcodeScanerAddInZip.ps1 -OutDir D:\artifacts
#>
[CmdletBinding()]
param(
    [string] $BoostRoot = $env:BOOST_ROOT,
    [string] $LinuxLin64So,
    [string] $LinuxLin32So,
    [string] $OutDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$ResolvedOutDir = if ($OutDir) { $OutDir } else { (Join-Path $ProjectRoot 'dist') }
$ZipPath = Join-Path $ResolvedOutDir 'barcodeScanerAddIn.zip'
$ManifestPath = Join-Path $ProjectRoot 'MANIFEST.xml'
$Win32BuildDir = Join-Path $ProjectRoot 'build\win32-release'
$X64BuildDir = Join-Path $ProjectRoot 'build\x64-release'

function Invoke-CMakePreset {
    param(
        [Parameter(Mandatory)][string] $PresetName
    )
    $cmakeArgs = @('--preset', $PresetName, '--fresh')
    if ($BoostRoot) {
        $cmakeArgs += "-DBOOST_ROOT=$BoostRoot"
    }
    & cmake @cmakeArgs
}

function Find-ReleaseDll {
    param(
        [Parameter(Mandatory)][string]$BuildDir,
        [Parameter(Mandatory)][string]$FileName
    )
    if (-not (Test-Path -LiteralPath $BuildDir)) {
        return $null
    }
    $direct = Join-Path $BuildDir "Release\$FileName"
    if (Test-Path -LiteralPath $direct) {
        return (Get-Item -LiteralPath $direct)
    }
    Get-ChildItem -LiteralPath $BuildDir -Recurse -Filter $FileName -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match '[\\/]Release[\\/]' } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1
}

function Write-ManifestCopy {
    param(
        [Parameter(Mandatory)][string] $DestinationPath,
        [Parameter(Mandatory)][bool] $IncludeLinux32,
        [Parameter(Mandatory)][bool] $IncludeLinux64
    )
    [xml]$doc = Get-Content -LiteralPath $ManifestPath -Encoding UTF8
    $ns = 'http://v8.1c.ru/8.2/addin/bundle'
    $mgr = New-Object System.Xml.XmlNamespaceManager($doc.NameTable)
    $mgr.AddNamespace('b', $ns)
    if (-not $IncludeLinux64) {
        $n = $doc.SelectSingleNode("//b:component[@os='Linux' and @arch='x86_64']", $mgr)
        if ($n) { [void]$n.ParentNode.RemoveChild($n) }
    }
    if (-not $IncludeLinux32) {
        $n = $doc.SelectSingleNode("//b:component[@os='Linux' and @arch='i386']", $mgr)
        if ($n) { [void]$n.ParentNode.RemoveChild($n) }
    }
    $doc.Save($DestinationPath)
}

if (-not (Test-Path -LiteralPath $ManifestPath)) {
    throw "MANIFEST.xml not found: $ManifestPath"
}

Push-Location $ProjectRoot
try {
    # --fresh: drop stale cache (e.g. after copying the repo to a new path).
    Invoke-CMakePreset -PresetName 'win32-release'
    if ($LASTEXITCODE -ne 0) { throw "cmake --preset win32-release failed: exit $LASTEXITCODE" }

    cmake --build --preset win32-release --config Release
    if ($LASTEXITCODE -ne 0) { throw "cmake --build win32-release Release failed: exit $LASTEXITCODE" }

    Invoke-CMakePreset -PresetName 'x64-release'
    if ($LASTEXITCODE -ne 0) { throw "cmake --preset x64-release failed: exit $LASTEXITCODE" }

    cmake --build --preset x64-release --config Release
    if ($LASTEXITCODE -ne 0) { throw "cmake --build x64-release Release failed: exit $LASTEXITCODE" }
}
finally {
    Pop-Location
}

$dll32 = Find-ReleaseDll -BuildDir $Win32BuildDir -FileName 'barcodeScanerAddInWin32.dll'
$dll64 = Find-ReleaseDll -BuildDir $X64BuildDir -FileName 'barcodeScanerAddInWin64.dll'

if (-not $dll32) {
    throw "barcodeScanerAddInWin32.dll not found under $Win32BuildDir after Release build."
}
if (-not $dll64) {
    throw "barcodeScanerAddInWin64.dll not found under $X64BuildDir after Release build."
}

$autoLin64 = Join-Path $ProjectRoot 'build\linux-release\barcodeScanerAddInLin64.so'
$autoLin32 = Join-Path $ProjectRoot 'build\linux32-release\barcodeScanerAddInLin32.so'
$so64Path = if ($LinuxLin64So) { $LinuxLin64So } elseif (Test-Path -LiteralPath $autoLin64) { $autoLin64 } else { $null }
$so32Path = if ($LinuxLin32So) { $LinuxLin32So } elseif (Test-Path -LiteralPath $autoLin32) { $autoLin32 } else { $null }

$haveLin64 = $null -ne $so64Path -and (Test-Path -LiteralPath $so64Path)
$haveLin32 = $null -ne $so32Path -and (Test-Path -LiteralPath $so32Path)
if ($LinuxLin64So -and -not (Test-Path -LiteralPath $LinuxLin64So)) {
    throw "-LinuxLin64So not found: $LinuxLin64So"
}
if ($LinuxLin32So -and -not (Test-Path -LiteralPath $LinuxLin32So)) {
    throw "-LinuxLin32So not found: $LinuxLin32So"
}
if (-not $haveLin64 -and -not $haveLin32) {
    Write-Warning "Linux .so not found; MANIFEST in zip will list Windows components only."
}

$staging = Join-Path ([System.IO.Path]::GetTempPath()) ("barcodeScanerAddInPack_" + [Guid]::NewGuid().ToString('n'))
New-Item -ItemType Directory -Path $staging | Out-Null
try {
    if (-not (Test-Path -LiteralPath $ResolvedOutDir)) {
        New-Item -ItemType Directory -Path $ResolvedOutDir -Force | Out-Null
    }

    $stagingManifest = Join-Path $staging 'MANIFEST.xml'
    Write-ManifestCopy -DestinationPath $stagingManifest -IncludeLinux32:$haveLin32 -IncludeLinux64:$haveLin64
    Copy-Item -LiteralPath $dll32.FullName -Destination (Join-Path $staging 'barcodeScanerAddInWin32.dll')
    Copy-Item -LiteralPath $dll64.FullName -Destination (Join-Path $staging 'barcodeScanerAddInWin64.dll')
    if ($haveLin64) {
        Copy-Item -LiteralPath $so64Path -Destination (Join-Path $staging 'barcodeScanerAddInLin64.so')
    }
    if ($haveLin32) {
        Copy-Item -LiteralPath $so32Path -Destination (Join-Path $staging 'barcodeScanerAddInLin32.so')
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $ZipPath) {
        Remove-Item -LiteralPath $ZipPath -Force
    }
    [System.IO.Compression.ZipFile]::CreateFromDirectory($staging, $ZipPath, [System.IO.Compression.CompressionLevel]::Optimal, $false)
}
finally {
    Remove-Item -LiteralPath $staging -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host "Created: $ZipPath"
Write-Host ("  Win32: {0} ({1:u})" -f $dll32.FullName, $dll32.LastWriteTimeUtc)
Write-Host ("  x64:   {0} ({1:u})" -f $dll64.FullName, $dll64.LastWriteTimeUtc)
if ($haveLin64) { Write-Host ("  Lin64: {0}" -f $so64Path) }
if ($haveLin32) { Write-Host ("  Lin32: {0}" -f $so32Path) }
