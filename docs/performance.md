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

## 2026-12-13 — Phase 7, océan + décors + audio (APK debug, SM-A235F, rendu 75 %)

Ajouts : shader d'eau non éclairé (plan 4000 m), 14 pièces de décor GLB (≈ 25 instances, 1 180 triangles de kit, aucun collider), 8 nuages, brouillard 0,0018, caméra far 1800 m, AudioManager (8 lecteurs d'effets + moteur + ambiance + 2 musiques).

Session : Survie rapide, manœuvres scriptées (virage, boost, leurre, esquive), 1 partie de 40,6 s (score 531, niveau 2). `build/shots/phase7/session.txt`.

| Mesure | Valeur |
|---|---|
| fps_avg par fenêtre de 5 s | 57,0 – 60,0 |
| fps_min hors pics | 30,0 – 52,3 |
| Draw calls | 25 – 80 |
| Pics | 83 ms (t=35 s), 133 ms (t=45 s, passage aux résultats) — chargements/compilation de pipelines, déjà connus |
| Erreurs script / logcat | aucune |

Constat : FPS moyen en hausse par rapport à la Phase 5 (≈ 50 → ≈ 59) : l'ancien matériau d'eau (PBR triplanaire) coûtait du fill-rate. **Non mesuré** : partie longue (> 3 min), mémoire (pas de suivi RAM disponible), charge audio sur appareil, densité maximale de décors.

## 2026-12-13 — Phase 7 (suite) : île principale, plateformes militaires, navires (APK debug, SM-A235F)

Ajouts : île principale (phare, arbres, cabanes, ponton), 2 plateformes militaires, 4 navires mobiles (porte-avions, 2 destroyers, patrouilleur) avec sillages translucides, bâtons de repère supprimés. Kit : 23 pièces, ≈ 3 200 triangles. Éclairage ajusté (soleil 1,0, ambiant 0,5), brouillard 0,001.

Session : 1 partie de 35,8 s (score 457, niveau 2), manœuvres scriptées. `build/shots/phase7/session2.txt`.

| Mesure | Valeur |
|---|---|
| fps_avg par fenêtre de 5 s | 57,5 – 59,9 |
| fps_min hors pics | 30,5 – 50,8 |
| Draw calls | 31 – 88 (59–88 en jeu ; contre 59–80 avant ajout) |
| Pics | 66 ms (t=20), 83 ms (t=30), 81 ms (t=40) : même nature que précédemment (pipelines compilés à la 1re apparition) |
| Erreurs logcat | aucune |

Non mesuré : partie longue, mémoire.

## 2026-12-13 — Phase 7, HUD/feedbacks + équilibrage (APK debug, SM-A235F)

Ajouts : calque plein écran `ScreenFeedback` (liseré de dégâts, traits de vitesse ; caché au repos, préchauffé au fondu d'entrée), bandeaux d'alerte et de niveau, fondu des résultats. Équilibrage : cônes et virages des menaces (voir `docs/balance.md`).

Mesure **partielle** : la liaison ADB a été coupée à répétition pendant la session (démon redémarré entre les commandes), seules les fenêtres t=5–10 s ont été journalisées.

| Fenêtre | fps_avg | fps_min | frame_max | draw calls |
|---|---|---|---|---|
| t=5 s (chargement inclus) | 54,7 | 7,6 | 130,9 ms | 71 |
| t=10 s | 52,7 – 54,3 | 15,3 – 17,1 | 58,5 – 65,2 ms | 60 – 73 |

Captures : `build/shots/phase7/p7c_*.png` (liseré, traits de boost, résultats). Partie complète et mesure longue **à refaire** une fois la liaison ADB stabilisée.

### Mesure complète du 2026-12-13 (APK debug, SM-A235F, 75 % de rendu, ciel/nuages/HUD retouchés)

Partie de 42,9 s (fin à t≈43 s, niveau 2, 5 menaces évitées), journal relu via `adb logcat -d` (le flux direct coupait à cause du démon ADB). Les lignes au-delà de t=43 s sont l'écran de résultats, hors jeu.

| Fenêtre de jeu | fps_avg | fps_min | frame_max | draw calls |
|---|---|---|---|---|
| t=5 (chargement, 1ʳᵉ menace) | 44,6 | 6,7 | 150 ms | 76 |
| t=10–30 | 56,5 – 59,6 | 26 – 40 | 25 – 38 ms | 60 – 79 |
| t=35 (impact/explosion) | 50,4 | 10,0 | 100 ms | 66 |
| t=40 | 40,5 | 30,3 | 33 ms | 90 |

Lecture : environ 58 fps en régime établi, aucune erreur dans le journal. Deux pics persistent : compilation des pipelines à la première menace (t≈3–5 s) et au premier impact (t≈35 s, ~100 ms) — préchauffage des shaders à traiter en Phase 8. Non mesurés : partie > 3 min, mémoire.

### 2026-12-13 — Effets réalistes, vent, crash (APK debug, SM-A235F)

Ajouts mesurés : explosions en 3 couches, écume au ras de l'eau, préchauffage des shaders, fumées qui s'élargissent et dérivent au vent, leurres scintillants, tourbillons d'aile, filets d'air, liseré de dégâts séparé (shader minimal).

**Session longue 1** (246 s, 8 parties enchaînées, `session6.txt`) : 58–60 fps de bout en bout, aucun avertissement ni erreur. Mémoire PSS 392 Mo → 390 Mo (stable). Le pic à la première menace (100–150 ms) a **disparu** grâce au préchauffage ; reste un pic au chargement (masqué par le fondu) et ~110 ms à l'affichage des résultats (sauvegarde). Les parties y finissent à ~21 s : le script de commandes piquait vers l'eau, désormais mortelle.

**Session 2** (150 s, sans piqué, `session7.txt`, parties de 49 et 67 s) : 58–60 fps en début de partie ; **42–52 fps en fin de partie** avec ~100 draw calls (menaces nombreuses, chacune en plusieurs meshes + traînée + repère). Avant ces ajouts : 40–45 fps au même moment → pas de régression, mais non résolu. Le liseré plein écran n'était pas la cause principale. Écran de résultats à 53–55 fps (60 auparavant), cause non identifiée.
→ Phase 8 : fusionner les meshes des menaces (1 draw call par menace), mesurer le coût CPU des traînées.

## Méridien — Spectre sur Samsung Galaxy A23

Godot 4.7.2 debug, Adreno 610, Vulkan Mobile, écran 2408 × 1080, échelle 3D 0,75. Les PNG restent à 768 × 432. Tests automatisés dans un paquet séparé. La copie de référence et la copie optimisée ont le même pilote. Seuls les scripts de capture, d’optique nocturne et du compteur FPS diffèrent dans le jeu. Voir [protocole](../tests/mobile/README.md) et [données par passage](spectre_android.csv).

Cinq passages par version dans chaque paire. Les FPS sont le nombre total de trames divisé par le temps réel cumulé. Le pic est la trame la plus lente d’un passage. Durée des fenêtres en secondes dans l’ordre du tableau — 2,8 / 0,4 / 4,6 / 0,7 / 1,4 / 0,9. L’initialisation est mesurée à part. La position est imposée pour l’extraction. Les coûts d’archivage incluent donc aussi le retour au centre, les récompenses et la transition de résultats.

### Sans sondage mémoire pendant le vol

Version optimisée testée en premier, puis référence. C’est le protocole privilégié pour le temps d’image.

| Phase | FPS avant → après | Médiane des pics en ms | Maximum en ms |
|---|---:|---:|---:|
| Nuit | 59,5 → 59,5 | 18,3 → 18,1 | 60,5 → 64,4 |
| Activation IR | 52,9 → 59,8 | 17,9 → 18,4 | 100,2 → 19,4 |
| IR et zoom | 59,6 → 59,7 | 18,4 → 18,7 | 61,7 → 59,3 |
| Déclenchement photo | 55,6 → 57,9 | 51,8 → 29,3 | 82,0 → 32,3 |
| Retour | 59,9 → 59,9 | 18,1 → 18,0 | 19,9 → 18,4 |
| Archive et résultats | 45,2 → 57,7 | 156,8 → 36,5 | 162,4 → 40,5 |

### Avec relevés de mémoire pendant le vol

Référence puis version optimisée. Le dernier échantillon PSS passe de 409,6 à 398,1 Mio. La température de batterie évolue de 29,3 à 30,1 °C entre le début et la fin de cette paire. Les sondages et les caches peuvent affecter les mesures. Il ne s’agit pas d’un test de fuite de longue durée.

| Phase | FPS avant → après | Médiane des pics en ms | Maximum en ms |
|---|---:|---:|---:|
| Nuit | 59,5 → 58,1 | 18,3 → 56,3 | 44,5 → 62,4 |
| Activation IR | 57,0 → 59,8 | 17,9 → 18,2 | 87,9 → 18,3 |
| IR et zoom | 59,1 → 59,0 | 60,9 → 61,4 | 68,0 → 68,5 |
| Déclenchement photo | 55,9 → 57,6 | 52,7 → 32,4 | 75,3 → 36,8 |
| Retour | 59,4 → 59,8 | 18,8 → 17,9 | 54,1 → 19,0 |
| Archive et résultats | 43,9 → 54,1 | 155,1 → 34,6 | 162,0 → 42,2 |

### Interprétation

Le shader IR est préparé sous le fondu initial. Le transfert GPU est asynchrone sur les textures RGBA8 compatibles et conserve la lecture standard en secours. La compression PNG est anticipée sur un travailleur pendant le retour. Le fichier est écrit uniquement après extraction. Le texte du compteur est actualisé lorsque la valeur change.

Les gains les plus nets portent sur les pics du déclenchement et du débriefing. Le vol de nuit reste proche de 60 FPS en moyenne sans sondage, avec des pointes ponctuelles au-dessus de 33,3 ms. Le préchauffage déplace du travail au lancement, dont une trame de plus de 1,3 s dans le banc optimisé. Les fenêtres ne mesurent pas une partie prolongée sous forte charge de menaces. Les deux versions ont réussi chaque archivage. Le PNG thermique optimisé a été relu depuis le téléphone.

## Endurance nocturne du 23 décembre 2026

Samsung SM-A235F, Adreno 610, Godot 4.7.2 debug Vulkan Mobile. Le banc Android isolé alterne cinq Spectre et cinq Minuit, avec rapprochement et extraction imposés. Chaque groupe de cinq comporte un chargement depuis le hangar et quatre reprises. Le protocole figure dans [tests/mobile](../tests/mobile/README.md). Les durées sont mesurées entre signaux de trame Godot. Les maxima de chargement indiquent la pire interruption observée dans cette fenêtre, sans mesurer le temps jusqu’à la prise de contrôle. Une seule installation à froid par variante limite la précision de la comparaison.

- [Référence](long0-android.csv) sur dix missions en 161,7 s. Le vol atteint 58,10 FPS. Le maximum atteint 3 472,54 ms au premier chargement et 88,05 ms à la bascule IR.
- [Endurance](long1-android.csv) avec cache de ressources, écran de transition, hangar allégé et préchauffage par copies des maillages. Les 60 missions ont abouti en 936,2 s avec 30 photos sauvegardées et 30 frappes. Sur 42 730 trames en vol, 147 dépassent 33,33 ms et trois dépassent 50 ms, toutes à la première activation IR. Moyennes de 59,19 FPS en vol, 59,80 de nuit, 59,62 en IR et 57,81 pendant la photo. Premier chargement à 2 694 ms, bascule IR à 92,77 ms. Les dix premières missions atteignent 59,20 FPS et les dix dernières 59,27 FPS. La mémoire statique Godot au retour au hangar passe de 65 381 à 65 501 Kio. PSS finale de 379 959 Kio et batterie à 33,8 °C. Ce relevé ponctuel ne suffit pas à exclure une fuite native.
- [Essai avec précompilation à l’export](long2-android.csv) sur dix missions. Pic de chargement de 2 705 ms et bascule IR à 89,79 ms. Option écartée en raison du faible gain et des 1,6 Mo supplémentaires.
- [Version retenue](long3-android.csv) sur dix missions en 161,05 s. La vue thermique réelle est préparée sous le cache de transition puis restaurée avant affichage. Les dix missions ont réussi. Le vol passe de 58,10 à 59,51 FPS et de 68 à 8 trames au-dessus de 33,33 ms. Les deux interruptions au-dessus de 50 ms en vol surviennent au début de la première mission (maximum 88,38 ms). Les dix bascules IR restent sous 18,76 ms et le vol IR atteint 59,74 FPS. Pic du premier chargement à 2 819 ms, second à 200 ms. La première entrée au hangar passe de 519 à 427 ms. Le pic au menu initial augmente de 109 à 315 ms et celui des cinq photos de 33 à 46 ms. PSS finale de 403 764 Kio contre 384 948 Kio en référence. Batterie à 34,2 °C. Refaire une série longue sur cette dernière variante avant de conclure sur la mémoire.

Les 16 suites totalisent 985 vérifications réussies et 105 scripts chargés. Le jeu standard skydodge_endurance.apk a été contrôlé, installé en mise à jour et lancé à froid. Le banc isolé a été désinstallé.

## Chargement et cliché, contrôle prolongé sur Galaxy A23

La création des nœuds précède désormais leur entrée dans la scène d’une trame. Le rendu initial précède le préchauffage des menaces. Le zoom prépare une caméra et un tampon de 768 × 432 désactivé entre les clichés. Le tampon appartient à la mission et est réutilisé sur les reprises. Sans zoom, la préparation se fait à la demande.

### Série instrumentée

[Mesures mémoire](long4-memory.csv) et [trames brutes de la série incomplète](long4-incomplete.csv). Dans les mesures mémoire, time est le dernier horodatage connu du banc en ms avant dumpsys. Les numéros de passage commencent à zéro. Sur 936,08 s et 60 tentatives, 30 photos enregistrées et 29 frappes confirmées. Le passage 49 a fini sans résultat de mission. La vérification automatique a rejeté la série. Le pilote à délai fixe n’attendait pas la confirmation du verrouillage et a tenté un retour prématuré au hangar. La cause précise de cette frappe manquée reste indéterminée.

Les 42 relevés dumpsys meminfo donnent des médianes PSS par dix tentatives de 380,76 / 379,99 / 375,38 / 372,38 / 371,13 / 375,08 Mio. PSS au dernier retour de 369 562 Kio et RSS de 426 572 Kio. La mémoire statique Godot au hangar passe de 65 374 à 65 529 Kio. Aucune croissance continue détectée dans cette fenêtre. Les phases échantillonnées varient et la PSS inclut des pages partagées. La batterie termine à 32,7 °C. Les sondages sont susceptibles de perturber le rythme des images (31 trames de plus de 50 ms en vol). Le pic de la fenêtre photo atteint 37,02 ms.

### Contrôle sans sondages mémoire en vol

[60 missions vérifiées](long6-android.csv) en 936,35 s après réinstallation du banc. Le pilote attend le verrouillage jusqu’à 750 ms supplémentaires et s’arrête si le résultat manque. Les 30 clichés et les 30 frappes ont été confirmés. Sur 42 845 trames en vol à 59,35 FPS, 208 dépassent 33,33 ms dont 178 dans les dix premières missions. Une seule dépasse 50 ms (58,55 ms). Les mesures répétées de mémoire peuvent expliquer une partie des pics de la première série. Les différences entre lancements empêchent d’en attribuer la totalité au sondage.

Le pic du premier chargement atteint 2 721,58 ms contre 2 483,22 ms avec sondages et 2 818,53 ms précédemment. Le second atteint 179,71 ms. Le briefing présente encore un pic de 300,51 ms. Les 30 fenêtres photo atteignent 57,34 FPS et un maximum de 35,04 ms contre 45,96 ms sur cinq photos auparavant. Nuit à 59,45 FPS et IR à 59,48 FPS. La bascule IR culmine à 34,82 ms contre 18,75 ms sur la série précédente, plus courte.

Mémoire statique au hangar de 65 380 à 65 495 Kio. PSS finale de 344 470 Kio, RSS de 292 188 Kio et Swap PSS de 107 752 Kio. Le recours à la mémoire d’échange empêche d’interpréter la baisse de RSS comme une économie garantie. Batterie à 33,6 °C. Mesure réalisée sur une succession de missions courtes, sans validation de la charge maximale en survie.

## V2 espionnage, 24 décembre 2026

Samsung SM-A235F, banc `python tests/mobile/prepare.py --v2` (paquet isolé, fenêtres de 6 s en vol, une série par variante). Relevés bruts : [avant](v2-avant-android.txt), interrompu avant Ombre, et [après](v2-apres-android.txt).

| Fenêtre | Avant (FPS) | Après (FPS) | p95 après (ms) |
|---|---|---|---|
| Hangar | 18,3 | 52,2 | 33,7 |
| Survie | 56,9 | 57,5 | 19,9 |
| Prisme | 41,8 | 49,4 | 34,3 |
| Sillage | 44,9 | 54,2 | 32,7 |
| Éclipse | 39,2 | 39,7 | 35,4 |
| Murmure | 47,7 | 51,4 | 33,4 |
| Ombre | non mesuré | 56,0 | 29,0 |
| Spectre | non mesuré | 45,2 | 34,9 |
| Minuit | non mesuré | 36,7 | 38,2 |
| Zénith | non mesuré | 42,4 | 35,1 |

Corrections : décor du hangar éclairé par sommet, lumière ponctuelle et reflets du ciel retirés ; balayage radar calculé par sommet. L'objectif de 60 FPS n'est PAS atteint dans les opérations. Coûts isolés sur Prisme (40,6 FPS) : sans océan 58,0, sans radar 50,5, sans nappes 46,2. Une seule série courte par variante : écarts de quelques FPS non significatifs.

### Seconde passe, même jour

[Relevé final](v2-final-android.txt), même banc et même appareil, une série de 6 s par chapitre.

| Vol | Première passe (FPS) | Final (FPS) | p95 final (ms) |
|---|---|---|---|
| Survie | 57,5 | 58,4 | 18,5 |
| Prisme | 49,4 | 59,0 | 17,6 |
| Sillage | 54,2 | 58,9 | 17,7 |
| Éclipse | 39,7 | 59,0 | 17,6 |
| Murmure | 51,4 | 59,2 | 17,7 |
| Ombre | 56,0 | 57,9 | 20,4 |
| Spectre | 45,2 | 56,5 | 19,3 |
| Minuit | 36,7 | 58,9 | 17,7 |
| Zénith | 42,4 | 58,2 | 18,9 |

Nappes radar réduites à leurs lignes (alpha par sommet), rideaux raccourcis, mipmaps sur le bruit de l'océan, échelle 3D de 0,65 au lieu de 0,75 en opération sur mobile. Restent trois images au-delà de 50 ms sur Spectre (maximum 108,5 ms, activation IR probable) et le hangar à 52,9 FPS. Pas de série longue : chauffe et mémoire prolongée non mesurées sur la V2.
