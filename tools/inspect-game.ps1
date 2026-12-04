<#
.SYNOPSIS
  Read-only scan of a Munchkin Digital install on Windows. It finds where the
  game keeps its UI and card text, so we can choose how to build the PT-BR mod.

.DESCRIPTION
  This script modifies no game files. It writes:
    analysis\report.md   - what it found (send this file back to Claude)
    analysis\copied\     - copies of the files that contain localization text

  The analysis\ folder is in .gitignore. Do not commit it: the game's text is copyrighted.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\inspect-game.ps1
  powershell -ExecutionPolicy Bypass -File tools\inspect-game.ps1 -GamePath "D:\SteamLibrary\steamapps\common\Munchkin Digital"
#>
param(
  [string]$GamePath = "",
  [string]$OutDir = (Join-Path (Split-Path $PSScriptRoot -Parent) "analysis"),
  # Files larger than this are scanned in chunks; nothing is skipped.
  [int]$ChunkMB = 64
)

$ErrorActionPreference = "Continue"
$AppId = "1722860"

function Find-GamePath {
  $steam = $null
  foreach ($key in "HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "HKLM:\SOFTWARE\Valve\Steam") {
    $p = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
    if ($p.SteamPath) { $steam = $p.SteamPath; break }
    if ($p.InstallPath) { $steam = $p.InstallPath; break }
  }
  $libraries = @()
  if ($steam) {
    $libraries += $steam
    $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
    if (Test-Path $vdf) {
      Select-String -Path $vdf -Pattern '"path"\s+"([^"]+)"' | ForEach-Object {
        $libraries += ($_.Matches[0].Groups[1].Value -replace '\\\\', '\')
      }
    }
  }
  foreach ($lib in ($libraries | Select-Object -Unique)) {
    $manifest = Join-Path $lib "steamapps\appmanifest_$AppId.acf"
    if (Test-Path $manifest) {
      $dir = (Select-String -Path $manifest -Pattern '"installdir"\s+"([^"]+)"').Matches[0].Groups[1].Value
      $candidate = Join-Path $lib "steamapps\common\$dir"
      if (Test-Path $candidate) { return $candidate }
    }
    $candidate = Join-Path $lib "steamapps\common\Munchkin Digital"
    if (Test-Path $candidate) { return $candidate }
  }
  return $null
}

if (-not $GamePath) { $GamePath = Find-GamePath }
if (-not $GamePath -or -not (Test-Path $GamePath)) {
  Write-Error "Munchkin Digital not found. Run again with -GamePath ""<folder that contains Munchkin.exe>""."
  exit 1
}
$GamePath = (Resolve-Path $GamePath).Path
New-Item -ItemType Directory -Force -Path $OutDir, (Join-Path $OutDir "copied") | Out-Null
$report = Join-Path $OutDir "report.md"
$lines = New-Object System.Collections.Generic.List[string]
function Add([string]$s = "") { $lines.Add($s) }
function Size([long]$b) { if ($b -ge 1GB) { "{0:N2} GB" -f ($b / 1GB) } elseif ($b -ge 1MB) { "{0:N1} MB" -f ($b / 1MB) } else { "{0:N0} KB" -f ($b / 1KB) } }

Write-Host "Game folder: $GamePath"
Add "# Munchkin Digital - localization scan"
Add ""
Add "- Scanned: $(Get-Date -Format s)"
Add "- Game folder: ``$GamePath``"
Add ""

# 1. Folder tree (depth 4) and the large files
Add "## 1. Folder tree (depth 4)"
Add '```'
$root = $GamePath.TrimEnd('\')
Get-ChildItem -Path $root -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
  ($_.FullName.Substring($root.Length).Split('\').Count - 1) -le 4
} | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring($root.Length + 1)
  $depth = $rel.Split('\').Count - 1
  $name = ("  " * $depth) + $_.Name
  if ($_.PSIsContainer) { Add "$name\" } else { Add ("{0}  ({1})" -f $name, (Size $_.Length)) }
}
Add '```'
Add ""
Add "### Files larger than 5 MB"
Add '```'
$all = Get-ChildItem -Path $root -Recurse -File -Force -ErrorAction SilentlyContinue
$all | Where-Object { $_.Length -gt 5MB } | Sort-Object Length -Descending | ForEach-Object {
  Add ("{0,10}  {1}" -f (Size $_.Length), $_.FullName.Substring($root.Length + 1))
}
Add '```'
Add ""

# 2. Unity version, scripting backend
Add "## 2. Unity version"
$dataDir = Get-ChildItem -Path $root -Directory | Where-Object { $_.Name -like "*_Data" } | Select-Object -First 1
$player = Join-Path $root "UnityPlayer.dll"
if (Test-Path $player) { Add "- UnityPlayer.dll version: $((Get-Item $player).VersionInfo.FileVersion)" }
if ($dataDir) {
  $ggm = Join-Path $dataDir.FullName "globalgamemanagers"
  if (Test-Path $ggm) {
    $fs = [IO.File]::OpenRead($ggm); $buf = New-Object byte[] 256; [void]$fs.Read($buf, 0, 256); $fs.Close()
    $txt = [Text.Encoding]::ASCII.GetString($buf)
    $m = [regex]::Match($txt, '\d{4}\.\d+\.\d+[abfp]\d+|\d{1,2}\.\d+\.\d+[abfp]\d+')
    if ($m.Success) { Add "- globalgamemanagers header: $($m.Value)" }
  }
  Add "- Data folder: ``$($dataDir.Name)``"
}
$il2cpp = Test-Path (Join-Path $root "GameAssembly.dll")
$mono = $dataDir -and (Test-Path (Join-Path $dataDir.FullName "Managed\Assembly-CSharp.dll"))
Add "- Scripting backend: $(if ($il2cpp) { 'IL2CPP (GameAssembly.dll present)' } elseif ($mono) { 'Mono (Managed\Assembly-CSharp.dll present)' } else { 'unknown' })"
Add ""

# 3. StreamingAssets
Add "## 3. StreamingAssets"
$sa = if ($dataDir) { Join-Path $dataDir.FullName "StreamingAssets" } else { $null }
if ($sa -and (Test-Path $sa)) {
  $saFiles = Get-ChildItem -Path $sa -Recurse -File -ErrorAction SilentlyContinue
  Add "- Exists: ``$($sa.Substring($root.Length + 1))``, $($saFiles.Count) files, $(Size (($saFiles | Measure-Object Length -Sum).Sum))"
  Add "- Addressables (aa\\ folder): $(Test-Path (Join-Path $sa 'aa'))"
  Add ""
  Add "File types:"
  Add '```'
  $saFiles | Group-Object Extension | Sort-Object Count -Descending | ForEach-Object { Add ("{0,6}  {1}" -f $_.Count, $(if ($_.Name) { $_.Name } else { '(no extension)' })) }
  Add '```'
  Add "Text-like files (json/csv/xml/txt/po/yaml/tsv/loc):"
  Add '```'
  $saFiles | Where-Object { $_.Extension -match '^\.(json|csv|tsv|xml|txt|po|pot|yaml|yml|loc|lang|bytes)$' } | ForEach-Object {
    Add ("{0,10}  {1}" -f (Size $_.Length), $_.FullName.Substring($root.Length + 1))
  }
  Add '```'
} else {
  Add "- StreamingAssets does not exist."
}
Add ""

# 4. Search every file for the probe strings, in ASCII/UTF-8 and UTF-16LE
Add "## 4. Files that contain localization markers"
$probes = @(
  "Kick Open the Door", "Go Up a Level", "Kill the Monster", "Loot the Room", "Look for Trouble",
  "StringTable", "Localization", "I2Languages", "LanguageSource", "LocalizedString", "es-419", "pt-BR", "Portugu"
)
$patterns = @()
foreach ($p in $probes) {
  $patterns += ,@($p, "utf8", [Text.Encoding]::UTF8.GetBytes($p))
  $patterns += ,@($p, "utf16", [Text.Encoding]::Unicode.GetBytes($p))
}
# Latin1 maps each byte to one char, so IndexOf over a Latin1 string is a byte search.
$latin1 = [Text.Encoding]::GetEncoding(28591)
foreach ($pat in $patterns) { $pat[2] = $latin1.GetString($pat[2]) }
$hits = @{}
$chunk = $ChunkMB * 1MB
$overlap = 256
$i = 0
foreach ($f in $all) {
  $i++
  Write-Progress -Activity "Scanning files" -Status $f.Name -PercentComplete ([int](100 * $i / $all.Count))
  $found = New-Object System.Collections.Generic.HashSet[string]
  try {
    $fs = [IO.File]::OpenRead($f.FullName)
    $buf = New-Object byte[] ($chunk + $overlap)
    $carry = 0
    while ($true) {
      $read = $fs.Read($buf, $carry, $chunk)
      if ($read -le 0) { break }
      $len = $carry + $read
      $hay = $latin1.GetString($buf, 0, $len)
      foreach ($pat in $patterns) {
        $key = "$($pat[0]) [$($pat[1])]"
        if (-not $found.Contains($key) -and $hay.IndexOf($pat[2], [StringComparison]::Ordinal) -ge 0) { [void]$found.Add($key) }
      }
      $carry = [Math]::Min($overlap, $len)
      [Array]::Copy($buf, $len - $carry, $buf, 0, $carry)
    }
    $fs.Close()
  } catch { Add "- could not read ``$($f.Name)``: $($_.Exception.Message)" }
  if ($found.Count -gt 0) { $hits[$f.FullName] = @($found) }
}
Write-Progress -Activity "Scanning files" -Completed
if ($hits.Count -eq 0) {
  Add "No file contains the probe strings in plain bytes. The text is probably in LZ4/LZMA-compressed"
  Add "asset bundles or encrypted. Next step: open the bundles with AssetRipper or UABEA."
} else {
  Add "| File | Size | Matched |"
  Add "|---|---|---|"
  foreach ($k in ($hits.Keys | Sort-Object)) {
    Add ("| ``{0}`` | {1} | {2} |" -f $k.Substring($root.Length + 1), (Size (Get-Item $k).Length), ($hits[$k] -join ", "))
  }
}
Add ""

# 5. Preview text matches, copy every matching file
Add "## 5. Previews and copied files"
$textExt = '^\.(json|csv|tsv|xml|txt|po|pot|yaml|yml|loc|lang)$'
foreach ($k in ($hits.Keys | Sort-Object)) {
  $item = Get-Item $k
  $rel = $k.Substring($root.Length + 1)
  $dest = Join-Path (Join-Path $OutDir "copied") $rel
  if ($item.Length -gt 500MB) { Add "- not copied (over 500 MB): ``$rel`` ($(Size $item.Length))"; continue }
  New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
  Copy-Item -LiteralPath $k -Destination $dest -Force
  Add "- copied ``$rel`` ($(Size $item.Length)) to ``analysis\copied\$rel``"
  if ($item.Extension -match $textExt) {
    Add '```'
    Get-Content -LiteralPath $k -TotalCount 60 | ForEach-Object { Add $_ }
    Add '```'
  }
}
Add ""

# 6. User data, PlayerPrefs (language setting)
Add "## 6. User data and settings"
$lowLow = Join-Path $env:USERPROFILE "AppData\LocalLow"
Get-ChildItem -Path $lowLow -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'dire|wolf|munchkin|asmodee|steve jackson' } | ForEach-Object {
  Add "### ``$($_.FullName)``"
  Add '```'
  Get-ChildItem -Path $_.FullName -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
    Add ("{0}{1}" -f $_.FullName.Substring($lowLow.Length + 1), $(if ($_.PSIsContainer) { '\' } else { "  ($(Size $_.Length))" }))
  }
  Add '```'
}
Add "### PlayerPrefs (registry HKCU\Software\<company>\<product>)"
Get-ChildItem -Path "HKCU:\Software" -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match 'dire|wolf|munchkin|asmodee' } | ForEach-Object {
  Get-ChildItem -Path $_.PSPath -ErrorAction SilentlyContinue | ForEach-Object {
    Add "- ``$($_.Name)``"
    $props = Get-ItemProperty -Path $_.PSPath
    $props.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' -and $_.Name -match 'lang|locale|culture|loc' } | ForEach-Object {
      $v = $_.Value; if ($v -is [byte[]]) { $v = [Text.Encoding]::UTF8.GetString($v).TrimEnd([char]0) }
      Add "  - ``$($_.Name)`` = ``$v``"
    }
  }
}

$lines | Set-Content -Path $report -Encoding UTF8
Write-Host ""
Write-Host "Done. Report: $report"
Write-Host "Copied files: $(Join-Path $OutDir 'copied')"
Write-Host "No game file was changed."
