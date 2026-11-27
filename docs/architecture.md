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
resources/gameplay/      limites de vol (.tres)
scenes/aircraft/         avion joueur (F-16 provisoire)
scenes/gameplay/         scène de test de vol
scenes/ui/               commandes tactiles
scripts/aircraft/        avion, modèle provisoire, effet moteur
scripts/gameplay/        caméra, limites, scène de test
scripts/ui/              joystick, boutons tactiles, couche de commandes
scripts/utilities/       moniteur de performance
tests/smoke/             smoke test headless
tests/gameplay/          tests headless du pilotage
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

## Pilotage (Phase 2)

```text
FlightTest (scenes/gameplay/flight_test.tscn)
├── PlayerAircraft      avancement -Z constant, X/Y lissés, clamp FlightBounds
│   └── Visual          reçoit roulis/tangage/lacet (découplé du déplacement)
│       ├── F16Placeholder   primitives, PROVISOIRE
│       └── EngineEffect     cône additif pulsé, PROVISOIRE
├── ChaseCamera         Z rigide, X/Y lissés (exp), 25 % du roulis, priorité 100
├── Ocean               plan suivant l'avion, texture en coordonnées monde
└── FlightControls      CanvasLayer (PROCESS_MODE_ALWAYS)
    ├── Joystick        TouchJoystick flottant, 45 % gauche
    ├── Boost/Flares/Esquive  TouchActionButton -> actions InputMap
    └── PauseButton     -> GameManager PLAYING <-> PAUSED
```

- `PlayerAircraft.input_vector` est la seule entrée ; `FlightControls.get_flight_input()` choisit joystick (si tenu) ou clavier.
- Réglages : `AircraftFlightProfile` (vitesses, réactivité, angles max) et `FlightBounds` (min/max X/Y), dans `resources/`.
- Mouvement dans `_process` (pas de physique) ; la caméra est traitée après l'avion pour éviter tout décalage d'une frame.
- Boutons Boost/Flares/Esquive : pressent leur action InputMap, **aucune mécanique branchée** (Phase 4).
- Classe nommée `TouchJoystick` : `VirtualJoystick` est une classe native de Godot 4.7.
- Rendu 3D à 75 % sur mobile (`rendering/scaling_3d/scale.mobile=0.75`), interface à pleine résolution. Voir [performance.md](performance.md).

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

## Conventions

- Fichiers et dossiers en `snake_case` ; classes et autoloads en `PascalCase`.
- Données d'équilibrage dans des `Resource`, jamais en dur dans les scripts de comportement.
- Communication inter-systèmes par signaux ; pas de référence circulaire.
- Les fichiers `.uid` générés par Godot sont versionnés avec leur script.
