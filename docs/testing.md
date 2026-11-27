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

### 2026-11-27 — Phase 3, corrections A (lisibilité) et B (lanceur sol-air)

| Vérification | Résultat |
|---|---|
| Smoke | **14/14 OK** |
| `flight_tests.gd` (pilotage, caméra) | **56/56 OK** — pilotage non modifié |
| `threat_tests.gd` | **90/90 OK** (+27) |
| Les nouveaux tests échouent sur l'ancien code | Vérifié : lanceur masqué brutalement → 3 FAIL ; anciennes distances → 2 FAIL (temps de réaction 2,6 s et 2,9 s) ; lanceur construit dans `_ready` → FAIL + `SCRIPT ERROR` null |
| SM-A235F, captures fixes **sans enregistrement** | Marqueurs repérables dès l'apparition — [preuve](evidence/2026-11-27_phase3_lisibilite_sm-a235f.jpg) |
| FPS SM-A235F (t=30–70 s) | moy. 49,5–50,8, min 31–33, un pic à 23,6 (42 ms) |
| Erreurs logcat | Aucune |

Nouveaux tests : temps de réaction ≥ 3 s par type (calculé depuis planning + profils + vitesse de l'avion), portée ≥ distance d'apparition, marqueur (taille écran fixe, billboard, hors brouillard, masqué < 45 m, hors du modèle, une couleur par type), lanceur (reste visible à la destruction du missile, voyant éteint, retrait sur 1,2 s sans saut > 0,2 m/frame, masqué en fin, redéploiement annule le retrait, activation dans la frame d'instanciation, libération avant ajout différé).

Bug trouvé par la revue (agent `godot-gdscript-specialist`) puis reproduit par test : activation d'un missile sol-air avant l'entrée de son lanceur dans l'arbre → accès null, puis lanceur caché par son `_ready`. Corrigé (construction dans `_init`).

Non vérifié automatiquement : l'animation d'enfoncement à l'écran de l'appareil (vérifiée par les tests seulement).

### 2026-11-27 — Phase 4 (systèmes de survie)

Commande : `& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/gameplay/survival_tests.gd`

| Vérification | Résultat |
|---|---|
| Smoke (non-régression Phase 1) | **14/14 OK** |
| `flight_tests.gd` (pilotage, caméra) | **56/56 OK** |
| `threat_tests.gd` (menaces, dégâts) | **90/90 OK** |
| `survival_tests.gd` | **125/125 OK**, exit 0, aucune erreur de script |
| `flight_test.tscn` headless (1500 frames) | Exit 0, aucune erreur |
| Les tests détectent une régression (code volontairement cassé) | historique de leurre ignoré → 3 FAIL ; poussée d'esquive × boost → FAIL ; protection ignorée → FAIL ; détournement désactivé → 11 FAIL ; ancienne gestion du boost tenu à la réapparition → FAIL |
| Bugs trouvés, test vu échouer AVANT correctif | menace restée dans la hurtbox après la fenêtre de protection (jamais de dégâts) ; boost relancé seul à la réapparition ; leurre invisible (0,48 s à l'écran) |
| SM-A235F : boost, leurres, esquive (adb) | OK — [boost](evidence/2026-11-27_phase4_boost_sm-a235f.jpg), [leurre](evidence/2026-11-27_phase4_leurre_sm-a235f.jpg), [esquive](evidence/2026-11-27_phase4_esquive_sm-a235f.jpg) |
| FPS SM-A235F (75 s, mécaniques sollicitées en boucle, sans capture) | moy. 46,1–49,3 ; min ≥ 30 hors 3 pics (84,6 / 43,2 / 42,0 ms) — voir performance.md |
| Erreurs logcat | Aucune |

Couverture `survival_tests.gd` : profils = valeurs validées ; boost (activation, consommation 35/s, délai puis régénération 20/s, plafond, arrêt automatique à 0 en 100/35 s, pas de redémarrage sans nouvel appui, seuil 15 inclus, refus, multiplicateurs ×1,6 / ×1,25, **dégâts pendant le boost via la physique**) ; leurres (stock, refus à vide, identifiants distincts, chute, recharge 6 s, plafond, grand pas de temps, progression conservée, détournement air-air et sol-air, drone insensible, sans verrouillage ou inactif refusé, **un seul détournement par largage**, nouveau largage autorisé, portée et cône du profil, reprise de poursuite, perte de verrouillage si joueur hors cône, leurre recyclé, détonation à 3 m, **scénario physique complet : impact sans leurre, aucun dégât avec leurre**) ; esquive (durée 0,45 s, cooldown 3 s, refus pendant manœuvre et cooldown, directions joystick / roulis / défaut, déplacement net, joystick actif pendant la manœuvre, tonneau, limites hautes et basses avec boost, **fenêtre de protection 0,125 → 0,325 s**, protection 0 et protection bornée, **collisions physiques pendant et hors fenêtre, menace superposée à la fermeture**) ; interactions (poussée non multipliée par le boost, boost + esquive simultanés, leurres indépendants) ; scène (actions InputMap → mécaniques, FOV caméra, HUD jauge / stock / cooldown, leurre au moins 1 s à l'écran, pause, relâchement pendant la pause, réapparition, bouton tenu pendant la destruction).

Test instable corrigé avant le commit de référence (1 échec sur 5 à 8 exécutions) : le helper `_new_aircraft()` désactivait `_process` avant `add_child`, ce que `_ready` annule ; l'avion avançait un nombre variable de frames. Corrigé dans `survival_tests.gd` (15/15 exécutions vertes). La fin de la fenêtre de protection vérifie désormais le chevauchement géométriquement (boîte de la hurtbox contre rayon d'impact), indépendamment de `area_exited`. Le même défaut de helper existe dans `threat_tests.gd` (sans effet constaté) : à corriger avec l'adaptation des menaces.

Revue de code : agent `godot-gdscript-specialist`. Corrigé : protection prolongée au-delà de la fenêtre (gravité moyenne), relance du boost à la réapparition, redessins et allocation de String par frame du HUD. Accepté : un missile détourné qui perd le leurre de son cône perd son verrouillage (règle Phase 3) ; ordre de mise à jour menace/leurre non garanti (écart ≤ 0,75 m, sans effet).

Limites :
- **`adb input` n'envoie qu'un seul doigt** : l'usage simultané joystick + bouton n'a pas été vérifié sur l'appareil → protocole manuel ci-dessous.
- Sons générés (provisoires) : déclenchement vérifié par code, **audibilité non vérifiée** sur l'appareil.

## Protocole de test manuel — systèmes de survie (SM-A235F)

APK : `build/android/skydodge_debug.apk` (installé). Accueil → TEST DE VOL.

| # | Geste | Attendu |
|---|---|---|
| 1 | Joystick tenu + BOOST tenu (2 doigts) | Avion accéléré, virage possible, anneau du bouton qui baisse, champ de vision élargi, flamme allongée |
| 2 | BOOST tenu jusqu'à la jauge vide | Arrêt seul vers 2,9 s ; bouton grisé tant que la jauge < 15 ; nouvel appui nécessaire |
| 3 | Losange rouge en approche, FLARES tôt (plus de 2 s avant) | Leurre lumineux sous l'avion ; le missile part vers le leurre ; compteur 3 → 2, anneau de recharge |
| 4 | FLARES face à un drone (magenta) | Aucun effet sur le drone |
| 5 | 4 appuis FLARES rapides | 3 leurres, le 4e refusé (flash rouge + bip) |
| 6 | Joystick tenu + ESQUIVE | Tonneau rapide dans la direction du joystick, bouton grisé 3 s, anneau de cooldown |
| 7 | ESQUIVE au dernier moment face à un missile | Évitement ; traversée pendant la fenêtre sans dégâts |
| 8 | Sons | Souffle au boost et à l'esquive, « pop » au leurre, bip grave au refus |

## Protocole de test manuel — esquive (SM-A235F)

APK : `build/android/skydodge_debug.apk` (installé). Accueil → TEST DE VOL. Les menaces arrivent après 3 s : air-air toutes les 6 s, sol-air 9 s, drone 5 s. Repères : losange **rouge** = air-air, **orange** = sol-air (après le clignotement du lanceur), **magenta** = drone.

| # | Situation | Geste | Attendu |
|---|---|---|---|
| 1 | Losange rouge sur un flanc | Joystick vers le côté **opposé**, puis vers le missile au dernier moment | Le missile passe à côté (perte de verrouillage), jauge inchangée |
| 2 | Lanceur clignotant au loin | Rester en place jusqu'au décollage, puis grand déplacement latéral ou vertical | Le missile corrige sans pouvoir suivre ; le lanceur s'enfonce dans l'eau après coup |
| 3 | Losange magenta en face | Déplacement latéral franc ~1 s avant l'arrivée | Le drone passe derrière l'avion |
| 4 | Aucun geste pendant 30 s | — | Impacts, jauge orange + fumée, destruction, réapparition 3 s |
| 5 | Joystick tenu en continu pendant les attaques | — | Pilotage fluide, pas de saccade visible |

À noter pour chaque cas : réussi / raté, et si raté, pourquoi (menace vue trop tard, joystick trop lent, collision injuste).

**Résultat 2026-11-27 : essai manuel validé par l'utilisateur sur SM-A235F. Phase 3 validée.**
