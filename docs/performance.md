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
