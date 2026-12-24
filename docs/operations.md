# SKY DODGE • Reconnaissance aérienne

## Campagne Méridien

Dans le hangar, ouvrir **Campagne**. Les cinq dossiers suivent l’ordre Prisme, Sillage, Éclipse, Spectre, Minuit. La liste des missions déjà terminées sert de sauvegarde, y compris les réussites antérieures. Les anciens contrats restent accessibles séparément. Le bouton Hangar des résultats ramène au premier chapitre restant après un lancement de campagne.

Chaque briefing de 3,5 secondes montre la position initiale de la cible dans la variante de l’océan, le trajet aller et le retour. Le navire se déplace ensuite pendant le vol. Le décollage est possible immédiatement. Après réussite, sélectionner le dossier et **Rapport confidentiel** pour lire les conclusions et ouvrir la preuve associée.

La galerie du hangar relit le dernier PNG de chaque opération photo, y compris les anciennes prises. Les emplacements vides sont indiqués. Les fichiers restent locaux.

## Comment jouer

Depuis Missions & Hangar, choisir le contrat puis Jouer. En mission photo, toucher ZOOM ou appuyer sur Z pour passer de ×1 à ×2 puis ×4. Garder le point de pilotage dans le cercle blanc. Le viseur suit la cible pendant le zoom, le pilote doit encore corriger sa trajectoire. Toucher PHOTOGRAPHIER ou FRAPPER une fois le cadrage terminé, ou appuyer sur Espace. Rejoindre la zone de départ indiquée en turquoise dans un rayon horizontal de 165 m.

| Contrat | Portée | Cadrage continu | Délai | Particularité |
|---|---:|---:|---:|---|
| Prisme | 340 m | 0,8 s | 120 s | Photographier la station côtière et rapporter le cliché |
| Éclipse | 270 m | 1,25 s | 120 s | Détruire la superstructure. Avoir terminé Prisme réduit la durée de cadrage de 35 % |
| Sillage | 430 m | 3 s | 135 s | Suivre le porte-avions à l’aube. Zoom ×2 ou ×4 obligatoire |
| Spectre | 430 m | 3 s | 135 s | Photographier le porte-avions en infrarouge au zoom ×2 ou ×4 |
| Minuit | 270 m | 1,25 s | 120 s | Identifier puis neutraliser le relais de nuit avec le capteur IR |

En vol nocturne, toucher **Activer IR** ou appuyer sur I. Couper le capteur remet le cadrage à zéro. Le rendu thermique stylisé applique des signatures aux maillages des cibles et des escortes et change la palette du ciel et de l’océan. Il ne simule pas la température physique. Les deux chapitres nocturnes réutilisent les sites et les règles de vol existants. Le bonus de Prisme s’applique aussi à Minuit.

## Règles de discrétion

Le radar surveille un rayon de 560 m autour de la cible fixe, 640 m autour du navire. Sans boost sous 65 m, hors de portée ou derrière le relief de l’île principale, la jauge décroît. En zone exposée, l’interception commence après 7 s cumulées pour le radar et 6,5 s pour le navire. Le boost double le rythme et annule la protection du vol bas. Une interception déclenchée reste active jusqu’à la fin du vol. La frappe déclenche toujours une riposte. Ces valeurs de départ sont configurables dans les ressources de mission.

Le relief de l’île principale utilise un maillage triangulé et bloque aussi le cadrage. Les îlots secondaires et autres navires ne participent pas à cette occultation. Le modèle de détection est radial. La frappe est instantanée. La progression de Prisme suffit pour obtenir le bonus dans Éclipse, même si le PNG a été supprimé.

## Capture

Le script `scripts/missions/recon_photo.gd` utilise un SubViewport de 768 × 432 rendu une seule fois depuis le nez de l’appareil en direction du sujet, sans HUD. Le cliché peut donc différer légèrement du cadrage de la caméra de poursuite. Une miniature apparaît au débriefing. Après extraction réussie, le dernier cliché remplace le précédent dans `user://prisme.png`, `user://sillage.png` ou `user://spectre.png`. Les photos restent dans le stockage privé du jeu. Le mode sans affichage teste uniquement les règles de mission.

## Production et vérifications

Blender MCP a lancé Blender 5.2 en arrière-plan dans une instance séparée avec `art_work/blender/operations.py`. La source `operations.blend` et les cinq exports dans `assets/recon/` ont été conservés. La caméra, les modèles et les deux captures ont été vérifiés avec le moteur graphique sur ordinateur. Les captures de débriefing ont utilisé des positions imposées pour isoler le rendu.

Godot 4.7.2, 16 suites, 984 vérifications sans échec d’assertion dont 131 pour les opérations. Des ressources sont encore signalées à la fermeture de plusieurs suites. Les simulations à 60 Hz ont terminé Prisme en 21,77 s et Éclipse en 26,22 s. Sillage échoue en ligne droite et réussit en 37,4 s avec corrections du cap et de l’assiette. Spectre a été terminé en 37,4 s et Minuit en 26,07 s avec un pilote automatique et IR activé. Le test graphique séparé a confirmé la capture et la relecture du PNG thermique. Ces observations ne mesurent pas le taux de réussite humain.

## Prochains essais

- Sur Android, tester le zoom avec le joystick tenu, le retour sans détection et la capture à faible mémoire.
- Comparer les temps d’image avant, pendant et après le déclenchement puis mesurer la mémoire sur vingt relances. Vérifier les 30 FPS stables en conditions réelles.
- Évaluer le cadrage des débutants et la lisibilité des alertes. Étudier des embranchements de campagne.
