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
