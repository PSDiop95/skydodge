# SKY DODGE — Architecture technique

Référence fonctionnelle : [GDD V1.2](SKY_DODGE_GDD_V1.2.md). Ce document décrit l'état **réel** du code ; il est mis à jour à chaque tâche.

## Socle

| Élément | Valeur |
|---|---|
| Moteur | Godot 4.7.2 stable (officiel) |
| Langage | GDScript typé |
| Renderer | Mobile (Vulkan sur Android) |
| Orientation | Paysage (`display/window/handheld/orientation=0`) |
| Résolution de référence | 1920×1080, stretch `canvas_items`, aspect `expand` |
| Textures | Compression ETC2/ASTC activée |
| Export | Android arm64-v8a, sans build Gradle, APK debug |

## Arborescence actuelle

```text
project.godot            configuration du projet
export_presets.cfg       préréglage Android (aucun secret : keystore debug de l'éditeur)
scenes/main/boot.tscn    scène de démarrage (scène principale)
scripts/autoload/        gestionnaires globaux (autoloads)
scripts/main/            scripts des scènes de main/
resources/aircraft/      profils de pilotage (.tres)
resources/gameplay/      zone de vol, planning de test (.tres)
scenes/aircraft/         avion joueur (F-16 provisoire)
scenes/gameplay/         scène de test de vol, niveau Survie (scène héritée)
scenes/ui/               commandes tactiles, écran de résultats
scripts/aircraft/        avion, modèle provisoire, effet moteur
scripts/gameplay/        caméra, zone de vol, repères visuels, scène de test
scripts/ui/              joystick, boutons tactiles, indicateurs hors écran, couche de commandes
scripts/utilities/       moniteur de performance
scripts/systems/         résistance (dégâts), couches de collision, score, courbe de difficulté
scripts/enemies/         menaces, ThreatManager, profils
scripts/effects/         traînées, explosions (provisoires)
scenes/enemies/          scènes des 3 menaces
resources/enemies/       profils de menaces (.tres)
tests/enemies/           tests headless des menaces et dégâts
tests/smoke/             smoke test headless
tests/gameplay/          tests headless du pilotage et des systèmes de survie
tests/ui/                tests headless des indicateurs hors écran
docs/                    GDD, architecture, tests, preuves
.claude/                 agents et skills Claude Code Game Studios (MIT)
```

Les autres dossiers de la cible CLAUDE.md §4 sont créés au moment où ils reçoivent du contenu, pour éviter les dossiers vides.

## Autoloads

| Nom | Script | Rôle |
|---|---|---|
| `GameManager` | `scripts/autoload/game_manager.gd` | État global de l'application |

### GameManager — machine à états

États : `BOOT`, `MAIN_MENU`, `HANGAR`, `PLAYING`, `PAUSED`, `RESULTS`.

```text
BOOT      -> MAIN_MENU
MAIN_MENU -> HANGAR | PLAYING
HANGAR    -> MAIN_MENU | PLAYING
PLAYING   -> PAUSED | RESULTS
PAUSED    -> PLAYING | MAIN_MENU
RESULTS   -> MAIN_MENU | HANGAR | PLAYING
```

- Toute transition hors table est refusée (`change_state` retourne `false` + avertissement).
- `state_changed(previous, current)` est émis à chaque transition acceptée.
- L'état `PAUSED` met l'arbre de scène en pause ; en sortir le relance.
- Interruption mobile (`NOTIFICATION_APPLICATION_PAUSED` / `FOCUS_OUT`) pendant `PLAYING` → `PAUSED`.

## Pilotage — vol libre 3D à 360° (refonte validée le 2026-11-27)

Point de retour : commit `7446fcd` « Phase 4 - Survival Systems - World Axes Baseline » (pilotage en couloir, axes monde).

```text
FlightTest (scenes/gameplay/flight_test.tscn)
├── PlayerAircraft      cap / assiette / roulis explicites, avance selon -Z LOCAL
│   └── Visual          reçoit uniquement le tonneau d'esquive
│       ├── F16Placeholder   primitives, PROVISOIRE
│       └── EngineEffect     cône additif pulsé, PROVISOIRE
├── ChaseCamera         repère de trajectoire lissé (slerp), distance constante, priorité 100
├── Ocean               plan suivant l'avion (déplacé par ReferenceMarkers, sans retard)
├── ReferenceMarkers    64 bouées PROVISOIRES en MultiMesh recyclées autour de l'avion (1 draw call)
└── FlightControls      CanvasLayer (PROCESS_MODE_ALWAYS)
    ├── ThreatIndicators  icônes des menaces hors écran (priorité 200, après la caméra)
    ├── Joystick        TouchJoystick flottant, 45 % gauche
    ├── Boost/Flares/Esquive  TouchActionButton -> actions InputMap
    └── PauseButton     -> GameManager PLAYING <-> PAUSED
```

- **État de vol** : `heading` (lacet), `pitch` (assiette, ±70°), `bank` (roulis réel, ±60°). `basis = Basis.from_euler(pitch, heading, bank)`. Avant = `-basis.z` ; `velocity = forward() × vitesse` en permanence (40 m/s, 64 m/s en boost, aucun frein).
- **Joystick (arcade)** : X = taux de virage (70 °/s), Y = taux d'assiette (55 °/s, haut = monter ; `invert_vertical` prêt pour une option). Taux lissés (`rate_responsiveness`). Relâché (|Y| < zone morte) : retour progressif à l'horizontale (35 °/s) ; jamais pendant une commande, même faible. Roulis suit le virage.
- **Repère de trajectoire** `flight_basis()` = cap + assiette sans roulis : axes de l'esquive, du largage des leurres et de la caméra.
- **Zone de vol** (`FlightZone`, `resources/gameplay/flight_zone_default.tres`, calculs purs) : rayon 1 500 m autour de l'origine. Dans les 350 derniers mètres, l'entrée de virage est mélangée progressivement (smoothstep) à un virage vers le centre : ni mur ni téléport. Plafond 400 m : poussée progressive vers le bas dans les 60 derniers mètres, plafond infranchissable. Eau = limite basse : jamais traversée, 20 dégâts au contact puis toutes les 1 s ; **aucune remontée assistée**.
- **Caméra** : quaternion du repère de trajectoire lissé (slerp exponentiel, indépendant du framerate) ; position = cible + orientation × décalage (0 ; 2,4 ; 8) : distance constante, aucun axe horizontal imposé. 25 % du roulis, +10° de FOV en boost.
- **Repères visuels** : grille 8×8 de bouées espacées de 70 m, chaque instance occupant la cellule (modulo la grille) la plus proche de l'avion ; réécrites seulement au changement de cellule. Décor sans collision, à remplacer en Phase 7.
- `PlayerAircraft.input_vector` est la seule entrée ; `FlightControls.get_flight_input()` choisit joystick (si tenu) ou clavier. Mouvement dans `_process` ; caméra puis indicateurs traités après l'avion.
- Classe nommée `TouchJoystick` : `VirtualJoystick` est une classe native de Godot 4.7.
- Rendu 3D à 75 % sur mobile (`rendering/scaling_3d/scale.mobile=0.75`), interface à pleine résolution. Voir [performance.md](performance.md).

## Menaces et dégâts (Phase 3)

```text
FlightTest
├── PlayerAircraft
│   ├── Hurtbox (Area3D)       couche player_hurtbox, masque threats, boîte 2×0,6×3 m
│   ├── Health (AircraftHealth) point d'entrée UNIQUE des dégâts
│   └── DamageFeedback         clignotement à l'impact, fumée DAMAGED, modèle masqué DESTROYED
├── ThreatManager              pools pré-instanciés (4/type), apparitions selon ThreatSpawnSchedule
│   ├── AirToAirMissile ×4     (hérite de Threat)
│   ├── SurfaceToAirMissile ×4
│   └── KamikazeDrone ×4
├── Explosions (ExplosionPool) 8 sphères additives réutilisées
└── TestHud/ResistanceGauge    jauge PROVISOIRE
```

**Couches de collision** (`scripts/systems/collision_layers.gd`, noms dans `project.godot`) : 1 `world` (réservé), 2 `player_hurtbox`, 3 `threats`, 4 `countermeasures` (réservé, inutilisé : les leurres ne passent pas par la physique). Seule la hurtbox surveille ; les menaces sont passives (`collision_mask = 0`) : aucun test menace↔menace.

**Flux d'un impact** : `Hurtbox.area_entered` → `AircraftHealth` → `Threat.consume_impact()` (désarme et renvoie les dégâts du profil, une seule fois) → `apply_damage()` → signaux `damaged` / `state_changed` / `destroyed`. `ThreatManager` reçoit `impacted` et rend la menace au pool ; la scène déclenche flash + explosion.

**États** : `NORMAL` → `DAMAGED` (résistance ≤ `damaged_ratio` × max) → `DESTROYED` (0). Après destruction, `apply_damage` renvoie 0 et la hurtbox est désactivée.

**Threat (base)** : `activate` → `step` → impact ou expiration → `deactivate`. Poursuite arcade : `heading` tourné d'au plus `turn_rate` °/s vers la cible ; perte de verrouillage **définitive** hors cône ou hors portée (menace évitable). Expiration (distance et direction réelles, aucun axe monde) : durée de vie, altitude < -1, plus de 700 m de la cible, ou verrouillage perdu ET menace qui s'éloigne à plus de 40 m. Un missile verrouillé poursuit donc l'avion après un demi-tour complet. `heading` est distinct de `velocity` : l'oscillation du drone ne dévie pas le cap.

| Menace | Comportement |
|---|---|
| Missile air-air | Apparaît devant sur un flanc (±30, +4, -280 dans le repère du cap), poursuite **anticipée** (`lead_factor` 1), 45 m/s, virage 40 °/s, cône 60° |
| Missile sol-air | Lanceur au sol + voyant clignotant pendant 1,2 s, montée verticale 0,6 s, puis poursuite **anticipée** (cône 120°, `lead_factor` 1) |
| Drone kamikaze | Apparaît à 260 m devant, plus lent (28 m/s) mais plus agile (70 °/s), oscillation latérale ±1,5 m, poursuite **pure** (`lead_factor` 0) |

**Apparitions relatives au cap** : `ThreatManager.heading_basis()` (cap horizontal de la cible, assiette et roulis ignorés) oriente les décalages du planning (X droite, Y haut, Z négatif = devant).

**Anticipation (missiles sol-air et air-air)** : point visé = cible + vitesse × t, t = temps d'interception exact à vitesse max (`Threat.intercept_time`, racine de |rel + v·t| = v_max·t), borné à 3 s, nul sans solution (cible plus rapide qui fuit : poursuite pure). Le cône de verrouillage reste évalué sur la position réelle. Rotation toujours bornée : le joueur peut l'éviter en virant serré, par leurre ou esquive.

**Pourquoi l'air-air anticipe (diagnostic du 2026-11-27)** : tiré de face sur un avion en ligne droite (rapprochement 85 m/s), la poursuite pure sature le virage de 40 °/s dans les derniers mètres ; l'angle dépasse le cône de 60° à ~3 m, le verrouillage est perdu et le missile passe à 2,6 m sans toucher. Avec `lead_factor` 1 il vise le point d'interception : impact en ligne droite, montée et descente ; vitesse, virage, cône, durée de vie et règle de perte de verrouillage inchangés. Il reste évitable : demi-tour, virage serré déclenché à ≥ 80-100 m, esquive à 15-50 m, leurre jusqu'à ~80 m (scénarios `tests/enemies/pursuit_scenarios.gd`).

**Spécialisation du drone kamikaze** : poursuite pure à 28 m/s, plus lent que l'avion (40 m/s) mais plus agile (70 °/s). Il menace l'avion qui vole droit vers lui ; une montée ou une descente franche le distance (il ne rattrape pas une cible plus rapide). Choix de design conservé tel quel.

**Données** : `ThreatProfile` (`resources/enemies/*.tres`), `ThreatSpawnSchedule` (`resources/gameplay/threat_test_schedule.tres`, rythme FIXE de test, max 6 actives), `ResistanceProfile` (`resources/aircraft/f16_resistance.tres`, 100 pts, seuil DAMAGED 60 %). **Valeurs provisoires, à équilibrer.**

**Effets PROVISOIRES** (ni particules ni lumières) : `TrailEffect` (MultiMesh, 1 draw call par traînée), `ExplosionPool`, propulsion du drone (réutilise `engine_effect.gd`), modèles primitifs `ThreatVisuals` à matériaux partagés, `visual_scale` = 2 (exagération arcade, sans effet sur la zone d'impact).

**Lisibilité** : chaque menace porte un marqueur de détection (`DetectionMarker`) de taille constante à l'écran (`fixed_size` + billboard, ~16 px en 1080p), non affecté par le brouillard, d'une couleur par type (rouge air-air, orange sol-air, magenta drone), masqué à moins de 45 m où le modèle prend le relais. Les lueurs émissives et les traînées ignorent aussi le brouillard. Distances d'apparition : air-air 280 m, sol-air 300 m, drone 260 m ; vitesse max air-air 45 m/s. Temps de réaction garanti par test : ≥ 3 s.

**Lanceur sol-air** (`SamLauncher`) : nœud frère du missile (ajouté au parent en différé, construit dans `_init`), donc indépendant de sa visibilité. À la désactivation du missile, il éteint son voyant et s'enfonce dans l'eau en 1,2 s. Libéré à la destruction du missile (`NOTIFICATION_PREDELETE`).

**Réapparition de test** : après destruction, `flight_test.gd` fige l'avion, coupe les apparitions et remet l'avion en vol au bout de 3 s. Conservée dans la scène de test ; le mode Survie (Phase 5) la remplace par la fin de partie.

## Systèmes de survie (Phase 4)

```text
PlayerAircraft
├── Boost (BoostController)   jauge d'énergie, press()/release(), step() appelé par l'avion
├── Flares (FlareController)  stock + recharge, pool de 4 Flare (top_level), largage
├── Dodge (DodgeController)   manœuvre, fenêtre de protection, cooldown, step() appelé par l'avion
└── SurvivalFeedback          flamme moteur ×2,3 pendant le boost, sons générés, bip de refus
```

- **Séparation** : les contrôleurs n'ont ni visuel ni UI ; ils émettent `started` / `stopped` / `deployed` / `finished` / `activation_refused`. `SurvivalFeedback` (effets), `FlightControls.bind_survival` (HUD) et `ChaseCamera` (FOV) ne font que lire.
- **Ordre** : `PlayerAircraft.step()` avance `Boost` puis `Dodge` avant le déplacement (pas de décalage d'une frame, tests déterministes). `FlareController` a son propre `_process` (recharge).
- **Entrées** : `flight_test.gd` lit les actions `boost` (état tenu : aucun relâchement perdu pendant la pause ou la destruction), `flares` et `dodge` (fronts). Aucun nouveau système de contrôle : mêmes boutons, même InputMap.
- **Vitesse** (vol libre) : `velocity = forward() × forward_speed × mult_boost`, selon l'axe avant LOCAL ; `move_multiplier` (×1,25) multiplie les taux de virage et d'assiette (maniabilité). La poussée d'esquive, dans le repère de trajectoire (`flight_basis() × thrust`), est ajoutée APRÈS : jamais multipliée par le boost, jamais stockée dans `velocity`. Plafond et eau s'appliquent ensuite ; au bord du rayon, une esquive vers l'extérieur peut dépasser d'au plus une course (≈ 12 m) avant le virage de retour.
- **Largage des leurres** : offset et vitesse d'éjection exprimés dans le repère de trajectoire (`flight_basis()`), plus 100 % de la vitesse de l'avion.
- **Leurres → menaces** : au largage, `FlareController` appelle `Threat.try_decoy(flare)` sur chaque menace active. La menace décide : `profile.heat_seeking`, verrouillage actif, leurre dans SA portée et SON cône, largage (`serial`) jamais utilisé sur elle. Détournée, elle poursuit le leurre avec la poursuite existante (`pursue`). `primary_target` garde le joueur (nettoyage, marqueur). Leurre éteint ou recyclé (autre `serial`) → retour à `primary_target`, verrouillage réévalué par `pursue` (hors cône = perdu définitivement, règle Phase 3). Missile à ≤ 3 m du leurre → explose (`detonated_on_decoy`, explosion visible).
- **Protection d'esquive** : `AircraftHealth` ignore les menaces qui entrent dans la hurtbox pendant `DodgeController.is_invulnerable()` (signal `impact_avoided`, menace non consommée). À la fermeture de la fenêtre, les menaces encore superposées frappent normalement : la protection ne dépasse jamais la fenêtre configurée.
- **HUD** : `TouchActionButton` gagne `available` (grisé, reste pressable pour signaler le refus), `progress` (anneau), `badge` (stock), `flash()` (impulsion blanche ou rouge 0,25 s). Redessin seulement si la valeur change d'au moins 1 % ; disposition inchangée.

### Paramètres retenus (validés le 2026-11-27, `resources/aircraft/f16_*.tres`)

| Système | Paramètre | Valeur |
|---|---|---|
| Boost | Vitesse avant / maniabilité (taux de virage et d'assiette) | ×1,6 / ×1,25 |
| Boost | Énergie max, consommation, régénération | 100, 35/s, 20/s |
| Boost | Délai avant régénération, seuil d'activation | 0,5 s, 15 |
| Boost | Énergie à 0 | arrêt automatique, nouvel appui requis |
| Boost | FOV caméra (`ChaseCamera.boost_fov_bonus`) | +10° |
| Leurres | Stock, recharge | 3, +1 toutes les 6 s |
| Leurres | Sensibles / insensibles | air-air, sol-air / drone kamikaze |
| Leurres | Durée de vie, rayon de détonation | 2,5 s, 3 m |
| Leurres | Largage (offset, éjection dans le repère de trajectoire, héritage, gravité) | (0, -0,8, 0,5), (0, -1, 0,5), 100 %, 1,5 m/s² — visible ≥ 1 s en vol rectiligne ou virage léger ; ~0,5 s en virage serré (point ouvert) |
| Esquive | Durée, protection centrée, cooldown | 0,45 s, 0,20 s (0,125 → 0,325 s), 3 s |
| Esquive | Poussée max (profil en sinus), tonneau | 26 m/s (≈ 7,4 m), 360° |
| Esquive | Direction | joystick si ≥ 0,25, sinon côté du roulis, à plat : droite |

Efficacité mesurée (test physique) : un leurre largué face à un missile air-air arrivant à 180 m évite l'impact ; en essai exploratoire, largué à ~60 m (≈ 0,7 s avant impact) il est trop tard.

## Boucle de jeu — mode Survie (Phase 5, validée le 2026-11-28)

```text
SurvivalLevel (scenes/gameplay/survival_level.tscn, HÉRITÉE de flight_test.tscn)
│   script survival_level.gd (étend flight_test.gd : destruction -> fin de partie, rejouer)
├── … composition de FlightTest inchangée (avion, caméra, commandes, menaces, explosions, jauge)
├── ThreatManager           auto_spawn = false : les apparitions viennent du directeur
├── ThreatDirector          rythme des apparitions (DifficultyCurve), règles d'équité
├── SurvivalSession         RUNNING -> ENDING -> ENDED ; ScoreTracker ; résultat figé
├── SurvivalHudLayer/SurvivalHud   score, chrono, distance, niveau (sous la jauge)
└── ResultsScreen (CanvasLayer 10) score, temps, distance, niveau, REJOUER
```

| Élément | Fichier | Rôle |
|---|---|---|
| `ScoreProfile` | `scripts/systems/score_profile.gd`, `resources/gameplay/survival_score.tres` | 10 pts/s, +25 menace évitée, +15 esquive réussie |
| `ScoreTracker` | `scripts/systems/score_tracker.gd` | `RefCounted` pur : temps, distance, bonus ; attribution unique par activation de menace (id d'instance, rouverte à chaque `threat_spawned`) ; `freeze()` |
| `DifficultyTier` / `DifficultyCurve` | `scripts/systems/difficulty_*.gd`, `resources/gameplay/survival_difficulty.tres` | 5 paliers ; intervalles interpolés linéairement entre paliers ; type absent (0) introduit à mi-intervalle ; plafond entier +1 par palier ; constant au-delà du dernier |
| `ThreatDirector` | `scripts/enemies/threat_director.gd` | Minuteurs par type ; type le plus en retard d'abord, parmi les pools non pleins (un pool plein ne bloque pas les autres) ; écart 1,5 s ; report si plafond atteint ; séparation 40 m (l'air-air essaie l'autre flanc, sinon report 0,5 s) ; pas de sol-air au-dessus de 250 m ; plafond `ThreatManager.max_active` recalculé au changement de palier |
| `SurvivalSession` | `scripts/gameplay/survival_session.gd` | Relie `threat_spawned` / `threat_impacted` / `threat_expired` / `impact_avoided` au score ; à `destroyed` : ENDING (directeur arrêté, score figé, résultat calculé une fois, en lecture seule) ; après 1,5 s : `clear_all()` puis ENDED (`run_ended`). Ne connaît ni l'UI ni `GameManager` |
| `SurvivalHud` | `scripts/ui/survival_hud.gd` | Lecture seule ; textes réécrits seulement quand la valeur affichée change |
| `ResultsScreen` | `scripts/ui/results_screen.gd`, `scenes/ui/results_screen.tscn` | Résultat figé ; REJOUER désactivé après le premier appui (double toucher) |

- **Modifications de l'existant (minimales)** : `ThreatManager` gagne `max_active` modifiable en jeu (initialisé depuis le planning), `plan_spawn()` (placement sans activation, même tirage qu'avant), `has_free()` et `set_seed()` ; `flight_test.gd` isole `_play_destruction()` et `_reset_world()` (comportement de la scène de test inchangé) ; `FlightControls.set_gameplay_enabled()` masque les commandes et coupe l'`_input` du joystick pendant les résultats ; `AircraftHealth.reset()` vide la liste des menaces protégées ; accueil : bouton SURVIE (TEST DE VOL conservé, plus petit, dessous).
- **Comportements des menaces inchangés** (poursuite, anticipation, verrouillage, leurres).
- **États** : `GameManager` inchangé (`PLAYING -> RESULTS -> PLAYING`). Interruption mobile pendant ENDING : l'arbre est en pause, le compte à rebours de `_process` s'arrête et reprend à la reprise ; le passage à RESULTS se fait donc toujours depuis PLAYING. La pause est sans effet pendant RESULTS.
- **Rejouer** : sans rechargement de scène ; `_reset_world()` (menaces, avion, résistance, boost, leurres, esquive, caméra), HUD et commandes réaffichés, `RESULTS -> PLAYING`, `start_run()` (score et directeur remis à zéro).
- **Esquive réussie** : +15 attribués au signal `impact_avoided` (entrée de la menace dans la hurtbox pendant la protection). Cas limite connu : si la menace chevauche encore la hurtbox à la fermeture de la fenêtre, elle touche quand même ; les +15 restent acquis.
- **Traces appareil** : `RUN_START` / `RUN_END score=… time=… distance=… level=… avoided=… dodged=…` dans `adb logcat -s godot:*`.

## Décisions validées (2026-11-27)

| # | Décision |
|---|---|
| 1 | Référence : GDD V1.2, chemin `docs/SKY_DODGE_GDD_V1.2.md` (pas de doublon `GDD.md`) |
| 2 | Gameplay d'abord avec modèles provisoires ; Polyfork prioritaire pour les assets définitifs |
| 3 | Esquive obligatoire dans le MVP |
| 4 | Boost : jauge d'énergie consommée pendant l'usage, régénération progressive |
| 5 | Leurres : stock limité, recharge progressive |
| 6 | Hangar MVP : hangar 3D simplifié avec le F-16 |
| 7 | Mobile : paysage, joystick virtuel à gauche (horizontal + vertical), boutons Boost / Flares / Esquive à droite, Pause en haut |
| 8 | Vol libre 3D à 360° (remplace le couloir) : joystick arcade haut = monter, gauche/droite = virer ; rayon 1 500 m à virage de retour progressif, plafond configurable, eau = dégâts sans remontée assistée ; vitesse 40 m/s mini, boost 64 m/s, pas de frein ; indicateurs hors écran par catégorie |
| 9 | (2026-11-28) Mode Survie : score 10 pts/s, +25 évitement, +15 esquive (jamais cumulés), distance affichée seulement ; 5 paliers 0/30/60/100/150 s, plafond 6 menaces ; directeur 1,5 s / 40 m / sol-air ≤ 250 m ; fin de partie ENDING 1,5 s ; résultats avec REJOUER seul |

## Indicateurs hors écran (`ThreatIndicators`)

- Une icône par menace active hors du champ de la caméra ; masquée dès qu'elle y revient. Direction calculée dans le repère caméra (valable devant et derrière).
- Catégories : forme (air-air flèche, sol-air losange, drone carré) + couleur du marqueur 3D de la menace ; chevron de direction.
- Placement : contour intérieur (retrait 64 px) découpé en emplacements espacés d'une icône + 8 px ; emplacements touchant un obstacle (boutons, pause, moniteur FPS, jauge, zone dessinée du joystick, marge 12 px) exclus ; la menace la plus proche choisit d'abord l'emplacement libre le plus proche de sa direction. Aucun chevauchement par construction.
- Un seul `Control`, dessin immédiat, tableaux réutilisés. Branché par `FlightControls.bind_threats(camera, threats, obstacles_extérieurs)`.

## Conventions

- Fichiers et dossiers en `snake_case` ; classes et autoloads en `PascalCase`.
- Données d'équilibrage dans des `Resource`, jamais en dur dans les scripts de comportement.
- Communication inter-systèmes par signaux ; pas de référence circulaire.
- Les fichiers `.uid` générés par Godot sont versionnés avec leur script.

## Progression permanente (Phase 6)

```text
Données (Resources)                 Logique pure (RefCounted)            Autoloads / scènes
AircraftDefinition + Catalog   ──►  ProgressionService  ◄── PlayerData   SaveManager (charge/sauve, headless = fichier distinct)
UpgradeDefinition (Moteur)          Inventory (transactions)             ProgressionManager (catalogues, mission choisie)
MissionDefinition + Catalog         RewardCalculator (récompenses, XP)   HangarScreen + HangarUi (hangar 3D)
EconomyProfile                      MissionTracker (suivi mission)       SurvivalLevel / ResultsScreen (intégration)
                                    SaveStore (JSON atomique, .bak)
```

- **Données** : `resources/aircraft/` (F-16, catalogue), `resources/upgrades/engine.tres` (10 niveaux, coûts), `resources/missions/` (3 missions + catalogue), `resources/economy/economy_profile.tres` (tous les montants). Ajouter un avion = une `AircraftDefinition` dans le catalogue (le hangar affiche déjà les avions verrouillés).
- **Missions** : `SurvivalSession.set_mission()` + `MissionTracker`. Objectif atteint -> partie terminée en réussite (`outcome = mission_completed`, sans délai d'explosion) ; destruction avant l'objectif ou limite de temps -> échec. Missiles évités = air-air + sol-air (pas les drones), même règle d'attribution unique que le score.
- **Récompenses** : `ProgressionService.apply_run_result(result)` ; clé d'unicité `run_id` (généré à chaque `start_run`, protégé en mémoire et par `last_rewarded_run_id` sauvegardé). Récompense de partie selon la durée (50 / 100 / 150 à 250 crédits, rien sous 10 s) ; prime de mission (150 normale / 300 difficile) versée à la PREMIÈRE réussite seulement. Reçu affiché par `ResultsScreen`.
- **Moteur** : +3 % de vitesse de croisière par niveau (10 niveaux, +30 %), +2 points de statistique par niveau. `AircraftDefinition.build_flight_profile()` copie le profil de base (jamais modifié) ; appliqué par `survival_level._apply_progression()`.
- **Sauvegarde** : `user://skydodge_save.json` (`user://skydodge_save_headless.json` en headless), version 1, écriture atomique `.tmp` -> `.bak` -> remplacement, `.corrupt` conservé, `.newer` pour une version future ; entrées assainies (`PlayerData.from_dict`) ; migrations par table `PlayerData.MIGRATIONS` (vide à ce jour). Sauvegarde après chaque transaction et à l'interruption de l'application.
- **Flux** : `boot` (HANGAR) -> `hangar` (mission, avion, amélioration, JOUER) -> `survival_level` -> `ResultsScreen` (HANGAR / REJOUER, REJOUER conserve la mission).
- **Décisions de valeurs (à valider)** : objectifs 90 s / 6 missiles / 5 km (difficile) ; prime de mission unique ; coûts du moteur (crédits 100 à 1 500, turbines 1 à 6) ; seuil anti-abus 10 s ; XP pilote = score, 500 × L(L-1)/2 ; seule la statistique de vitesse agit sur le jeu, les 5 autres sont des données d'affichage.

## V2 espionnage

- `scripts/stealth/` : StealthGrid réunit RadarField, Sentinel et bouées ; SignalTrail et Courier sont indépendants. RadarWatch reste seul juge de l'exposition.
- `LevelFx` réunit style, ralenti, radio, radar de bord et cartons ; il ne modifie aucune règle.
- La campagne est lue dans le catalogue (`chapter`) : ajouter un dossier ne demande aucun script d'interface.
- Champs de sauvegarde V2 facultatifs, version inchangée : les anciennes sauvegardes restent lisibles.
- `AircraftHealth.sealed` interdit tout dégât après la fin d'une partie.
- `tests/run_all.sh` lance les suites en parallèle, un profil isolé par suite.
