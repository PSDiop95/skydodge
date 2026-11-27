# SKY DODGE — Stratégie et résultats des tests

## Stratégie

| Niveau | Outil | Quand |
|---|---|---|
| Smoke headless | `tests/smoke/smoke_test.gd` (SceneTree, sans dépendance externe) | À chaque modification |
| Tests unitaires | À décider en Phase 2 (gdUnit4 ou lanceur maison) | Systèmes de gameplay |
| Appareil réel | APK debug sur Samsung SM-A235F | À chaque tâche touchant rendu, entrées ou export |

Godot n'est pas dans le PATH : `C:\Program Files\Godot\Godot.exe`.

### Commandes

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . --import
```

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/smoke/smoke_test.gd
```

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . --export-debug "Android" build/android/skydodge_debug.apk
```

Le smoke test renvoie le code de sortie `0` si tout passe, `1` sinon.

### Couverture du smoke test

- Renderer Mobile, orientation paysage, scène principale, version Godot 4.7.
- Chargement et instanciation de `boot.tscn`, affichage de l'état.
- `GameManager` : état initial, transition refusée, transitions valides, pause sur interruption mobile, reprise, émission du signal.

## Résultats

### 2026-11-27 — Tâche 1.1 (fondations)

| Vérification | Résultat |
|---|---|
| `--import` headless | Exit 0, aucune erreur |
| Smoke test | **14/14 OK**, exit 0 |
| Le smoke test détecte une régression | Vérifié : renderer attendu modifié → 1 FAIL, exit 1 |
| Lancement de la scène principale headless (120 frames) | Exit 0, aucune erreur |
| Export APK debug arm64 | Exit 0, APK signé (≈ 27 Mo) |
| Installation `adb install` sur SM-A235F (Android 14) | Success |
| Lancement sur l'appareil | Vulkan + renderer mobile, rotation `ROTATION_90`, `requestedOrientation=LANDSCAPE` |
| Affichage | Paysage 2408×1080, voir [preuve](evidence/2026-11-27_boot_sm-a235f.png) |

Remarque : le premier lancement après installation a montré un écran noir pendant plusieurs secondes avant l'affichage (premier démarrage, non mesuré précisément). À mesurer en Phase 8.
