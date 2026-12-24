# SKY DODGE — Registre des assets

| ID | Nom | Catégorie | Source | Licence | Date | Format | Triangles | Textures | Optimisation | Intégration | Validation |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ENV-OCEAN-001 | Kit décors océan (23 pièces : île principale avec phare/arbres/cabanes, 3 îles, 4 anneaux d'écume, 2 pics, 2 récifs, 3 nuages, 2 plateformes militaires, porte-avions, destroyer, patrouilleur, 3 sillages) | Environnement | Création originale, Blender 5.2 (MCP + script `art_work/blender/build_ocean_kit.py`) | Œuvre originale du projet, aucun tiers | 2026-12-13 | GLB | ≈ 3 200 (kit entier) | 0 (16 matériaux unis partagés) | Géométrie low-poly, normales à plat, origine au niveau de l'eau, Y haut | `assets/environments/ocean/ocean_kit.glb` ; source `art_work/blender/ocean_env.blend` | Validé (rendu Godot + APK SM-A235F) |
| ENV-OCEAN-002 | Shader d'eau stylisé | Shader | Création originale | Œuvre originale | 2026-12-13 | .gdshader | — | 1 bruit procédural 256² | Non éclairé, 3 lectures de texture, sans transparence | `assets/environments/ocean/spatial_env_ocean_water.gdshader` | Validé (APK) |
| AUD-SFX-001..012 | Effets : boost, flare, dodge, refused, missile_alert, explosion, impact, destroyed, collect, reward, ui_click, ui_back | Audio | Synthèse originale (`art_work/audio_synth.py`, numpy, graine fixe) | Œuvre originale, aucun échantillon tiers | 2026-12-13 | WAV mono 22,05 kHz 16 bits | — | — | Normalisés, durées 0,1–1,8 s | `assets/audio/sfx/` | Fonctionnel validé (tests) ; **écoute sur appareil à faire** |
| AUD-LOOP-001..003 | Boucles : moteur, ambiance océan/vent | Audio | Synthèse originale | Idem | 2026-12-13 | WAV | — | — | Fondu enchaîné de boucle | `assets/audio/sfx/engine_loop.wav`, `assets/audio/ambience/ocean_wind_loop.wav` | Idem |
| AUD-MUS-001..002 | Musiques menu et gameplay (boucles 12–16 s) | Audio | Synthèse originale | Idem | 2026-12-13 | WAV | — | — | Boucles sans clic | `assets/audio/music/` | Idem — **qualité musicale provisoire** |

Notes : aucune livrée, logo ou marque réelle dans ces assets. Polyfork n'était pas connecté ; Rodin n'a pas été utilisé (non nécessaire pour l'océan).

| UI-SHD-02 | canvas_ui_screen_damage | Shader (liseré de dégâts) | Écrit (Claude Code) | Projet | 2026-12-13 | .gdshader | — | 0 | 1 quad, ~6 ALU/pixel | `assets/ui/canvas_ui_screen_damage.gdshader` | Validé (tests + SM-A235F) |
| ENV-CFG-01 | wind_ocean | Ressource (vent) | Écrit (Claude Code) | Projet | 2026-12-13 | .tres | — | — | — | `resources/environment/wind_ocean.tres` | Validé (tests) |
## Opérations de reconnaissance

| Élément | Source | Usage |
|---|---|---|
| Archipel au crépuscule | Illustration originale générée avec ImageGen, `assets/ui/archipel.png` | Menu, sans texte incorporé |
| Emblème de vol | Dessin vectoriel du projet, `assets/ui/flight_icon.svg` | Icône Godot et Android |
| Avion Falcon | `assets/recon/falcon.glb` • 684 triangles | Hangar et vol |
| Drone Sentinel | `assets/recon/sentinel.glb` • 184 triangles | Menaces |
| Observatoire | `assets/recon/observatory.glb` • 724 triangles | Superstructure destructible |
| Annexes | `assets/recon/outpost.glb` • 264 triangles | Socle côtier permanent |
| Pont et avions embarqués | `assets/recon/flight_deck.glb` • 920 triangles | Complément du porte-avions existant |

Les cinq GLB sont des créations procédurales du projet, sans texture tierce. Blender MCP a lancé le script source `art_work/blender/operations.py` en instance isolée. La scène est conservée dans `art_work/blender/operations.blend`.

## Méridien

- Cartographie et animation du briefing produites par les primitives de dessin Godot dans `scripts/ui/intel_desk.gd`. Les points reprennent OceanLayout.
- Palette nocturne et signatures infrarouges originales dans `scripts/environment/night_optics.gd` et `assets/environments/ocean/spatial_env_thermal.gdshader`. Les modèles existants sont réutilisés.
- Les PNG sont créés en jeu sur l’appareil et ne font pas partie des ressources distribuées.

## V2 : créations originales

- `assets/fleet/*.glb` : raptor, rafale, blackbird, corbeau, bouée, signal, hangar. Source procédurale `art_work/blender/v2_kit.py`. Ni logo ni cocarde.
- Sons et musiques V2 (`radio`, `signal`, `shutter`, `near_miss`, `exposed`, `detected`, `lock`, `medal`, `thunder`, `sonic`, `menu_v2`, `stealth_loop`, `danger_loop`) : synthèse par `art_work/audio_v2.py`.
- Shaders `assets/effects/spatial_fx_{radar_sheet,radar_wall,beam}.gdshader` : originaux.
- À vérifier avant une sortie commerciale : usage des noms F-16, F-22, Rafale et SR-71.
