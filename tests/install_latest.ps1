param(
    [string]$Adb = "$env:USERPROFILE/android-tools/sdk/platform-tools/adb.exe",
    [string]$Serial = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$apk = Get-ChildItem "$root/build/android" -Filter "skydodge*.apk" -File |
    Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
if (!$apk) { throw "Aucun APK SKY DODGE disponible" }
python "$PSScriptRoot/check_apk.py" $apk.FullName
if ($LASTEXITCODE -ne 0) { throw "APK invalide" }
$devices = @(& $Adb devices | ForEach-Object {
    if ($_ -match '^([^:\s]+)\s+device$' -and (!$Serial -or $Matches[1] -eq $Serial)) { $Matches[1] }
})
if ($devices.Count -ne 1) { throw "Connecter un appareil autorisé unique ou préciser -Serial" }
$target = $devices[0]
Write-Output "Installation de $($apk.Name) sur $target"
& $Adb -s $target install --no-streaming -r $apk.FullName
if ($LASTEXITCODE -ne 0) { throw "Échec de mise à jour. Aucune désinstallation automatique." }
$path = & $Adb -s $target shell pm path com.skydodge.game
if ($LASTEXITCODE -ne 0 -or !($path -match 'package:.*base.apk')) { throw "Package installé introuvable" }
$path
& $Adb -s $target shell dumpsys package com.skydodge.game | Select-String 'lastUpdateTime|versionName'
