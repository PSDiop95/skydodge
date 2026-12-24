# Banc Android de Spectre

Depuis la racine du dépôt, lancer `python tests/mobile/prepare.py` dans un dossier de travail dont `build/phone` est neuf ou issu du même arbre. Cette copie de travail remplace le menu de démarrage par le pilote de mesure et change le paquet en `com.skydodge.bench`. La scène de vol, les récompenses et les captures s’exécutent normalement dans le stockage privé de cette copie. Ne pas livrer cette application à la place du jeu.

1. Importer avec `Godot --headless --path build/phone --import` puis exporter avec `Godot --headless --path build/phone --export-debug Android <chemin_absolu.apk>`. Conserver cette version hors de `build/android`.
2. Installer avec `adb install --no-incremental -r <chemin_absolu.apk>`. Lancer chaque série avec un processus neuf et l’écran déverrouillé. Utiliser `adb shell am start -W -n com.skydodge.bench/com.godot.game.GodotAppLauncher`.
3. Après environ 68 s, récupérer le journal avec `adb logcat --pid=<pid> -d -v raw -s godot:V` dans `build/<tag>-device.txt`. Obtenir le PID par `adb shell pidof com.skydodge.bench`. Si souhaité, relever les lignes TOTAL PSS de `adb shell dumpsys meminfo com.skydodge.bench` dans `build/<tag>-mem.txt`. Les sondages eux-mêmes peuvent ralentir l’application.
4. Lancer `python tests/mobile/analyse.py <tag>`. Chaque ligne RECON donne le numéro de passage, la phase, le nombre d’images, la durée, le 95e percentile et le maximum en microsecondes, les appels de dessin moyens et la mémoire statique Godot en Kio. Le dernier champ ne mesure pas la mémoire PSS du processus.

Les étapes sont chronométrées avec l’horloge monotone entre deux signaux de trame du moteur. Ne pas activer le pas fixe. Les FPS ne sont pas des mesures de présentation SurfaceFlinger. Le vol est réel pendant l’approche. Le pilote de test impose les positions initiale et finale pour isoler les coûts de l’extraction. La phase archive inclut les récompenses et la transition vers le débriefing.

## Endurance nocturne

Exécuter `python tests/mobile/prepare.py --soak 60` pour environ 16 minutes ou remplacer 60 par 10 pour une comparaison courte. Le banc conserve le menu et ajoute un pilote automatique en autoload dans la copie uniquement. Pour inclure les shaders précompilés, importer en mode headless puis exporter avec `Godot --path build/phone --export-debug Android <chemin_absolu.apk>` sur une machine avec GPU. Vérifier la fin de baking_shaders dans le journal.

Suivre les étapes d’installation et de collecte ci-dessus jusqu’à SOAK_DONE. Exécuter `python tests/mobile/endurance.py <tag> 60` avec le nombre de missions demandé. Le CSV est écrit dans docs après contrôle des résultats. Chaque bloc de dix comprend cinq photos Spectre et cinq frappes Minuit. Le booléen SOAK_RESULT indique la sauvegarde photo et doit donc être faux pour Minuit. Les phases night, switch, infra, photo, strike et return constituent le vol. Les pics sont les plus longs intervalles entre trames, le p95 affiché est la médiane des p95 par fenêtre. La phase load inclut la transition et les premières trames en mission. Son maximum ne donne pas le délai exact avant prise de contrôle.

## Banc de la V2

Exécuter `python tests/mobile/prepare.py --v2`, puis importer, exporter et installer comme ci-dessus. Le banc parcourt le hangar, la survie et les huit chapitres en environ une minute et demie, puis écrit une ligne V2BENCH par fenêtre dans le journal, jusqu’à V2BENCH_DONE. Les fenêtres « _vol » amènent l’avion à 520 m de la cible, au-dessus du plafond radar, pour cumuler rideaux radar, projecteurs, météo et riposte.
