# Exécuter depuis la racine après import des ressources.
param([string]$Godot="C:/Program Files/Godot/Godot.exe")
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
$dir = New-Item -ItemType Directory -Force -Path "$root/build/validation"
$previous = $env:APPDATA
try {
    $env:APPDATA = $dir.FullName
    $log = "$($dir.FullName)/scripts.log"
    $out = & $Godot --headless --path . --script res://tests/smoke/load_scripts.gd --quit-after 120 --log-file $log 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $out | Write-Output
    if ($code -ne 0 -or ($out -match 'SCRIPT ERROR|Parse Error|Compile Error') -or !($out -match '^SCRIPTS: .* 0 .*checs')) {
        throw "Échec de compilation ou test interrompu"
    }
} finally {
    $env:APPDATA = $previous
}
