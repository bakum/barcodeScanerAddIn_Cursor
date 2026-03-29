#Requires -Version 5.1
<#
.SYNOPSIS
  Build barcodeScanerAddInLin64.so (amd64) or barcodeScanerAddInLin32.so (i386) in Docker and
  copy it under build/ for Pack-BarcodeScanerAddInZip.ps1.

.DESCRIPTION
  Mounts the repo read-write, installs build deps inside the container, runs CMake + Ninja,
  then copies the shared library to:

    x64:  <repo>\build\linux-release\barcodeScanerAddInLin64.so   (default image ubuntu:24.04)
    i386: <repo>\build\linux32-release\barcodeScanerAddInLin32.so  (default image i386/debian:bookworm-slim)

  i386 uses a native 32-bit image so CMake sees a 32-bit toolchain.

.PARAMETER Arch
  x64 (default) or i386.

.PARAMETER UbuntuImage
  Override the container base image (name kept for compatibility). Default: ubuntu:24.04 (x64),
  i386/debian:bookworm-slim (i386).

.PARAMETER NoClean
  Do not delete the docker build dir before configure (faster rebuild if only project sources changed).

.PARAMETER OutDir
  Destination directory for the .so (defaults: build\linux-release or build\linux32-release).
#>
[CmdletBinding()]
param(
    [ValidateSet('x64', 'i386')]
    [string] $Arch = 'x64',
    [string] $UbuntuImage,
    [switch] $NoClean,
    [string] $OutDir
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$is32 = ($Arch -eq 'i386')

if (-not $UbuntuImage) {
    $UbuntuImage = if ($is32) { 'i386/debian:bookworm-slim' } else { 'ubuntu:24.04' }
}

if (-not $OutDir) {
    $OutDir = if ($is32) {
        Join-Path $ProjectRoot 'build\linux32-release'
    } else {
        Join-Path $ProjectRoot 'build\linux-release'
    }
}

$dockerRel = if ($is32) { 'build\docker-linux32' } else { 'build\docker-linux' }
$dockerPosix = if ($is32) { 'build/docker-linux32' } else { 'build/docker-linux' }
$soName = if ($is32) { 'barcodeScanerAddInLin32.so' } else { 'barcodeScanerAddInLin64.so' }

$steps = [System.Collections.Generic.List[string]]::new()
if (-not $NoClean) {
    $steps.Add("rm -rf $dockerPosix")
}
$steps.Add('export DEBIAN_FRONTEND=noninteractive')
$steps.Add('apt-get update -qq')
$steps.Add('apt-get install -y -qq build-essential cmake ninja-build git libuuid1 uuid-dev libboost-dev ca-certificates >/dev/null')
$steps.Add('export BOOST_ROOT=/usr/include')
$steps.Add("cmake -S . -B $dockerPosix -G Ninja -DCMAKE_BUILD_TYPE=Release -DBOOST_ROOT=/usr/include")
$steps.Add("cmake --build $dockerPosix --parallel `$(nproc)")
$steps.Add("test -f $dockerPosix/$soName")

$bash = $steps -join ' && '

Write-Host "Docker image: $UbuntuImage"
Write-Host "Arch:         $Arch"
Write-Host "Project:      $ProjectRoot"
Write-Host "Build dir:    $(Join-Path $ProjectRoot $dockerRel)"

& docker run --rm `
    -v "${ProjectRoot}:/work:rw" `
    -w /work `
    $UbuntuImage `
    bash -lc $bash

if ($LASTEXITCODE -ne 0) {
    throw "docker build failed with exit code $LASTEXITCODE"
}

$builtSo = Join-Path (Join-Path $ProjectRoot $dockerRel) $soName
if (-not (Test-Path -LiteralPath $builtSo)) {
    throw "Expected artifact not found: $builtSo"
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$dest = Join-Path $OutDir $soName
Copy-Item -LiteralPath $builtSo -Destination $dest -Force

Write-Host "Copied: $dest"
if ($is32) {
    Write-Host "Pack-BarcodeScanerAddInZip.ps1 picks up build\linux32-release\barcodeScanerAddInLin32.so automatically."
} else {
    Write-Host "Pack-BarcodeScanerAddInZip.ps1 picks up build\linux-release\barcodeScanerAddInLin64.so automatically."
}
