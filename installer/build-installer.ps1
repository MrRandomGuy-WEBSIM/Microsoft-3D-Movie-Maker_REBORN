[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PayloadDirectory,

    [Parameter(Mandatory = $true)]
    [string]$MainExecutable,

    [string]$Version = "0.1.0",

    [string]$ISCC = ""
)

$ErrorActionPreference = "Stop"
$installerDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = Split-Path -Parent $installerDirectory
$payload = (Resolve-Path $PayloadDirectory).Path
$mainExePath = Join-Path $payload $MainExecutable

$audioRuntimeVersion = "2.4.4"
$fluidSynthArchive = "fluidsynth-$audioRuntimeVersion-winXP-x86.zip"
$fluidSynthUrl = "https://github.com/FluidSynth/fluidsynth/releases/download/v$audioRuntimeVersion/$fluidSynthArchive"
$fluidSynthSha256 = "ADBC42A594285E2588D11F3C6446DB9E059EF72162E405B8FD74A165AF07F4FC"
$soundFontFile = "OPL-3_FM_128M.sf2"
$soundFontUrl = "https://media.githubusercontent.com/media/Mindwerks/opl3-soundfont/master/$soundFontFile"
$soundFontSha1 = "BB14B08AE6F9F5B4B3495FD650C6F794163A39E4"

$audioWork = Join-Path ([System.IO.Path]::GetTempPath()) "3dmm-audio-runtime"
$fluidArchivePath = Join-Path $audioWork $fluidSynthArchive
$fluidExtract = Join-Path $audioWork "fluidsynth"
$soundFontDirectory = Join-Path $payload "soundfonts"
New-Item -ItemType Directory -Force -Path $audioWork, $soundFontDirectory | Out-Null

Write-Host "Preparing the built-in MIDI sound system..."
if (-not (Test-Path -LiteralPath $fluidArchivePath -PathType Leaf)) {
    Invoke-WebRequest -Uri $fluidSynthUrl -OutFile $fluidArchivePath
}
$fluidHash = (Get-FileHash -LiteralPath $fluidArchivePath -Algorithm SHA256).Hash
if ($fluidHash -ne $fluidSynthSha256) {
    Remove-Item -LiteralPath $fluidArchivePath -Force
    throw "The FluidSynth download failed its SHA-256 verification."
}

if (Test-Path -LiteralPath $fluidExtract) {
    Remove-Item -LiteralPath $fluidExtract -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $fluidExtract | Out-Null
Expand-Archive -LiteralPath $fluidArchivePath -DestinationPath $fluidExtract -Force

$fluidDll = Get-ChildItem -LiteralPath $fluidExtract -File -Recurse |
    Where-Object { $_.Name -ieq "libfluidsynth-3.dll" -or $_.Name -ieq "fluidsynth-3.dll" } |
    Select-Object -First 1
if (-not $fluidDll) {
    $availableDlls = (Get-ChildItem -LiteralPath $fluidExtract -Filter "*.dll" -File -Recurse |
        ForEach-Object { $_.FullName.Replace($fluidExtract, "").TrimStart("\\") }) -join ", "
    throw "The 32-bit FluidSynth package did not contain a recognised FluidSynth DLL. DLLs found: $availableDlls"
}
$runtimeDlls = Get-ChildItem -LiteralPath $fluidDll.DirectoryName -Filter "*.dll" -File
foreach ($dll in $runtimeDlls) {
    Copy-Item -LiteralPath $dll.FullName -Destination (Join-Path $payload $dll.Name) -Force
}

# FluidSynth 2.4.4's Windows x86 archive may name the library fluidsynth-3.dll.
# The application probes libfluidsynth-3.dll, so provide that expected alias too.
$stagedFluidDll = Join-Path $payload "libfluidsynth-3.dll"
if (-not (Test-Path -LiteralPath $stagedFluidDll -PathType Leaf)) {
    Copy-Item -LiteralPath (Join-Path $payload $fluidDll.Name) -Destination $stagedFluidDll -Force
}

$soundFontPath = Join-Path $soundFontDirectory $soundFontFile
if (-not (Test-Path -LiteralPath $soundFontPath -PathType Leaf)) {
    Invoke-WebRequest -Uri $soundFontUrl -OutFile $soundFontPath
}
$soundFontHash = (Get-FileHash -LiteralPath $soundFontPath -Algorithm SHA1).Hash
if ($soundFontHash -ne $soundFontSha1) {
    Remove-Item -LiteralPath $soundFontPath -Force
    throw "The OPL-3 music data failed SHA-1 verification. Expected $soundFontSha1 but received $soundFontHash from $soundFontUrl."
}

$fluidLicensePath = Join-Path $payload "FLUIDSYNTH-LICENSE.txt"
Invoke-WebRequest -Uri "https://raw.githubusercontent.com/FluidSynth/fluidsynth/v$audioRuntimeVersion/LICENSE" -OutFile $fluidLicensePath
if (-not (Test-Path -LiteralPath $fluidLicensePath -PathType Leaf) -or
    (Get-Item -LiteralPath $fluidLicensePath).Length -lt 1000) {
    throw "The FluidSynth licence could not be retrieved."
}
@"
FluidSynth $audioRuntimeVersion
FluidSynth is distributed under the GNU Lesser General Public License, version 2.1 or later.
The application loads FluidSynth as a separate DLL at runtime so that the library can be independently replaced.
Corresponding source code for this exact release:
https://github.com/FluidSynth/fluidsynth/tree/v$audioRuntimeVersion
The accompanying FLUIDSYNTH-LICENSE.txt contains the licence terms.
"@ | Set-Content -LiteralPath (Join-Path $payload "FLUIDSYNTH-NOTICE.txt") -Encoding UTF8
@"
OPL-3 FM 128M
Author: Zandro Reveille
Source: https://gitlab.com/psi29a/opl3-soundfont
Licence: Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)
The included music instrument data is distributed unmodified. The complete licence is available at:
https://creativecommons.org/licenses/by-sa/4.0/
"@ | Set-Content -LiteralPath (Join-Path $payload "OPL3-SOUNDFONT-NOTICE.txt") -Encoding UTF8


if (-not (Test-Path -LiteralPath $mainExePath -PathType Leaf)) {
    throw "Main executable not found in payload: $mainExePath"
}

$productDataDirectory = Join-Path $payload "Microsoft Kids\\3D Movie Maker"
$mainChunkPath = Join-Path $productDataDirectory "3dmovie.chk"
if (-not (Test-Path -LiteralPath $mainChunkPath -PathType Leaf)) {
    throw "The staged 3D Movie Maker data is incomplete. Expected the main product resource file at: $mainChunkPath. The installer will not be built without it."
}

if (-not $ISCC) {
    $candidates = @(
        (Join-Path $env:ProgramFiles "Inno Setup 6\ISCC.exe"),
        (Join-Path ${env:ProgramFiles(x86)} "Inno Setup 6\ISCC.exe")
    )
    $ISCC = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}
if (-not $ISCC -or -not (Test-Path -LiteralPath $ISCC -PathType Leaf)) {
    throw "Inno Setup 6 compiler (ISCC.exe) was not found. Install Inno Setup 6 or pass -ISCC."
}

$dist = Join-Path $repoRoot "dist"
New-Item -ItemType Directory -Force -Path $dist | Out-Null
$payloadForCompiler = $payload
$mainExeForCompiler = $MainExecutable.Replace('"', '')
$versionForCompiler = $Version.Replace('"', '')

& $ISCC "/DAppVersion=$versionForCompiler" "/DPayloadDir=$payloadForCompiler" "/DMainExe=$mainExeForCompiler" (Join-Path $installerDirectory "3DMM-Reborn.iss")
if ($LASTEXITCODE -ne 0) {
    throw "Inno Setup failed with exit code $LASTEXITCODE"
}

Write-Host "Installer created in: $(Join-Path $dist 'installer')"
