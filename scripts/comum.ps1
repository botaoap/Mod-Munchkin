# Funcoes compartilhadas pelos scripts do mod.
$GameFolderName = 'Munchkin Digital'
$GameExe        = 'Munchkin.exe'

function Find-GamePath {
    $steamPaths = @()
    foreach ($key in 'HKCU:\Software\Valve\Steam', 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam', 'HKLM:\SOFTWARE\Valve\Steam') {
        try {
            $item = Get-ItemProperty -Path $key -ErrorAction Stop
            if ($item.SteamPath)   { $steamPaths += $item.SteamPath }
            if ($item.InstallPath) { $steamPaths += $item.InstallPath }
        } catch { }
    }
    $steamPaths += "${env:ProgramFiles(x86)}\Steam"

    $libraries = @()
    foreach ($sp in ($steamPaths | Select-Object -Unique)) {
        $sp = $sp -replace '/', '\'
        if (-not (Test-Path $sp)) { continue }
        $libraries += $sp
        $vdf = Join-Path $sp 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
                $libraries += ($m.Groups[1].Value -replace '\\\\', '\')
            }
        }
    }
    foreach ($lib in ($libraries | Select-Object -Unique)) {
        $candidate = Join-Path $lib "steamapps\common\$GameFolderName"
        if (Test-Path (Join-Path $candidate $GameExe)) { return $candidate }
    }
    return $null
}
