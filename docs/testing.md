# SKY DODGE — Stratégie et résultats des tests

## Stratégie

| Niveau | Outil | Quand |
|---|---|---|
| Smoke headless | `tests/smoke/smoke_test.gd` (SceneTree, sans dépendance externe) | À chaque modification |
| Tests gameplay headless | `tests/gameplay/flight_tests.gd` (lanceur maison SceneTree, même format que le smoke) | À chaque modification du pilotage, de la caméra ou des commandes |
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
& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/gameplay/flight_tests.gd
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

### 2026-11-27 — Phase 2 (avion et pilotage)

| Vérification | Résultat |
|---|---|
| Smoke test (non-régression Phase 1) | **14/14 OK**, exit 0 |
| `flight_tests.gd` | **56/56 OK**, exit 0 |
| Les tests détectent une régression | Vérifié : clamp des limites désactivé → 7 FAIL, exit 1 |
| Lancement `flight_test.tscn` headless (300 frames) | Exit 0, aucune erreur |
| Export APK debug arm64 + `adb install` sur SM-A235F | Success |
| Boot → bouton TEST DE VOL → scène de vol | OK |
| Joystick (glisser `adb input swipe`) | Avion déplacé à droite / gauche / haut, butée sur les limites — [neutre](evidence/2026-11-27_phase2_vol_neutre.png), [virage](evidence/2026-11-27_phase2_virage_droite.png) |
| Inclinaison | Roulis à droite en virage à droite, caméra reprend 25 % du roulis |
| Bouton Pause (tap) | Pause puis reprise |
| Retour à l'accueil puis relance | Partie en PAUSE, joystick relâché — [preuve](evidence/2026-11-27_phase2_pause_interruption.png) |
| Erreurs logcat | Aucune |

Couverture `flight_tests.gd` : InputMap, ressource de limites, avancement constant (avec et sans manœuvre), 4 directions, limites jamais dépassées sous entrée saturée 5 s, plafonnement de vitesse, signe du roulis/tangage, retour à plat, caméra (distance constante, sans dépassement, sans à-coup, avion dans l'axe), joystick (zone morte, borne, multitouch par index, perte de focus), bouton d'action ↔ InputMap, scène complète (PLAYING, avancement, pause figée, reprise).

Limites : les événements tactiles sont livrés directement aux nœuds (en headless, `push_input` fausse les positions). Le tactile réel n'a été testé qu'à un doigt (`adb input`) : **le multitouch réel (joystick + bouton simultanés) reste à vérifier à la main.**

### 2026-11-27 — Phase 3 (menaces et dégâts)

Commande : `& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/enemies/threat_tests.gd`

| Vérification | Résultat |
|---|---|
| Smoke test | **14/14 OK**, exit 0 |
| `flight_tests.gd` (non-régression pilotage/caméra) | **56/56 OK**, exit 0 |
| `threat_tests.gd` | **63/63 OK**, exit 0 |
| Les tests détectent une régression | Vérifié : dégâts acceptés après destruction → FAIL ; `consume_impact` sans désarmement → FAIL |
| `flight_test.tscn` headless (1500 frames) | Exit 0, aucune erreur |
| Export APK + `adb install` SM-A235F | Success |
| Impacts, jauge, état DAMAGED (fumée, jauge orange) | OK — [preuve](evidence/2026-11-27_phase3_degats_sm-a235f.jpg) |
| Destruction (explosion, avion masqué) puis réapparition de test | OK — [preuve](evidence/2026-11-27_phase3_destruction_sm-a235f.jpg) |
| FPS | moy. 45–52, min ≈ 30 (voir performance.md) |
| Erreurs logcat | Aucune |

Couverture `threat_tests.gd` : résistance (états, seuil, dégât nul/négatif, borne, aucun dégât après destruction, signal unique, reset) ; pools (pré-instanciation, couches, plafond, expiration, réutilisation sans instanciation, apparition planifiée) ; poursuite des 3 menaces (cap corrigé, virage borné, accélération bornée, perte de verrouillage, phases sol-air, alerte clignotante, lanceur fixe) ; **collisions via le vrai moteur physique** (missile et drone touchent, menace à 6 m ne touche pas, un seul impact pour une menace immobile dans la hurtbox, aucun dégât après destruction) ; retour visuel ; intégration scène (jauge, destruction, réapparition, pilotage actif).

Bug trouvé par les tests : l'oscillation du drone modifiait son cap et lui faisait perdre le verrouillage. Corrigé (`heading` séparé de `velocity`) ; le test échouait avant la correction.

Limites :
- **Lisibilité** : sur l'appareil, les menaces restent petites au loin et ne sont nettement lisibles que dans les ~2 dernières secondes, malgré l'agrandissement ×2 et les traînées. À valider en jeu.
- **Esquive manuelle sous attaque non testée** : les essais sur appareil ont été faits sans toucher le joystick.
- Pas d'alerte missile au HUD ni de secousse caméra (HUD et caméra hors périmètre de cette phase).
