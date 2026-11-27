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
scripts/systems/         résistance (dégâts), couches de collision
scripts/enemies/         menaces, ThreatManager, profils
scripts/effects/         traînées, explosions (provisoires)
scenes/enemies/          scènes des 3 menaces
resources/enemies/       profils de menaces (.tres)
tests/enemies/           tests headless des menaces et dégâts
tests/smoke/             smoke test headless
tests/gameplay/          tests headless du pilotage et des systèmes de survie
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
- Boutons Boost/Flares/Esquive : pressent leur action InputMap ; `flight_test.gd` les traduit en commandes de survie (Phase 4).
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

**Threat (base)** : `activate` → `step` → impact ou expiration → `deactivate`. Poursuite arcade : `heading` tourné d'au plus `turn_rate` °/s vers la cible ; perte de verrouillage **définitive** hors cône ou hors portée (menace évitable). Expiration : durée de vie, altitude < -1, ou > 40 m derrière la cible. `heading` est distinct de `velocity` : l'oscillation du drone ne dévie pas le cap.

| Menace | Comportement |
|---|---|
| Missile air-air | Apparaît devant sur un flanc (±30, +4, -220), poursuite, virage 40 °/s, cône 60° |
| Missile sol-air | Lanceur au sol + voyant clignotant pendant 1,2 s, montée verticale 0,6 s, puis poursuite (cône 120°) |
| Drone kamikaze | Apparaît à 200 m devant, plus lent (28 m/s) mais plus agile (70 °/s), oscillation latérale ±1,5 m |

**Données** : `ThreatProfile` (`resources/enemies/*.tres`), `ThreatSpawnSchedule` (`resources/gameplay/threat_test_schedule.tres`, rythme FIXE de test, max 6 actives), `ResistanceProfile` (`resources/aircraft/f16_resistance.tres`, 100 pts, seuil DAMAGED 60 %). **Valeurs provisoires, à équilibrer.**

**Effets PROVISOIRES** (ni particules ni lumières) : `TrailEffect` (MultiMesh, 1 draw call par traînée), `ExplosionPool`, propulsion du drone (réutilise `engine_effect.gd`), modèles primitifs `ThreatVisuals` à matériaux partagés, `visual_scale` = 2 (exagération arcade, sans effet sur la zone d'impact).

**Lisibilité** : chaque menace porte un marqueur de détection (`DetectionMarker`) de taille constante à l'écran (`fixed_size` + billboard, ~16 px en 1080p), non affecté par le brouillard, d'une couleur par type (rouge air-air, orange sol-air, magenta drone), masqué à moins de 45 m où le modèle prend le relais. Les lueurs émissives et les traînées ignorent aussi le brouillard. Distances d'apparition : air-air 280 m, sol-air 300 m, drone 260 m ; vitesse max air-air 45 m/s. Temps de réaction garanti par test : ≥ 3 s.

**Lanceur sol-air** (`SamLauncher`) : nœud frère du missile (ajouté au parent en différé, construit dans `_init`), donc indépendant de sa visibilité. À la désactivation du missile, il éteint son voyant et s'enfonce dans l'eau en 1,2 s. Libéré à la destruction du missile (`NOTIFICATION_PREDELETE`).

**Réapparition de test** : après destruction, `flight_test.gd` fige l'avion, coupe les apparitions et remet l'avion en vol au bout de 3 s. Outil de test, remplacé par la fin de partie en Phase 5.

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
- **Vitesse** : `velocity.z = -forward_speed × mult_boost`, X/Y ciblés × `move_multiplier`. La poussée d'esquive est ajoutée APRÈS (`position += (velocity + dodge_velocity()) × dt`) : jamais multipliée par le boost, jamais stockée dans `velocity`. Les limites `FlightBounds` s'appliquent ensuite comme avant.
- **Leurres → menaces** : au largage, `FlareController` appelle `Threat.try_decoy(flare)` sur chaque menace active. La menace décide : `profile.heat_seeking`, verrouillage actif, leurre dans SA portée et SON cône, largage (`serial`) jamais utilisé sur elle. Détournée, elle poursuit le leurre avec la poursuite existante (`pursue`). `primary_target` garde le joueur (nettoyage, marqueur). Leurre éteint ou recyclé (autre `serial`) → retour à `primary_target`, verrouillage réévalué par `pursue` (hors cône = perdu définitivement, règle Phase 3). Missile à ≤ 3 m du leurre → explose (`detonated_on_decoy`, explosion visible).
- **Protection d'esquive** : `AircraftHealth` ignore les menaces qui entrent dans la hurtbox pendant `DodgeController.is_invulnerable()` (signal `impact_avoided`, menace non consommée). À la fermeture de la fenêtre, les menaces encore superposées frappent normalement : la protection ne dépasse jamais la fenêtre configurée.
- **HUD** : `TouchActionButton` gagne `available` (grisé, reste pressable pour signaler le refus), `progress` (anneau), `badge` (stock), `flash()` (impulsion blanche ou rouge 0,25 s). Redessin seulement si la valeur change d'au moins 1 % ; disposition inchangée.

### Paramètres retenus (validés le 2026-11-27, `resources/aircraft/f16_*.tres`)

| Système | Paramètre | Valeur |
|---|---|---|
| Boost | Vitesse avant / latérale et verticale | ×1,6 / ×1,25 |
| Boost | Énergie max, consommation, régénération | 100, 35/s, 20/s |
| Boost | Délai avant régénération, seuil d'activation | 0,5 s, 15 |
| Boost | Énergie à 0 | arrêt automatique, nouvel appui requis |
| Boost | FOV caméra (`ChaseCamera.boost_fov_bonus`) | +10° |
| Leurres | Stock, recharge | 3, +1 toutes les 6 s |
| Leurres | Sensibles / insensibles | air-air, sol-air / drone kamikaze |
| Leurres | Durée de vie, rayon de détonation | 2,5 s, 3 m |
| Leurres | Largage (offset, éjection, héritage, gravité) | (0, -0,8, 0,5), (0, -1, 0,5), 100 %, 1,5 m/s² — réglage technique pour rester au moins 1 s à l'écran |
| Esquive | Durée, protection centrée, cooldown | 0,45 s, 0,20 s (0,125 → 0,325 s), 3 s |
| Esquive | Poussée max (profil en sinus), tonneau | 26 m/s (≈ 7,4 m), 360° |
| Esquive | Direction | joystick si ≥ 0,25, sinon côté du roulis, à plat : droite |

Efficacité mesurée (test physique) : un leurre largué face à un missile air-air arrivant à 180 m évite l'impact ; en essai exploratoire, largué à ~60 m (≈ 0,7 s avant impact) il est trop tard.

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
