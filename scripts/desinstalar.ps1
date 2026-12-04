<#
  Remove o BepInEx e o mod de traducao da pasta do Munchkin Digital.
  Uso: .\desinstalar.ps1 [-GamePath "...\Munchkin Digital"]
#>
[CmdletBinding()]
param([string]$GamePath)
$ErrorActionPreference = 'Stop'

if (-not $GamePath) {
    . (Join-Path $PSScriptRoot 'comum.ps1')
    $GamePath = Find-GamePath
}
if (-not $GamePath -or -not (Test-Path (Join-Path $GamePath 'Munchkin.exe'))) {
    Write-Host 'Nao encontrei o jogo. Use -GamePath "<pasta do jogo>".' -ForegroundColor Yellow
    exit 1
}

$itens = 'BepInEx', 'dotnet', 'winhttp.dll', 'doorstop_config.ini', '.doorstop_version', 'changelog.txt'
Write-Host "Vou remover da pasta $GamePath :" -ForegroundColor Cyan
$itens | Where-Object { Test-Path (Join-Path $GamePath $_) } | ForEach-Object { Write-Host "  $_" }
$resp = Read-Host 'Confirmar? (s/n)'
if ($resp -notmatch '^[sS]') { Write-Host 'Cancelado.'; exit 0 }

foreach ($i in $itens) {
    $p = Join-Path $GamePath $i
    if (Test-Path $p) { Remove-Item $p -Recurse -Force }
}
Write-Host 'Mod removido. O jogo volta ao original.' -ForegroundColor Green
