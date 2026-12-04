<#
  Munchkin Digital - Mod de traducao PT-BR
  Instala BepInEx 6 (IL2CPP) + XUnity.AutoTranslator e copia a traducao PT-BR.

  Uso:
    .\instalar.ps1                     # encontra o jogo pelo Steam
    .\instalar.ps1 -GamePath "D:\SteamLibrary\steamapps\common\Munchkin Digital"
    .\instalar.ps1 -SemTraducaoAutomatica  # so usa os textos revisados do repositorio
    .\instalar.ps1 -SoAtualizarTraducao    # so copia os arquivos de traducao de novo
#>
[CmdletBinding()]
param(
    [string]$GamePath,
    [switch]$SemTraducaoAutomatica,
    [switch]$SoAtualizarTraducao
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$BepInExUrl     = 'https://builds.bepinex.dev/projects/bepinex_be/793/BepInEx-Unity.IL2CPP-win-x64-6.0.0-be.793%2Bdbc82f0.zip'
$AutoTransUrl   = 'https://github.com/bbepis/XUnity.AutoTranslator/releases/download/v5.6.3.1/XUnity.AutoTranslator-BepInEx-IL2CPP-5.6.3.1.zip'
$RepoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'comum.ps1')

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }

function Install-Zip($url, $dest) {
    $tmp = Join-Path $env:TEMP ([IO.Path]::GetRandomFileName() + '.zip')
    Write-Host "    baixando $url"
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
    Expand-Archive -Path $tmp -DestinationPath $dest -Force
    Remove-Item $tmp -Force
}

# 1. Encontrar o jogo
if (-not $GamePath) {
    Write-Step 'Procurando o Munchkin Digital no Steam...'
    $GamePath = Find-GamePath
}
if (-not $GamePath -or -not (Test-Path (Join-Path $GamePath $GameExe))) {
    Write-Host 'Nao encontrei o jogo. Rode de novo informando a pasta, por exemplo:' -ForegroundColor Yellow
    Write-Host '  .\instalar.ps1 -GamePath "C:\Program Files (x86)\Steam\steamapps\common\Munchkin Digital"'
    Write-Host '(No Steam: clique com o botao direito no jogo > Gerenciar > Ver arquivos locais)'
    exit 1
}
Write-Step "Jogo encontrado em: $GamePath"

if (Get-Process -Name 'Munchkin' -ErrorAction SilentlyContinue) {
    Write-Host 'Feche o Munchkin Digital antes de instalar.' -ForegroundColor Yellow
    exit 1
}

$BepInExDir = Join-Path $GamePath 'BepInEx'

if (-not $SoAtualizarTraducao) {
    # 2. BepInEx 6 IL2CPP
    if (Test-Path (Join-Path $BepInExDir 'core\BepInEx.Unity.IL2CPP.dll')) {
        Write-Step 'BepInEx ja instalado, mantendo.'
    } else {
        Write-Step 'Instalando BepInEx 6 (IL2CPP)...'
        Install-Zip $BepInExUrl $GamePath
    }

    # 3. XUnity.AutoTranslator
    Write-Step 'Instalando XUnity.AutoTranslator...'
    Install-Zip $AutoTransUrl $GamePath

    # 4. Configuracao
    Write-Step 'Copiando configuracao...'
    $configDir = Join-Path $BepInExDir 'config'
    New-Item -ItemType Directory -Force -Path $configDir | Out-Null
    $cfg = Get-Content (Join-Path $RepoRoot 'config\AutoTranslatorConfig.ini') -Raw
    if ($SemTraducaoAutomatica) { $cfg = $cfg -replace '(?m)^Endpoint=.*$', 'Endpoint=' }
    $cfgPath = Join-Path $configDir 'AutoTranslatorConfig.ini'
    if (Test-Path $cfgPath) { Copy-Item $cfgPath "$cfgPath.bak" -Force }
    [IO.File]::WriteAllText($cfgPath, $cfg, (New-Object Text.UTF8Encoding($false)))
}

# 5. Arquivos de traducao
Write-Step 'Copiando arquivos de traducao PT-BR...'
$textDir = Join-Path $BepInExDir 'Translation\pt\Text'
New-Item -ItemType Directory -Force -Path $textDir | Out-Null
Get-ChildItem (Join-Path $RepoRoot 'traducao\pt\Text') -Filter *.txt | ForEach-Object {
    Copy-Item $_.FullName (Join-Path $textDir $_.Name) -Force
}

Write-Host ''
Write-Host 'Pronto! Abra o Munchkin Digital pelo Steam.' -ForegroundColor Green
Write-Host 'A primeira abertura com o BepInEx demora alguns minutos (ele prepara os arquivos). Isso so acontece uma vez.'
Write-Host 'No jogo: ALT+T liga/desliga a traducao, ALT+R recarrega os arquivos de traducao.'
