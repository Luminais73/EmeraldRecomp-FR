<#
make_release_fr.ps1 - Windows release build for EmeraldRecomp (France / BPEF).

Adapted from tools\make_release.ps1 (USA only). Windows x64 only.
Produces:  release-stage\EmeraldRecomp-FR-windows-x64-v<Version>.zip
           release-stage\SHA256SUMS.txt

The ROM and the GBA BIOS are NEVER bundled (scanned before zipping).

Prerequisites (already done on your machine):
  - variants\emerald\generated\ filled by gba_recompile (FR ROM)
  - gbarecomp\src\runtime\generated_bios\ filled by gba_recompile --bios
  - MSYS2 MinGW64 toolchain in C:\msys64\mingw64

Usage (from the project root):
  powershell -NoProfile -ExecutionPolicy Bypass -File tools\make_release_fr.ps1 -Version 0.1.0
  ... -NoTcc      skip the tcc overlay toolchain download
  ... -SkipSmoke  skip the headless smoke run
#>
param(
  [Parameter(Mandatory = $true)][string]$Version,
  [string]$Rom,
  [string]$Bios,
  [string]$BuildDir = 'build-release',
  [int]$Jobs = 8,
  [switch]$NoTcc,
  [switch]$SkipSmoke
)
$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Version must be X.Y.Z (got '$Version')" }

$MingwBin = 'C:\msys64\mingw64\bin'
$env:PATH = "$MingwBin;$env:PATH"
$root = Split-Path -Parent $PSScriptRoot
$EngineRoot = (Resolve-Path -LiteralPath (Join-Path $root 'gbarecomp')).Path
$RecompUiRoot = (Resolve-Path -LiteralPath (Join-Path $root 'recomp-ui')).Path
if (-not $Rom)  { $Rom  = Join-Path $root 'variants\emerald\roms\emerald_fra.gba' }
if (-not $Bios) { $Bios = Join-Path $EngineRoot 'bios\gba_bios.bin' }
$Rom  = (Resolve-Path -LiteralPath $Rom).Path
$Bios = (Resolve-Path -LiteralPath $Bios).Path
$out = Join-Path $root 'release-stage'
New-Item -ItemType Directory -Force $out | Out-Null

$FrSha1 = 'ca666651374d89ca439007bed54d839eb7bd14d0'
$romSha = (Get-FileHash -Algorithm SHA1 -LiteralPath $Rom).Hash.ToLowerInvariant()
if ($romSha -ne $FrSha1) { throw "ROM SHA-1 $romSha is not Emerald (France) $FrSha1" }

# ---- 1. Generated inputs must exist --------------------------------------
$gen = Join-Path $root 'variants\emerald\generated'
if (-not (Test-Path (Join-Path $gen 'dispatch_table.cpp'))) { throw "Missing $gen\dispatch_table.cpp - run gba_recompile first." }
if (-not (Get-ChildItem $gen -Filter 'recompiled_*.cpp')) { throw "No recompiled_*.cpp in $gen - run gba_recompile first." }
$genBios = Join-Path $EngineRoot 'src\runtime\generated_bios'
foreach ($n in @('bios_recompiled.cpp', 'bios_recompiled.h', 'bios_dispatch_table.cpp')) {
  if (-not (Test-Path -LiteralPath (Join-Path $genBios $n))) {
    throw "Missing generated BIOS file $genBios\$n. Run: gba_recompile.exe --bios <gba_bios.bin> --config gbarecomp\bios\gba_bios.toml --out gbarecomp\src\runtime\generated_bios"
  }
}

# ---- 2. Configure + build (separate release build dir) -------------------
$build = if ([IO.Path]::IsPathRooted($BuildDir)) { $BuildDir } else { Join-Path $root $BuildDir }
& "$MingwBin\cmake.exe" -S $root -B $build -G Ninja `
    "-DCMAKE_C_COMPILER=$MingwBin/gcc.exe" "-DCMAKE_CXX_COMPILER=$MingwBin/g++.exe" `
    "-DCMAKE_MAKE_PROGRAM=$MingwBin/ninja.exe" -DCMAKE_BUILD_TYPE=Release `
    "-DCMAKE_CXX_FLAGS_RELEASE=-O3 -DNDEBUG" -DGBARECOMP_BUILD_ORACLE=OFF `
    -DGBARECOMP_NETPLAY=ON -DGBARECOMP_GPU_HD_EXPERIMENT=ON
if ($LASTEXITCODE -ne 0) { throw 'configure failed' }
& "$MingwBin\cmake.exe" --build $build --target EmeraldRecomp -j $Jobs
if ($LASTEXITCODE -ne 0) { throw 'build failed' }

# ---- 3. Stage ------------------------------------------------------------
$exe = Join-Path $build 'EmeraldRecomp.exe'
& "$MingwBin\strip.exe" $exe
$stageName = "EmeraldRecomp-FR-windows-x64-v$Version"
$stage = Join-Path $out $stageName
if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item $exe $stage
foreach ($d in @('SDL2.dll', 'libgcc_s_seh-1.dll', 'libstdc++-6.dll', 'libwinpthread-1.dll')) {
  Copy-Item (Join-Path $MingwBin $d) $stage
}
$assets = Join-Path $build 'assets'
if (-not (Test-Path (Join-Path $assets 'img'))) { throw "launcher assets missing: $assets" }
Copy-Item $assets -Destination $stage -Recurse
# Checked-in mod catalog only (never the build dir's remembered selections).
Copy-Item -LiteralPath (Join-Path $root 'mods\preloaded') -Destination (Join-Path $stage 'mods') -Recurse
foreach ($f in @('LICENSE', 'PERMISSIONS.md', 'recomplauncher.json')) {
  Copy-Item -LiteralPath (Join-Path $root $f) -Destination $stage
}
# Runtime display model only (no development metadata).
$sourceToml = [IO.File]::ReadAllText((Join-Path $root 'variants\emerald\game.toml'))
$video = [regex]::Match($sourceToml, '(?ms)^\[video\]\s*\r?\n(.*?)(?=^\[|\z)')
$screen = [regex]::Match($video.Groups[1].Value, '(?m)^\s*screen\s*=\s*"([A-Za-z0-9_-]+)"\s*(?:#.*)?$')
$screenName = if ($screen.Success) { $screen.Groups[1].Value } else { 'raw' }
$rtDir = Join-Path $stage 'variants\emerald'
New-Item -ItemType Directory -Force -Path $rtDir | Out-Null
[IO.File]::WriteAllText((Join-Path $rtDir 'game.toml'), "[video]`nscreen = `"$screenName`"`n")

# Licenses / notices
$fontStage = Join-Path $stage 'licenses\fonts'
New-Item -ItemType Directory -Force -Path $fontStage | Out-Null
foreach ($n in @('LatoLatin-OFL.txt', 'NotoSansSymbols2-OFL.txt', 'OpenMoji-LICENSE.txt')) {
  Copy-Item -LiteralPath (Join-Path $root "tools\release-licenses\$n") -Destination $fontStage
}
# Dependency notices (tolerant replacement for tools\collect_licenses.py:
# needs neither git nor network access).
$licDir = Join-Path $stage 'licenses'
New-Item -ItemType Directory -Force -Path $licDir | Out-Null
$notices = [ordered]@{
  'gbarecomp'       = Join-Path $EngineRoot 'LICENSE'
  'arm-recomp-core' = Join-Path $EngineRoot 'external\arm-recomp-core\LICENSE'
  'recomp-net'      = Join-Path $EngineRoot 'external\recomp-net\LICENSE'
  'rbengine'        = Join-Path $EngineRoot 'external\rbengine\LICENSE'
  'recomp-ui'       = Join-Path $RecompUiRoot 'LICENSE'
  'Dear-ImGui'      = Join-Path $RecompUiRoot 'src\third_party\imgui\LICENSE.txt'
}
foreach ($k in $notices.Keys) {
  if (Test-Path -LiteralPath $notices[$k]) { Copy-Item -LiteralPath $notices[$k] -Destination (Join-Path $licDir "$k.txt") }
  else { Write-Warning "license file not found for ${k}: $($notices[$k])" }
}
$licRoot = Join-Path (Split-Path $MingwBin) 'share\licenses'
foreach ($pkg in @('gcc-libs', 'libwinpthread', 'SDL2')) {
  $dirs = @()
  if (Test-Path -LiteralPath $licRoot) { $dirs = @(Get-ChildItem -LiteralPath $licRoot -Directory | Where-Object { $_.Name -like "*$pkg*" }) }
  if ($dirs.Count -eq 0) { Write-Warning "No MSYS2 license folder matching '*$pkg*' in $licRoot - add its notice manually."; continue }
  foreach ($d in $dirs) { Copy-Item -LiteralPath $d.FullName -Destination (Join-Path $licDir $d.Name) -Recurse -Force }
}

# Optional tcc overlay toolchain (lets players without a compiler self-heal gaps)
if (-not $NoTcc) {
  try {
    & (Join-Path $EngineRoot 'tools\fetch_tcc.ps1') -Toolchain (Join-Path $stage 'overlay_toolchain') -EngineRoot $EngineRoot
  } catch { Write-Warning "tcc overlay toolchain not added: $_" }
}

# Source identities + TinyCC notice (if the overlay toolchain is bundled)
$srcLines = @('# Source identities', '',
  'Engine:   https://github.com/mstan/gbarecomp',
  'Launcher: https://github.com/RetroPortingToolKit/recomp-ui',
  'Title:    EmeraldRecomp, France adaptation (add your repository URL here)', '',
  'Supply your own ROM/BIOS to regenerate the game code.')
if (Test-Path (Join-Path $stage 'overlay_toolchain')) {
  $srcLines += '', 'TinyCC 0.9.27 (LGPL) is bundled in overlay_toolchain. Its source archive and COPYING are in licenses/TinyCC.',
               'Upstream: https://download.savannah.gnu.org/releases/tinycc/tcc-0.9.27.tar.bz2'
  $tccTar = Join-Path $EngineRoot 'tools\_toolchain_cache\tcc-0.9.27.tar.bz2'
  if (Test-Path -LiteralPath $tccTar) {
    $tccOut = Join-Path $licDir 'TinyCC'
    New-Item -ItemType Directory -Force -Path $tccOut | Out-Null
    Copy-Item -LiteralPath $tccTar -Destination $tccOut
    try { & tar.exe -xjf $tccTar -C $tccOut --strip-components=1 'tcc-0.9.27/COPYING' } catch { Write-Warning 'could not extract TinyCC COPYING' }
  } else { Write-Warning 'TinyCC source archive not in tools\_toolchain_cache; add it to licenses\TinyCC (LGPL source offer).' }
}
($srcLines -join "`n") | Out-File (Join-Path $licDir 'SOURCES.md') -Encoding utf8

@"
# Pokemon Emerald (France) - GBA static recompilation (Windows x64) v$Version

UNOFFICIAL French-ROM adaptation of EmeraldRecomp, built on the gbarecomp
framework (https://github.com/mstan/gbarecomp). Function addresses were
remapped from the USA symbols heuristically: expect rough edges. The
widescreen and RTC mods were written for the USA ROM and may misbehave.

## How to run

1. Extract this folder (keep the four DLLs next to EmeraldRecomp.exe).
2. Run EmeraldRecomp.exe. On first launch it asks for:
   - your legally obtained **Pokemon Version Emeraude (France)** ROM (.gba),
     expected SHA-1 ``$FrSha1``
   - a **GBA BIOS** dump (gba_bios.bin).
   The picked paths are cached next to the exe; save data lands there too.

The ROM and BIOS are **never** redistributed - supply your own dumps.
Free software under the PolyForm Noncommercial License 1.0.0 (see LICENSE and
PERMISSIONS.md). Not affiliated with or endorsed by Nintendo, Game Freak or
The Pokemon Company.
"@ | Out-File (Join-Path $stage 'README.md') -Encoding utf8
$netplayDoc = Join-Path $root 'docs\NETPLAY.md'
if (Test-Path $netplayDoc) { Get-Content -LiteralPath $netplayDoc | Add-Content -LiteralPath (Join-Path $stage 'README.md') -Encoding utf8 }

# ---- 4. Refuse to ship private assets ------------------------------------
$bad = @(Get-ChildItem -LiteralPath $stage -Recurse -File | Where-Object {
  $n = $_.Name.ToLowerInvariant()
  if ($n -match '\.(gba|agb|sav)$' -or $n -eq 'gba_bios.bin' -or ($_.Length -eq 16384 -and $n.EndsWith('.bin'))) { return $true }
  if ($_.Length -lt 0xC0) { return $false }
  $fs = [IO.File]::OpenRead($_.FullName)
  try { $h = New-Object byte[] 0xB0; [void]$fs.Read($h, 0, 0xB0) } finally { $fs.Dispose() }
  $code = [Text.Encoding]::ASCII.GetString($h, 0xA0, 16)
  ($code -eq 'POKEMON EMERBPEF') -or ($code -eq 'POKEMON EMERBPEE')
})
if ($bad.Count) { throw "private assets in stage:`n$(($bad | ForEach-Object FullName) -join "`n")" }

# ---- 5. Headless smoke run (scratch copy; the stage stays pristine) ------
if (-not $SkipSmoke) {
  $smoke = Join-Path $env:TEMP "emeraldrecomp-fr-smoke-$Version"
  if (Test-Path $smoke) { Remove-Item $smoke -Recurse -Force }
  Copy-Item $stage $smoke -Recurse
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try {
    $log = & (Join-Path $smoke 'EmeraldRecomp.exe') --no-launcher --no-window --frames 1500 `
        --bios $Bios --rom $Rom --save-path (Join-Path $smoke 'smoke.sav') 2>&1 | Out-String
    $code = $LASTEXITCODE
  } finally { $ErrorActionPreference = $prev; Remove-Item -LiteralPath $smoke -Recurse -Force -ErrorAction SilentlyContinue }
  if ($code -ne 0) { $log; throw "smoke run failed (exit $code)" }
  if ($log -match 'self_heal_coverage=FULLY_STATIC') { Write-Host 'smoke: FULLY_STATIC' }
  else { Write-Warning 'smoke run OK but NOT fully static (expected with the heuristic FR remap): some code is interpreted/self-healed.' }
}

# ---- 6. Zip (forward-slash entry names) + checksums ----------------------
$zip = Join-Path $out "$stageName.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stageFull = [IO.Path]::GetFullPath($stage).TrimEnd('\') + '\'
$files = @(Get-ChildItem -LiteralPath $stage -File -Recurse | Sort-Object FullName)
$archive = [IO.Compression.ZipFile]::Open($zip, [IO.Compression.ZipArchiveMode]::Create)
try {
  foreach ($f in $files) {
    $name = $f.FullName.Substring($stageFull.Length).Replace('\', '/')
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $f.FullName, $name, [IO.Compression.CompressionLevel]::Optimal) | Out-Null
  }
} finally { $archive.Dispose() }
$sha = (Get-FileHash -Algorithm SHA256 -LiteralPath $zip).Hash.ToLowerInvariant()
"$sha  $(Split-Path $zip -Leaf)" | Out-File (Join-Path $out 'SHA256SUMS.txt') -Encoding ascii
Write-Host "OK: $zip"
Write-Host "SHA256: $sha"
