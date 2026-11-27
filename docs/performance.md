# SKY DODGE — Mesures de performance

Appareil de référence : Samsung SM-A235F (Galaxy A23), Adreno 610, Android 14, 2408×1080.
Mesure : `PerfMonitor` journalise toutes les 5 s (`adb logcat -s godot:*`, lignes `PERF`).
`fps_min` = 1 / pire frame de la fenêtre de 5 s.

## 2026-11-27 — Phase 2, scène `flight_test.tscn` (APK debug)

Contenu : F-16 provisoire, océan 1 plan, 16 repères, ciel procédural, brouillard, 1 lumière directionnelle sans ombre, ~53 draw calls.

| Configuration | fps_avg (t=10–30 s) | fps_min | Remarque |
|---|---|---|---|
| Rendu 3D 100 % | 32,8 – 33,2 | 25,5 – 30,0 | Limité par le GPU (fill rate), sans marge |
| Rendu 3D 75 % (retenu) | 50,2 – 51,9 | 23,6 – 30,2 | Joystick sollicité en continu |

La fenêtre t=0–5 s inclut le boot et le changement de scène (pic à ~137 ms) : exclue.

Constats :
- La cible de 30 FPS est atteinte en moyenne ; des pics isolés à ~42 ms (≈ 24 FPS) subsistent. Cause non identifiée (APK debug, pas de profilage GPU encore).
- Prochaines pistes si nécessaire : ciel statique au lieu du ciel procédural, suppression du brouillard, profilage en build release (Phase 8).

## 2026-11-27 — Phase 3, `flight_test.tscn` avec menaces (APK debug, rendu 75 %)

Ajouts : 12 menaces poolées (≤ 6 actives), traînées MultiMesh, 8 explosions poolées, jauge. 54–73 draw calls.

| Fenêtre | fps_avg | fps_min | Remarque |
|---|---|---|---|
| t=10–15 s | 45,1–45,3 | 30,5 | pendant `screenrecord` (charge supplémentaire) |
| t=20–45 s | 49,8–52,0 | 23,9–31,9 | menaces actives, impacts, destruction |

Cible de 30 FPS tenue en moyenne ; un pic isolé à 41,8 ms (≈ 24 FPS), déjà observé en Phase 2.

## 2026-11-27 — Phase 3, après corrections de lisibilité (sans enregistrement d'écran)

12 marqueurs ajoutés (quads non éclairés, matériaux partagés). 56–76 draw calls.

| Fenêtre | fps_avg | fps_min |
|---|---|---|
| t=30–65 s | 49,5–50,8 | 31,0–33,2 |
| t=70 s | 50,1 | 23,6 (pic isolé 42 ms) |

Le pic isolé à ~42 ms persiste (déjà présent en Phase 2, sans menaces) : à profiler en Phase 8.

## 2026-11-27 — Phase 4, systèmes de survie (APK debug, rendu 75 %, sans enregistrement)

Ajouts : 4 leurres poolés (sphère additive + traînée MultiMesh), 4 `AudioStreamPlayer` (sons générés au démarrage), FOV variable, HUD redessiné seulement si besoin. 58–88 draw calls.
Session de 75 s : boost tenu 1,5 s, leurre, joystick, esquive, en boucle (`adb input`), menaces actives.

| Fenêtre | fps_avg | fps_min | frame_max |
|---|---|---|---|
| t=10–25 s | 46,8–47,4 | 23,2–31,6 | 43,2 ms |
| t=30 s | 46,1 | 11,8 | **84,6 ms** (pic isolé) |
| t=35–75 s | 46,4–49,3 | 23,8–32,3 | 42,0 ms |

- Moyenne 46–49 FPS contre 49,5–50,8 en Phase 3 (−2 à −3 FPS, mécaniques sollicitées en continu). Cible de 30 FPS tenue en moyenne.
- **Nouveau pic isolé à 84,6 ms**, cause non identifiée (candidats : première compilation d'un pipeline, ramasse-miettes, appels `adb input`). Le pic ~42 ms connu persiste. À profiler en Phase 8.
