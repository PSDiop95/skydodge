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

## 2026-11-27 — Refonte vol libre 3D (APK debug, rendu 75 %, sans enregistrement)

Ajouts : 64 bouées en un MultiMesh, `ThreatIndicators` (un `Control`, dessin immédiat), anticipation sol-air, poursuite en vol libre. 45–85 draw calls.
Session de 80 s (`build/device_session.sh`) : **phase A 0–30 s sans aucune entrée adb**, puis phase B en boucle : virage serré 4 s (demi-tour), boost tenu 1,5 s, leurre, montée, esquive, descente, virage à gauche. Menaces actives en permanence. Captures prises dans une session distincte.

| Fenêtre | fps_avg | fps_min | frame_max |
|---|---|---|---|
| t=0–5 s (chargement) | 43,2 | 7,5 | 134,0 ms |
| t=5–35 s, phase A (sans entrée) | 44,4–46,2 | 23,7–31,2 (11,0 à t=20) | 42,2 / **91,1** ms |
| t=35–80 s, phase B (manœuvres) | 44,4–51,0 | 23,6–32,0 (12,8 à t=40) | 31,3–42,4 / **77,9** ms |

**Seconde session, APK final (après corrections de revue)**, même protocole :

| Fenêtre | fps_avg | fps_min | frame_max |
|---|---|---|---|
| t=5–35 s, phase A | 47,2–49,3 | 20,0–31,3 | 50,0 ms (t=17,01 s, 1 pipeline) |
| t=35–80 s, phase B | 44,1–55,8 | 30,5–40,0 (13,8 à t=40) | 72,6 ms (t=35,53 s, 1 pipeline) |

Moyenne 44–51 FPS (Phase 4 : 46–49) : la refonte ne dégrade pas la moyenne. Hors pics, fps_min ≥ 30 sauf des frames isolées à ~42 ms (≈ 24 FPS).

### Analyse du pic de 84,6 ms (Phase 4)

`PerfMonitor` journalise désormais chaque frame > 50 ms (ligne `SPIKE`) avec le nombre de pipelines de rendu compilés depuis la frame précédente (`Performance.PIPELINE_COMPILATIONS_*`).

| t | frame | pipelines compilés | contexte |
|---|---|---|---|
| 0,12–3,37 s | 65–134 ms | 9, 0, 3, 1, 0 | chargement de la scène, premières apparitions |
| 17,00 s | 91,1 ms | 1 | phase A, **aucune entrée adb** : première apparition d'un élément (menace, lanceur ou explosion) |
| 35,47 s | 77,9 ms | 1 | phase B : premier boost / leurre / esquive |

Reproductible : la seconde session donne les mêmes pics aux mêmes instants (t≈17 s et t≈35,5 s), chacun avec exactement 1 pipeline compilé.

Conclusion : **toutes les frames longues hors chargement coïncident avec la compilation d'un pipeline de shader au premier usage** d'un matériau ou d'une variante ; l'injection `adb input` est écartée (pic à t=17 s sans entrée). Le pic de 84,6 ms de la Phase 4 est de même nature (un nouveau matériau à la première utilisation des leurres, du boost ou d'une explosion). Correctif recommandé (Phase 8, non appliqué ici) : préchauffer les pipelines au chargement en affichant une frame chaque matériau d'effet (leurre, flamme de boost, explosion, lanceur, traînées) hors champ, puis mesurer à nouveau.

Les frames isolées à ~42 ms (déjà présentes en Phase 2) ne s'accompagnent d'aucune compilation et restent sous le seuil de journalisation : cause non identifiée (candidats : synchronisation verticale manquée à 60 Hz, pilote GPU) — profilage GPU en Phase 8.

## 2026-11-27 — Correctif missile air-air (APK debug, rendu 75 %, sans enregistrement)

`build/device_session.sh` (phase A 0-30 s sans entrée, phase B manœuvres, boost, leurres, esquive). Logcat : aucune erreur de script.

| Mesure | Valeur |
|---|---|
| FPS moyen par fenêtre de 5 s | 43,9 – 51,5 |
| FPS min hors pics | 23,8 – 32,1 |
| Draw calls | 39 – 85 |
| Pics > 50 ms | t = 0,1 / 3,2-3,3 / 12,0 / 35,5 s, tous avec compilation de pipelines (sauf la frame qui suit, même `process_ms`) |

Inchangé par rapport à la refonte vol libre : le guidage anticipé ne coûte rien de mesurable (un calcul de racine par menace et par frame). Pré-compilation des shaders toujours prévue en Phase 8.

## 2026-11-28 — Phase 5, mode Survie (APK debug, rendu 75 %, sans enregistrement)

Ajouts : `ThreatDirector`, `SurvivalSession`, HUD de score (3 `Label`, texte réécrit seulement au changement), écran de résultats (masqué en jeu). Mêmes pools (12 menaces, plafond 6 actives au niveau 5).

| Session | Fenêtres | fps_avg | fps_min | frame_max | draw calls |
|---|---|---|---|---|---|
| Parties courtes (niveau 1), aucune entrée puis manœuvres | t=5–65 s | 44,6–51,5 | 30,7–32,6 hors pics | 31–32 ms hors pics | 51–68 |
| Écran de résultats | 2 fenêtres | 44,6–47,0 | 31,6–32,1 | 31,7 ms | 16 |
| Partie longue jusqu'au niveau 5 (virage serré continu, 206 s) | 40 fenêtres | **39,8–47,1** | 29,2–36,0 (22,6–23,6 dans 3 fenêtres : frames isolées de 42–44 ms) | 34,2 ms (42–44 ms isolés) | 51–85 |

- Pics > 50 ms : chargement (t < 3,3 s) et première apparition de nouveaux éléments (t=14,0 s, 33,8 s), chacun avec **1 pipeline compilé** ; un pic à 58 ms sans compilation (t=22,1 s, cause non identifiée). Même nature qu'en Phase 4 : préchauffage des shaders prévu en Phase 8.
- Partie longue : la moyenne baisse de ~3 FPS entre le niveau 1 (44–47) et le niveau 5 (40–43), avec la hausse des draw calls (6 menaces actives, traînées, explosions). Mesurée après ~10 min d'utilisation continue de l'appareil (échauffement possible). La cible de 30 FPS reste tenue en moyenne et en minimum hors frames isolées.
