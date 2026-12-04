<#
.SYNOPSIS
  Copies the PT-BR translation files into Munchkin Digital.

.DESCRIPTION
  Needs BepInEx 6 (IL2CPP) and XUnity.AutoTranslator (BepInEx-IL2CPP build)
  already installed in the game folder; see the README. This script only adds
  files under <game>\BepInEx\. It backs up an existing AutoTranslatorConfig.ini
  first, and it never changes the game's own files.

  To remove the mod, delete <game>\BepInEx\Translation\pt. To remove every mod,
  delete BepInEx\, winhttp.dll, doorstop_config.ini and dotnet\.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File tools\install-mod.ps1 -GamePath "C:\Program Files (x86)\Steam\steamapps\common\Munchkin Digital"
#>
param([Parameter(Mandatory = $true)][string]$GamePath)

$ErrorActionPreference = "Stop"
$src = Join-Path (Split-Path $PSScriptRoot -Parent) "mod\BepInEx"
$dst = Join-Path $GamePath "BepInEx"

if (-not (Test-Path (Join-Path $GamePath "GameAssembly.dll"))) {
  throw "GameAssembly.dll not found in '$GamePath'. Pass the folder that contains the game's .exe."
}
if (-not (Test-Path (Join-Path $dst "core"))) {
  throw "BepInEx is not installed in '$GamePath'. Install BepInEx 6 IL2CPP and run the game once first (see README)."
}
if (-not (Get-ChildItem -Path (Join-Path $dst "plugins") -Recurse -Filter "XUnity.AutoTranslator*.dll" -ErrorAction SilentlyContinue)) {
  throw "XUnity.AutoTranslator is not in BepInEx\plugins. Install the BepInEx-IL2CPP build first (see README)."
}

$cfg = Join-Path $dst "config\AutoTranslatorConfig.ini"
if (Test-Path $cfg) {
  $bak = "$cfg.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
  Copy-Item $cfg $bak
  Write-Host "Backed up the existing config to $bak"
}

Copy-Item -Path (Join-Path $src "*") -Destination $dst -Recurse -Force
Write-Host "Installed PT-BR files into $dst"
Write-Host "Start the game from Steam. Press ALT+0 in game to open the AutoTranslator panel."
