# SKY DODGE — Stratégie et résultats des tests

## Stratégie

| Niveau | Outil | Quand |
|---|---|---|
| Smoke headless | `tests/smoke/smoke_test.gd` (SceneTree, sans dépendance externe) | À chaque modification |
| Tests gameplay headless | `tests/gameplay/flight_tests.gd` (lanceur maison SceneTree, même format que le smoke) | À chaque modification du pilotage, de la caméra ou des commandes |
| Boucle Survie headless | `tests/gameplay/survival_loop_tests.gd` (score, difficulté, directeur, fin de partie, rejouer) | À chaque modification du mode Survie, du `ThreatManager` ou des états |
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

### 2026-11-27 — Refonte vol libre 3D à 360°

Point de retour : commit `7446fcd` (« Phase 4 - Survival Systems - World Axes Baseline »). Nouvelle suite : `tests/ui/indicator_tests.gd`.

| Suite | Avant (7446fcd) | Après | Exit |
|---|---|---|---|
| Smoke | 14/14 | **14/14** | 0 |
| `flight_tests.gd` (pilotage, caméra, zone, scène) | 56/56 | **77/77** | 0 |
| `threat_tests.gd` (menaces, dégâts) | 90/90 | **122/122** | 0 |
| `survival_tests.gd` (boost, leurres, esquive) | 125/125 | **135/135** | 0 |
| `indicator_tests.gd` (indicateurs hors écran) | — | **23/23** | 0 |
| `flight_test.tscn` headless (1800 frames) | exit 0 | exit 0, aucune erreur | 0 |

Sur SM-A235F (APK debug) :

| Vérification | Résultat |
|---|---|
| Virages, demi-tours, montées/descentes, boost, leurres, esquive avec menaces actives (`adb input`, 4 cycles) | Exécuté sans erreur logcat |
| Indicateurs hors écran (catégories, bord d'écran, hors commandes) | Vu sur captures — [demi-tour](evidence/2026-11-27_volLibre_03_demi_tour_indicateurs_sm-a235f.jpg), [montée](evidence/2026-11-27_volLibre_04_montee_sm-a235f.jpg), [suite](evidence/2026-11-27_volLibre_06_suite_sm-a235f.jpg) |
| FPS (80 s, sans enregistrement) | moy. 44,4–51,0 ; min ≥ 30 hors pics de compilation de shaders et frames isolées ~42 ms — voir performance.md |
| Joystick + bouton simultanés | **Non vérifiable par adb (un seul doigt)** : protocole manuel ci-dessous |
| Sons audibles | **Non vérifiable automatiquement** : protocole manuel ci-dessous |

Aucun test supprimé sans équivalent : les tests en axes monde (limites X/Y `FlightBounds`, vitesse `velocity.z`, déplacement `position.x`) ont été réécrits dans le repère de l'avion, avec un cap ≠ 0 (`TEST_HEADING` = 2 rad) pour prouver l'indépendance aux axes monde ; les limites d'esquive portent désormais sur plafond, eau et rayon.

Couverture ajoutée :
- **Pilotage** : vitesse toujours selon l'axe avant local et constante en manœuvre ; virages gauche/droite, 360° en < 6 s, demi-tour réel ; montée/descente, assiette bornée ; roulis réel ; retour à l'horizontale au relâchement mais jamais pendant une commande (même 12 %) ; commandes inversées ; entrée saturée bornée.
- **Zone** : rayon 1 500 m jamais dépassé, au neutre comme en luttant contre le retour, sans à-coup ; plafond infranchissable ; eau jamais traversée, dégâts au contact puis chaque seconde ; aucune remontée assistée ; remontée au joystick.
- **Caméra** : distance constante, avion visé, rotation ≤ 4°/frame, vue vers le haut en montée, derrière l'avion après un demi-tour, roulis partiel dans le même sens.
- **Repères** : MultiMesh, recentrage dans toutes les directions, posés sur l'eau, océan sans retard.
- **Menaces** : apparitions dans le repère du cap à 0°, 90°, 180°, -135° (assiette et roulis de la cible ignorés) ; missile qui garde le verrouillage pendant un demi-tour complet du joueur puis le rattrape ; nettoyage par distance réelle (menace en approche à z monde > cible conservée, sans verrouillage qui s'éloigne retirée, au-delà de 700 m retirée) ; temps d'interception (exact, nul sans solution, borné) ; sol-air anticipé qui intercepte un avion qui le croise depuis 3 positions (0,6–0,7 m contre 3,9–24,9 m en poursuite pure).
- **Survie** : boost ×1,6 selon l'axe avant en virage et en montée, maniabilité ×1,25 bornée ; esquive le long de l'axe gauche local et de l'axe haut incliné en montée ; largage du leurre dans le repère de trajectoire ; esquive + boost sous le plafond et au ras de l'eau ; dépassement du rayon par esquives répétées borné à une course puis retour ; visibilité du leurre selon le virage.
- **Indicateurs** : masqué si visible ; bon côté (droite, gauche, dessus, dessous, derrière) et sur le contour ; une forme et une couleur par catégorie ; 6 menaces dans la même direction sans chevauchement ; priorité à la plus proche ; balayage 3D (252 directions) sans chevauchement d'obstacle ni sortie d'écran ; 6 menaces vers les commandes ; scène réelle : branchement, menace derrière l'avion signalée, aucun chevauchement avec le HUD réel ni le joystick (240 directions).

Tests vus échouer sur du code volontairement cassé (mutants) :

| Mutant | Détecté par |
|---|---|
| Retour à plat forcé pendant la commande | `flight_tests` |
| Pas de virage de retour au rayon | `flight_tests` |
| Remontée assistée à l'eau | `flight_tests` |
| Vitesse en axe monde | `flight_tests` |
| Caméra bloquée à l'horizontale | `flight_tests` |
| Apparitions en axes monde | `threat_tests` : 9 FAIL |
| Ancien nettoyage « z > cible + 40 » | `threat_tests` : 3 FAIL |
| Leurre largué en axes monde | `survival_tests` |
| Poussée d'esquive en axes monde | `survival_tests` : 2 FAIL |
| Boost sans gain de maniabilité | `survival_tests` |
| Indicateurs : obstacles ignorés / emplacements réutilisés / jamais masqués / catégorie sol-air perdue | `indicator_tests` : 3 / 2 / 2 / 2 FAIL |

Défauts de test trouvés en vérifiant les mutants, corrigés : hors manager, l'expiration d'une menace n'émet que `expired` (elle reste `active`) — deux tests lisaient `active` et ne voyaient pas le mutant « nettoyage Z » ; le test d'esquive vers le haut en montée projetait le déplacement hors de l'axe avant, ce qui rend le haut monde indiscernable du haut de trajectoire (remplacé par la mesure directe de la poussée) ; une direction de test erronée (`BACK` au lieu de `FORWARD`). Le helper `_new_aircraft()` de `threat_tests.gd` désactive désormais `_process` après `add_child`.

Revue de code (agent `godot-gdscript-specialist`, lecture seule) — aucun bug bloquant. Corrigé :
- **Dégâts d'eau sur rebonds** : sortir de l'eau une frame relançait les dégâts sans attendre l'intervalle (30 dégâts en 2 s de rebonds). Test de régression vu échouer avant correctif (30 contacts), vert après (≤ 3). La première version du test ne touchait jamais l'eau (fixture non discriminante) : corrigée avant de lui faire confiance.
- Indicateurs : emplacements recalculés seulement s'il y a une menace hors écran et si la taille ou un obstacle a changé.
- Explosion d'expiration limitée aux menaces à moins de 250 m (plus d'effet lointain lors d'un retrait à 700 m).
- Tests renforcés : fixture de nettoyage sans verrouillage (discrimine l'ancien critère Z), contrôle des apparitions par un cap explicite indépendant de la formule de production, leurre comparé à la position de l'avion, HUD de la scène recensé indépendamment de `bind_threats`.

Non corrigé (signalé) : assiette ramenée à 0 en une frame au contact de l'eau ou du plafond (à-coup possible) ; saut de roulis du modèle de missile quand sa direction passe à 8° de la verticale (préexistant, Phase 3) ; missile sol-air sans guidage si le joueur vole au-dessus d'environ 265 m (distance 3D > portée de 400 m) — décision de design.

Point ouvert mesuré : le leurre reste dans le champ 1,37 s en vol rectiligne, 1,27 s en virage léger, 0,50 s en montée, ~0,43–0,50 s en virage serré (il garde la trajectoire tangente pendant que la caméra suit l'avion). Les réglages de largage validés en Phase 4 n'ont pas été modifiés : décision à prendre.

Fuite `ObjectDB` à la fin de `survival_tests` (7 instances `AudioStreamWAV`/`AudioStreamPlaybackWAV` : sons encore en lecture à la fermeture) : préexistante, 6 instances au commit `7446fcd`, vérifié dans un worktree temporaire.

### 2026-11-27 — Correctif missile air-air (guidage anticipé)

Anomalie : le missile air-air ne touchait jamais un avion en ligne droite (poursuite pure, perte de verrouillage par le cône à ~3 m, raté à 2,6 m). Correctif : `lead_factor = 1.0` dans `air_to_air_missile.tres` (mécanisme d'interception du sol-air réutilisé), aucun autre paramètre modifié.

Nouvelle suite : `tests/enemies/pursuit_scenarios.gd` — profils, planning, `PlayerAircraft`, esquive et leurres RÉELS ; impact = recouvrement rayon d'impact / boîte de la hurtbox, ignoré pendant la protection de l'esquive. Trace détaillée (distance, vitesses, angle de poursuite, verrouillage, raison de fin, toutes les 0,25 s) : `build/diagnostics/pursuit_trace.txt`. Option `-- --probe` : balayage des distances de déclenchement.

Commande : `& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/enemies/pursuit_scenarios.gd`

| Scénario (air-air, approche droite / gauche) | Résultat mesuré |
|---|---|
| A ligne droite | impact 3,37 s / 3,37 s, sans perte de verrouillage, angle de poursuite max 5,6° |
| B montée 20° | impact 3,53 s / 3,53 s (angle d'anticipation 18,5°) |
| C descente 20° | impact 3,57 s / 3,57 s (20,0°) |
| D virage 90° dès 1,5 s | impact / évité (durée de vie, passage à 13,8 m) — dépend du côté |
| E demi-tour dès 1,5 s | évité / évité (passage à 25,7 m / 37,0 m) |
| F esquive tardive à 30 m (≈ 0,35 s) | évité / évité (verrouillage perdu par le cône, passage à 4,9 m) |
| G leurre à 120 m | missile détourné, explose sur le leurre / idem |
| H virage serré à 60 m | trop tard : impact / impact |
| H virage serré à 100 m | évité / évité (cône dépassé, passage à 5,7 m / 9,7 m) |
| Rotation | jamais plus de 40 °/s (max mesuré 40,0) sur toutes les trajectoires |
| Nettoyage après raté | menace conservée jusqu'à 40 m réels puis retirée (4 ratés) ; durée de vie respectée |
| Accumulation | 90 s d'apparitions en virage continu : max 6 actives (= `max_active`), 16 nœuds constants (pool) |

Balayage (`--probe`) : esquive efficace de 15 à 50 m ; virage serré efficace à partir de ~80 m ; leurre efficace à 80, 120 et 160 m.

Le critère « poursuite stable » tolère 30° (moitié du cône) : avec l'anticipation, le cap vise le point d'interception et non l'avion ; l'angle mesuré vaut l'angle d'anticipation (≈ 20° en montée/descente). Un premier seuil de 10° (non justifié) a échoué sur B et C et a été remplacé.

Mutants (code volontairement cassé, suite relancée, code restauré) : 5/5 détectés.

| Mutant | Échecs |
|---|---|
| air-air en poursuite pure (`lead_factor` 0) | 9 (A, B, C) |
| nettoyage à 10 m au lieu de 40 m | 1 (nettoyage) |
| virage non borné | 5 (rotation 883 °/s, esquive, virage 100 m, nettoyage) |
| leurre sans effet | 2 (G) |
| cône supprimé | 3 (virage 100 m, nettoyage) |

Non-régression : smoke 14/14, vol 77/77, survie 135/135, menaces 122/122 (attente `lead_factor` air-air 1,0), indicateurs 23/23, poursuite 30/30 ; scène `flight_test.tscn` headless sans erreur.

Appareil SM-A235F (APK debug) : sans aucune entrée, le premier air-air apparaît (marqueur rouge), converge et touche l'avion en ligne droite (barre de vie −35 % = dégâts air-air) entre 8,3 et 10 s après le lancement. Leurre tapé à ~7,1 s : aucun dégât ; à ~7,6 s : trop tard. Esquive tapée à ~7,0 s : le missile passe à côté, aucun dégât ; à 7,2-8,6 s (6 essais) : trop tard. Latence de `adb input` non mesurée (~0,2-0,4 s), donc les instants exacts sont approximatifs.

### 2026-11-28 — Phase 5 (boucle de jeu, mode Survie)

Commande : `& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/gameplay/survival_loop_tests.gd`

| Suite | Résultat |
|---|---|
| `smoke_test.gd` | **14/14 OK**, exit 0 |
| `flight_tests.gd` | **77/77 OK**, exit 0 |
| `threat_tests.gd` | **122/122 OK**, exit 0 |
| `survival_tests.gd` | **135/135 OK**, exit 0 |
| `pursuit_scenarios.gd` | **30/30 OK**, exit 0 |
| `indicator_tests.gd` | **23/23 OK**, exit 0 |
| `survival_loop_tests.gd` (nouveau) | **94/94 OK**, exit 0 |
| Lancement headless de `survival_level.tscn`, `flight_test.tscn`, `boot.tscn` (600 frames) | Aucune erreur |

Total : **495 vérifications, 0 échec**. Référence avant Phase 5 : 401/401 (mêmes 6 suites).

Couverture `survival_loop_tests.gd` :
- **Score** : formule (10 pts/s, +25, +15), distance sans effet sur le score, attribution unique (double expiration, esquive puis expiration = +15 seulement, impact puis expiration = 0, menace inconnue = 0, réactivation de pool = nouvelle attribution), gel (ni temps, ni distance, ni bonus), valeurs limites (temps nul/négatif, distance négative, 10 × 0,1 s, 3 600 frames, 1 h d'un coup), remise à zéro, formats d'affichage.
- **Difficulté** : valeurs validées aux 5 débuts de palier, changement de niveau exact, sol-air absent avant 30 s, plafond constant au-delà de 150 s (testé à 10 000 s), interpolation, intervalles jamais rallongés et sans saut (< 0,01 s entre deux frames sur 400 s), plafond ≤ 6 croissant par pas de 1, courbe construite en code, courbe invalide détectée.
- **Directeur** (vrai `ThreatManager`, graine fixe) : rien à l'arrêt, première apparition à 3 s, plafond respecté à chaque frame, ≥ 1,5 s entre apparitions, premier sol-air à mi-intervalle après 30 s, les 3 types présents, distances ≥ 255 m, séparation ≥ 40 m, aucune instanciation, intervalle exact (4 s), report non perdu quand le plafond se libère, pool air-air plein sans famine des drones, aucun sol-air à 300 m puis reprise à 100 m, flanc libre choisi par l'air-air, rien après `stop()`, `reset()`, séquence identique à graine égale.
- **Scène Survie** : état initial, câblage réel des signaux (expiration +25, esquive +15 sans +25, impact 0), HUD = score de la session, destruction → ENDING (directeur arrêté, score figé, résultat en lecture seule), aucun bonus/temps/dégât après, second `destroyed` sans effet, commandes neutralisées, aucune apparition après destruction, **interruption mobile pendant ENDING** (compte à rebours suspendu puis reprise → RESULTS), `run_ended` unique, menaces restantes nettoyées, résultats affichés (commandes et HUD masqués), résultat stable, pause sans effet sur les résultats, **rejouer** (même scène, PLAYING, score/temps/difficulté/plafond à zéro, aucune menace, résistance, leurres, boost, esquive, aucune menace protégée résiduelle), double appui sur REJOUER, 3 parties d'affilée, pools inchangés.

**Les tests détectent les régressions** (mutants, tous tués sauf un équivalent) : esquive non close → 4 FAIL ; difficulté non remise à zéro → 1 FAIL ; menaces non nettoyées → 1 FAIL ; rejouer sans relancer la session → 7 FAIL ; séparation ignorée → 2 FAIL ; transition multiple → 1 FAIL ; introduction brutale du sol-air → 1 FAIL ; intervalle divisé par 2 → 1 FAIL ; écart minimal supprimé → 1 FAIL ; altitude sol-air ignorée → 1 FAIL ; score non figé → 2 FAIL ; paliers en marches → 3 FAIL ; famine par pool plein (défaut trouvé en revue) → 1 FAIL avant correctif. Survivant : retrait du contrôle de plafond dans le directeur, équivalent car `ThreatManager.spawn` applique aussi le plafond.

Avertissement `ObjectDB instances were leaked at exit` de `survival_tests.gd` : déjà présent sur `HEAD` (4 à 7 selon l'exécution), sans lien avec la Phase 5.

#### Appareil réel (SM-A235F, APK debug, script `build/device_survival.sh` + sessions complémentaires)

| Vérification | Résultat |
|---|---|
| Accueil → SURVIE | Partie lancée, HUD score / chrono / distance / niveau — [preuve](evidence/2026-11-28_phase5_resultats_sm-a235f.jpg) |
| Partie 1, aucune entrée | Détruit à 20,5 s : `RUN_END score=205 time=20.5 distance=821 level=1` ; écran de résultats correct |
| REJOUER | `RUN_START` ; résistance pleine, 3 leurres, score 0 — [preuve](evidence/2026-11-28_phase5_rejouer_sm-a235f.jpg) |
| Partie 2, manœuvres en boucle (virages, boost, leurres, montée, esquive, descente) | Détruit à 27,1 s, 1 menace évitée ; résultats puis REJOUER OK |
| Partie longue, virage serré continu (joystick tenu par `input motionevent`) | **206,5 s, niveau 5 atteint**, 76 menaces évitées, score 3 964, 8,26 km — [niveau 3 à 1:33](evidence/2026-11-28_phase5_niveau3_sm-a235f.jpg) |
| Retour à l'accueil pendant une partie, puis retour | PAUSE affichée ; bouton pause → la partie reprend (chrono 6 → 9 s) — [preuve](evidence/2026-11-28_phase5_interruption_sm-a235f.jpg) |
| Erreurs logcat | Aucune erreur de script. Une ligne moteur `Couldn't present to Vulkan queue (VK_ERROR_SURFACE_LOST_KHR)` au passage en arrière-plan (surface Android détruite), sans conséquence : la partie reprend normalement |

Non vérifié sur appareil : l'interruption **pendant** la séquence de destruction (couverte en headless) ; le ressenti d'un vrai joueur (gestes `adb` uniquement).

**Résultat 2026-12-12 : Phase 5 validée par l'utilisateur.**

**Constat d'équilibrage (non corrigé, décision requise)** : un virage serré tenu en continu évite toutes les menaces jusqu'au niveau 5 (206 s sans esquive ni leurre, la partie s'est terminée par des impacts au niveau 5). Les menaces existantes perdent leur verrouillage dans un virage serré (règle Phase 3, inchangée).

## Protocole de test manuel — vol libre (SM-A235F)

APK : `build/android/skydodge_debug.apk` (installé). Accueil → TEST DE VOL.

| # | Geste | Attendu |
|---|---|---|
| 1 | Joystick tenu à droite + BOOST tenu (2 doigts) | Virage plus serré et plus rapide, anneau du bouton qui baisse, champ de vision élargi |
| 2 | Joystick tenu + ESQUIVE, puis + FLARES (2 doigts) | Tonneau dans la direction du joystick, leurre sous l'avion, le virage continue |
| 3 | Demi-tour complet avec un losange rouge en approche | Le missile suit le demi-tour ; un virage serré peut lui faire perdre le verrouillage |
| 4 | Lanceur orange qui clignote, passer en travers | Le missile sol-air vise devant l'avion (anticipation) ; virage serré ou leurre pour l'éviter |
| 5 | Menace hors écran (derrière, au-dessus) | Icône au bord de l'écran (flèche rouge / losange orange / carré magenta), jamais sous un bouton ; disparaît quand la menace est visible |
| 6 | Voler tout droit vers le bord (~1 min) | Virage de retour progressif, sans à-coup |
| 7 | Piquer jusqu'à l'eau et relâcher | L'avion glisse sur l'eau, jauge qui baisse chaque seconde, aucune remontée seule ; tirer le joystick pour remonter |
| 8 | Monter jusqu'au plafond | L'assiette est ramenée vers le bas, plafond infranchissable |
| 9 | Relâcher le joystick en virage montant | Retour progressif à l'horizontale |
| 10 | Sons (volume du téléphone monté) | Souffle au boost et à l'esquive, « pop » au leurre, bip grave au refus : **audibles ?** |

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

## Protocole de test manuel — mode Survie (SM-A235F)

APK : `build/android/skydodge_debug.apk` (installé). Accueil → SURVIE.

| # | Geste | Attendu |
|---|---|---|
| 1 | Jouer normalement 1 à 2 min | Score qui monte (10/s), bonus à chaque menace évitée, chrono, distance, niveau 1 → 2 (30 s) → 3 (60 s) |
| 2 | Observer les apparitions | Jamais deux menaces lancées en même temps ; sol-air seulement à partir de ~36 s |
| 3 | Esquive au dernier moment face à un missile | Score +15 (pas +25 en plus) |
| 4 | Se laisser détruire | Explosion ~1,5 s, puis écran AVION DÉTRUIT : score, temps, distance, niveau ; plus de commandes à l'écran |
| 5 | REJOUER | Nouvelle partie immédiate, score 0, niveau 1, résistance et leurres pleins |
| 6 | Bouton accueil juste après l'explosion, puis revenir | PAUSE ; à la reprise, l'écran de résultats apparaît |
| 7 | Ressenti | Difficulté du niveau 1 trop forte / correcte ? Progression perçue ? Virage serré permanent trop efficace ? |

### 2026-12-12 — Phase 6 (collection et amélioration)

Commandes :

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/progression/progression_tests.gd
```

```powershell
& "C:\Program Files\Godot\Godot.exe" --headless --path . --script res://tests/progression/phase6_flow_tests.gd
```

| Suite | Résultat |
|---|---|
| smoke / flight / threats / pursuit / survival / survival_loop / indicators (non-régression phases 0-5) | 14 / 77 / 122 / 30 / 135 / 94 / 23 = **495 OK**, 0 échec |
| `progression_tests.gd` (missions, récompenses, inventaire, avions, moteur et limites, sauvegarde, corruption, migration, redémarrage) | **166 OK** |
| `phase6_flow_tests.gd` (3 missions dans la boucle, échec, parcours complet Menu -> Hangar -> Partie -> Résultats -> Récompenses -> Amélioration -> Nouvelle partie -> redémarrage) | **49 OK** |

Les lignes `ERROR: Parse JSON failed` de `progression_tests.gd` sont attendues (fichiers corrompus volontaires).
Appareil SM-A235F : hangar, mission (HUD), résultats avec récompenses, persistance après arrêt forcé (50 crédits, 1 turbine, record 205) — preuves `docs/evidence/2026-12-12_phase6_*`. L'achat d'amélioration n'a pas été joué sur l'appareil (ressources insuffisantes après une seule partie) : couvert en headless.

## Phase 7 — environnement et audio

- `tests/environment/ocean_tests.gd` (34 vérifs ; île principale, 2 plateformes, 4 navires par variante, trajectoires hors du cœur, navires animés et recyclés, bâtons masqués dans `flight_tests`) : reproductibilité des dispositions, 3 variantes distinctes, cœur de combat (r < 500 m) dégagé, nuages hors cœur et à 200–360 m, aucun chevauchement, kit GLB chargé, aucun collider, budget < 6 000 triangles, remplacement de variante. Mutant vérifié (rayon libre = 0 → 3 échecs).
- `tests/environment/audio_tests.gd` (22 vérifs) : bus indépendants, coupure par bus, persistance, boucles moteur/ambiance, hauteur moteur au boost, musiques, intervalle anti-saturation, polyphonie bornée, alerte prioritaire sous saturation. Mutant vérifié (intervalle désactivé → échec).
- Régression : smoke 14, vol 77, menaces 122, survie 135, boucle 94, progression 166, phase 6 49, indicateurs 23, poursuite 30 — tous verts.
- `AudioCue` (scripts/utilities) : accès null-safe à l'autoload, nécessaire car les tests `--script` compilent les scripts avant l'enregistrement des autoloads.

## Phase 7 — HUD/feedbacks et équilibrage

- `tests/ui/screen_feedback_tests.gd` (19 vérifs) : liseré à l'impact et pulsation d'avion endommagé, traits de vitesse au boost, alertes missile/drone, bandeau de niveau, fondu d'entrée, calque caché au repos (coût nul). Mutants vérifiés (impact sans flash, palier sans bandeau).
- `tests/enemies/pursuit_scenarios.gd` : scénario H (virage serré seul à 100 m) inversé après l'équilibrage — voir `docs/balance.md`.
- `tests/balance/balance_sim.gd` : outil de mesure (non rattaché à la suite de tests).
- Régression complète : smoke 14, vol 78, menaces 122, survie 135, boucle 94, progression 166, phase 6 49, indicateurs 23, feedback 19, poursuite 30, océan 34, audio 22 — verts.

## Phase 7 — Effets, vent, crash (2026-12-13)

- `tests/gameplay/crash_tests.gd` (14) : volumes solides (îles en cône, plateformes et navires en boîte qui suit le navire), crash même en esquive, fin de partie Survie sur décor et dans l'eau, gerbe d'eau. Mutants : vérification de crash retirée → 4 échecs ; eau à 20 de dégâts → 2 échecs.
- `tests/environment/effects_tests.gd` (30) : explosion en 3 couches, écume, préchauffage, fumée qui grossit / dérive / persiste, leurre éteint dont la fumée reste, recyclage sans fumée fantôme, atténuation près de la caméra. Mutants vérifiés (fumée sans croissance, leurre masqué d'un coup).
- `tests/environment/wind_tests.gd` (14) : rafales bornées, nuages qui dérivent et bouclent, filets d'air autour de l'avion, secousses bornées **sans effet sur la trajectoire**, tourbillons d'aile en virage serré/boost. Mutants vérifiés.
- `flight_tests.gd` : contact avec l'eau = destruction (règle validée le 2026-12-13).
- Limite : en headless, le MultiMesh ne restitue pas ses transformations ; les tests lisent les calculs (`TrailEffect.puff`, `WaterSpray.spot_transform`). L'avertissement Vulkan de l'écume (mesh de hauteur nulle) n'est détectable qu'en rendu réel : vérifié par un lancement fenêtré (18 avertissements avant, 0 après).

- 2026-12-13 : essai manuel sur SM-A235F par l'utilisateur — crash décor/eau, fumées, leurres, vent et rubans d'aile **validés**. `wind_tests.gd` (21) couvre le ruban : pointe fine au saumon, élargissement, ondulation croissante, filets plus longs en boost.

## Contrôles Méridien

Depuis la racine après import Godot, exécuter `./tests/check_scripts.ps1` puis `./tests/capture_campaign.ps1`. Les scripts sont chargés après les autoloads. Les captures à 60 Hz sont enregistrées dans `build/visual/` avec un profil séparé. Les positions de vol et les trois premiers chapitres sont préparés pour ce contrôle visuel. Les durées affichées ne servent pas à l’équilibrage. La procédure vérifie aussi les erreurs GDScript dans les journaux.

Après export, `./tests/install_latest.ps1` contrôle le dernier APK avec `tests/check_apk.py`, installe la mise à jour sur le téléphone branché et vérifie le package. Le filtre Android exclut les fichiers de travail de build. Un échec du contrôle bloque l’installation.
