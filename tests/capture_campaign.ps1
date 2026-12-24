param([string]$Godot="C:/Program Files/Godot/Godot.exe")
$ErrorActionPreference = "Stop"
$dir = New-Item -ItemType Directory -Force -Path "./build/visual"
$previous = $env:APPDATA
try {
    $env:APPDATA = $dir.FullName
    $out = & $Godot --path . --resolution 960x540 --fixed-fps 60 --quit-after 720 --script res://tests/visual/campaign.gd --log-file "$($dir.FullName)/capture.log" 2>&1 | ForEach-Object { "$_" }
    $code = $LASTEXITCODE
    $out | Write-Output
    if ($code -ne 0 -or ($out -match 'SCRIPT ERROR|Parse Error|Compile Error') -or !($out -match '^VISUAL_OK')) {
        throw "Capture interrompue ou incorrecte"
    }
} finally {
    $env:APPDATA = $previous
}
