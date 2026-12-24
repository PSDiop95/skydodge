# SKY DODGE
## GAME DESIGN DOCUMENT — GDD V1.2

**Statut :** Référence de conception révisée — pipeline de production des assets actualisé  
**Genre :** Arcade / Survival / Aerial Dodge  
**Moteur :** Godot 4.x  
**Plateformes :** Android en priorité, iOS ensuite  
**Caméra :** Troisième personne  
**Direction artistique :** 3D low-poly stylisée  
**Développement :** Solo  
**Assets :** Polyfork + Hyper3D Rodin MCP + Blender  
**Multijoueur :** Hors périmètre initial
**Révision 2026-11-27 :** pilotage en vol libre 3D à 360° (décision validée, remplace le couloir à avancement fixe) — §3.2, §3.3, §3.5, §4, §5, §17

---

# 1. VISION DU JEU

SKY DODGE est un jeu mobile arcade de survie aérienne dans lequel le joueur pilote des avions de chasse connus à travers des espaces aériens hostiles.

Le joueur doit éviter des missiles air-air, des missiles sol-air, des drones kamikazes, des drones intercepteurs et des systèmes de défense fictifs.

La progression repose sur :
- La survie.
- Les missions.
- La collection internationale d'avions.
- Les améliorations.
- La collecte de matériaux.
- Le déblocage de nouvelles zones.
- Les records et défis.

**Promesse :** piloter des avions de chasse emblématiques et survivre dans les espaces aériens les plus dangereux.

# 2. UNIVERS

L'univers est contemporain et fictif.

Le jeu présente des appareils issus de quatre grandes familles géographiques :

1. Américaine.
2. Russe.
3. Européenne.
4. Asiatique.

Les avions sont inspirés de modèles historiques et contemporains réels.

Les missions et factions restent fictives. Le jeu ne représente pas un conflit géopolitique réel.

# 3. GAMEPLAY

## 3.1 Boucle principale

1. Choisir un avion.
2. Sélectionner un mode.
3. Entrer dans l'espace aérien.
4. Éviter les menaces.
5. Collecter des ressources.
6. Survivre ou terminer la mission.
7. Recevoir les récompenses.
8. Améliorer son avion.
9. Débloquer de nouveaux appareils.

## 3.2 Pilotage

Pilotage arcade simplifié, en **vol libre 3D à 360°** : l'avion peut virer, faire demi-tour, monter et descendre dans toutes les directions. Ce n'est pas un simulateur.

- Avancement automatique, toujours selon l'axe avant de l'avion : 40 m/s minimum, pas de frein.
- Joystick (mode arcade) : gauche/droite = virer, haut = monter, bas = descendre.
- Au relâchement du joystick, retour progressif à l'horizontale, qui ne bloque jamais une manœuvre volontaire.
- Inclinaison (roulis) réelle dans les virages.
- Option de commandes inversées prévue (haut = descendre).
- Boost, esquive et leurres suivent l'orientation de l'avion.

Les commandes sont conçues pour le tactile.

## 3.3 Caméra

Vue troisième personne, arrière de l'avion, légèrement surélevée, qui suit sa trajectoire dans toutes les directions (virages, demi-tours, montées, descentes) à distance constante.

Caméra fluide avec :
- Suivi dynamique.
- Inclinaison en virage.
- Zoom pendant le boost.
- Secousse légère pendant les explosions.

## 3.4 Survie

L'avion possède une jauge de résistance.

États :
- Normal.
- Endommagé.
- Détruit.

Les impacts sont signalés visuellement et par le HUD.

## 3.5 Zone de vol

- Rayon maximal de 1 500 m : à l'approche de la limite, l'avion est ramené par un virage progressif (ni mur, ni téléportation).
- Plafond d'altitude configurable (400 m pour le prototype), approché par une poussée progressive vers le bas.
- L'eau est la limite basse : la toucher inflige des dégâts (20 par contact, répétés chaque seconde de contact). Aucune remontée assistée : c'est au joueur de reprendre de l'altitude.
- Des repères visuels sur l'eau rendent la vitesse et les virages perceptibles (provisoires jusqu'au décor définitif).

# 4. MENACES

| Menace | Fonction |
|---|---|
| Missile air-air | Poursuite du joueur |
| Missile sol-air | Attaque depuis le sol |
| Drone kamikaze | Interception et collision |
| Drone intercepteur | Poursuite rapide |
| Barrage multiple | Pression collective |
| Tourelle antiaérienne | Zone de danger |

Les appareils et systèmes ennemis sont fictifs ou stylisés.

Les attaques doivent être lisibles et évitables.

En vol libre, les menaces apparaissent par rapport à l'orientation du joueur et le poursuivent même après un changement complet de cap. Leur rotation reste limitée et imparfaite : un virage serré peut leur faire perdre le verrouillage. Les missiles sol-air et air-air anticipent la trajectoire du joueur (un avion qui vole droit est touché) ; le drone kamikaze le poursuit directement, plus lent mais plus agile : monter ou descendre franchement le distance.

Les menaces hors écran sont signalées au bord de l'écran par un indicateur propre à chaque catégorie, masqué dès que la menace est visible.

# 5. MÉCANIQUES D'ESQUIVE

## 5.1 Leurres
Détournent certaines menaces. Stock limité et recharge.

## 5.2 Boost
Accélération temporaire avec consommation d'énergie, selon l'axe avant de l'avion (×1,6, soit 64 m/s) ; maniabilité accrue (×1,25) pendant le boost.

## 5.3 Esquive
Manœuvre rapide avec temps de recharge, selon les axes de l'avion (droite/gauche, haut/bas de sa trajectoire).

## 5.4 Résistance
Dégâts progressifs et destruction de l'appareil.

# 6. MODES DE JEU

- Survie infinie.
- Missions.
- Défis.

Le MVP comprend le mode survie et trois missions.

## 6.1 Mode Survie (validé le 2026-11-28)

Partie sans fin : le joueur vole librement et survit le plus longtemps possible. La partie se termine à la destruction de l'avion ; l'écran de résultats affiche le score, le temps de survie, la distance parcourue et le niveau de difficulté atteint, avec les boutons HANGAR et REJOUER (Phase 6 : le hangar existe ; REJOUER conserve la mission choisie).

Score :

| Source | Points |
|---|---|
| Survie | 10 par seconde |
| Menace évitée (disparue sans toucher l'avion) | +25 |
| Esquive réussie (menace passée dans la fenêtre de protection) | +15, à la place des +25 pour cette menace |
| Impact | aucun bonus ni retrait |
| Distance | affichée seulement |

Chaque apparition d'une menace ne rapporte qu'un seul bonus. Le score est figé dès la destruction.

Difficulté progressive (intervalles entre apparitions d'un même type, interpolés entre paliers ; plafond au niveau 5) :

| Niveau | Début | Air-air | Sol-air | Drone | Menaces actives max |
|---|---|---|---|---|---|
| 1 | 0 s | 8 s | — | 7 s | 2 |
| 2 | 30 s | 7 s | 12 s | 6 s | 3 |
| 3 | 60 s | 6 s | 10 s | 5 s | 4 |
| 4 | 100 s | 5,5 s | 9 s | 4,5 s | 5 |
| 5 | 150 s | 5 s | 8 s | 4 s | 6 |

Équité des apparitions : au moins 1,5 s entre deux apparitions, jamais à moins de 40 m d'une menace active, pas de missile sol-air au-dessus de 250 m d'altitude, distances d'apparition inchangées (260 à 300 m devant le joueur).

# 7. CATALOGUE INTERNATIONAL DES AVIONS

## 7.1 Principes

SKY DODGE utilise des avions de chasse connus provenant de quatre grandes origines.

Chaque appareil possède :
- Un modèle 3D distinct.
- Une silhouette reconnaissable.
- Une classe de jeu.
- Des statistiques.
- Une rareté.
- Un prix ou une condition de déblocage.
- Des modules d'amélioration.
- Des variantes cosmétiques.

Les caractéristiques de jeu sont fictives et équilibrées pour le gameplay arcade. Elles ne constituent pas des données techniques réelles.

## 7.2 Flotte américaine

| Avion | Classe | Spécialité |
|---|---|---|
| F-16 Fighting Falcon | Léger | Maniabilité |
| F-15 Eagle | Lourd | Résistance |
| F/A-18 Super Hornet | Polyvalent | Équilibre |
| F-22 Raptor | Supériorité aérienne | Esquive |
| F-35 Lightning II | Furtif | Détection |
| A-10 Thunderbolt II | Attaque | Protection |

## 7.3 Flotte russe

| Avion | Classe | Spécialité |
|---|---|---|
| MiG-29 Fulcrum | Léger | Agilité |
| MiG-31 Foxhound | Intercepteur | Vitesse |
| Su-27 Flanker | Polyvalent | Équilibre |
| Su-30 Flanker | Multirôle | Résistance |
| Su-35 Flanker-E | Supériorité aérienne | Maniabilité |
| Su-57 Felon | Furtif | Technologie avancée |

## 7.4 Flotte européenne

| Avion | Origine | Classe |
|---|---|---|
| Mirage 2000 | France | Intercepteur |
| Rafale | France | Multirôle |
| Eurofighter Typhoon | Consortium européen | Supériorité aérienne |
| JAS 39 Gripen | Suède | Léger |
| Panavia Tornado | Consortium européen | Attaque |
| Mirage F1 | France | Intercepteur |

## 7.5 Flotte asiatique

| Avion | Origine | Classe |
|---|---|---|
| J-10 | Chine | Multirôle |
| J-16 | Chine | Lourd |
| J-20 | Chine | Furtif |
| J-35 | Chine | Furtif embarqué |
| Mitsubishi F-2 | Japon | Multirôle |
| HAL Tejas | Inde | Léger |
| KF-21 Boramae | Corée du Sud | Multirôle |
| JF-17 Thunder | Pakistan / Chine | Léger |

## 7.6 Flotte de lancement

Le premier catalogue comprend 12 appareils prioritaires :

| Origine | Avion |
|---|---|
| USA | F-16 |
| USA | F-22 |
| USA | F-35 |
| Russie | MiG-29 |
| Russie | Su-35 |
| Russie | Su-57 |
| Europe | Mirage 2000 |
| Europe | Rafale |
| Europe | Eurofighter Typhoon |
| Asie | J-10 |
| Asie | J-20 |
| Asie | KF-21 |

Le F-16 est l'avion de départ.

Les onze autres sont débloqués progressivement.

## 7.7 Classes de jeu

| Classe | Avantages |
|---|---|
| Léger | Maniabilité |
| Intercepteur | Vitesse |
| Polyvalent | Équilibre |
| Lourd | Résistance |
| Furtif | Bonus d'évitement fictif |
| Attaque | Protection et endurance |

## 7.8 Statistiques

Chaque appareil possède six statistiques normalisées sur 100 :

- Vitesse.
- Accélération.
- Maniabilité.
- Résistance.
- Capacité de leurres.
- Durée de boost.

Aucun avion ne doit dominer toutes les catégories.

Les statistiques initiales seront des hypothèses de game design et devront être équilibrées par des tests.

## 7.9 Rareté

- Commun.
- Rare.
- Épique.
- Légendaire.
- Mythique.

La rareté n'est pas directement synonyme de puissance.

# 8. MODÈLES 3D DES AVIONS

Chaque modèle doit être reconnaissable tout en restant low-poly.

Éléments :
- Fuselage.
- Ailes.
- Empennage.
- Verrière.
- Tuyères.
- Entrées d'air.
- Train d'atterrissage.
- Gouvernes animables.
- Points d'émission des effets.

Les modèles du catalogue doivent être visuellement différenciés.

Pas de simple changement de couleur d'un même modèle pour représenter deux avions différents.

# 9. COLLECTION ET DÉBLOCAGE

Les avions peuvent être obtenus par :
- Crédits.
- Plans.
- Fragments.
- Missions.
- Progression.
- Événements.

Chaque famille possède une section dans le hangar :
- American Fleet.
- Russian Fleet.
- European Fleet.
- Asian Fleet.

Les appareils essentiels doivent être accessibles gratuitement.

# 10. AMÉLIORATIONS

Six composants :

| Composant | Effet |
|---|---|
| Moteur | Vitesse |
| Ailes | Maniabilité |
| Blindage | Résistance |
| Radar | Anticipation |
| Leurres | Défense |
| Réservoir | Boost |

Chaque composant possède dix niveaux pour la version initiale.

# 11. MATÉRIAUX

| Matériau | Utilisation |
|---|---|
| Alliage | Blindage |
| Turbine | Moteur |
| Carbone composite | Ailes |
| Circuits | Radar |
| Cellules de leurres | Défense |
| Énergie | Boost |
| Plans | Déblocage |

Les matériaux sont obtenus en jouant, en terminant les missions et en relevant les défis.

# 12. ÉCONOMIE

Monnaies :
- Crédits.
- Cristaux.
- Matériaux.
- Plans.

Récompenses indicatives :
- Partie courte : 50 crédits.
- Partie moyenne : 100 crédits.
- Partie longue : 150 à 250 crédits.
- Mission normale : 150 crédits.
- Mission difficile : 300 crédits.

Les valeurs seront équilibrées après simulation.

# 13. ENVIRONNEMENTS

Carte 1 : Océan.

Carte 2 : Désert.

Carte 3 : Montagnes.

Carte 4 : Zone industrielle.

Les cartes sont produites progressivement avec Polyfork et Rodin.

# 14. DIRECTION ARTISTIQUE

- 3D low-poly.
- Stylisation arcade.
- Géométrie lisible.
- Couleurs saturées.
- Matériaux simples.
- Toon shading léger.
- Éclairage dynamique maîtrisé.
- Effets visuels optimisés.

Les avions réels sont représentés dans une interprétation artistique cohérente avec le reste du jeu.

# 15. PIPELINE ASSETS

## 15.1 Polyfork

Bibliothèque prioritaire pour rechercher des assets existants et exploitables :

- Terrains et îles.
- Montagnes et formations rocheuses.
- Bâtiments et structures.
- Décors et objets secondaires.
- Éléments modulaires.

**Règle :** rechercher dans Polyfork avant de produire un asset équivalent avec Three.js ou Rodin. Vérifier la qualité, le format, la compatibilité et la licence de chaque asset retenu.

## 15.2 Three.js + Claude Code

Three.js est un outil de création, de génération procédurale et de prévisualisation 3D. Claude Code peut développer les scripts et outils nécessaires à cette production.

Usages recommandés :

- Terrains et environnements procéduraux.
- Îles, reliefs et éléments de paysage.
- Obstacles et structures fictives.
- Décors modulaires et variantes d'environnement.
- Outils de placement, d'assemblage et de prévisualisation.

Les scènes et modèles destinés au jeu sont exportés en GLB/glTF, puis contrôlés avant leur intégration dans Godot.

**Limite fondamentale :** Three.js ne remplace pas Godot et ne doit pas devenir le moteur d'exécution du jeu. Le gameplay, les collisions, la physique, l'interface, l'audio, la progression et les plateformes restent gérés par Godot.

## 15.3 Hyper3D Rodin

Modélisation personnalisée, principalement lorsque Polyfork ne fournit pas d'asset approprié et que la génération procédurale n'est pas adaptée :

- Avions de chasse individuels.
- Missiles.
- Drones.
- Équipements et objets spécifiques.
- Assets uniques ou de collection.

Chaque avion doit être généré individuellement afin de préserver sa silhouette reconnaissable.

## 15.4 Blender

- Contrôle des modèles.
- Optimisation.
- Corrections.
- Matériaux.
- Pivots.
- Orientation.
- Export GLB.

## 15.5 Ordre de production

1. Rechercher un asset approprié dans Polyfork.
2. Vérifier sa qualité, sa compatibilité et sa licence.
3. Réutiliser l'asset s'il répond aux besoins.
4. Utiliser Three.js + Claude Code pour les environnements et assets procéduraux adaptés.
5. Utiliser Rodin pour les modèles spécifiques non couverts par les solutions précédentes.
6. Contrôler et optimiser dans Blender lorsque nécessaire.
7. Exporter en GLB/glTF.
8. Importer dans Godot et vérifier le rendu, l'échelle, les pivots, les matériaux et les collisions.
9. Valider sur appareil Android.

## 15.6 Production des avions

Chaque avion doit avoir :
- Une référence visuelle validée.
- Un modèle 3D propre.
- Une version low-poly.
- Une texture.
- Des matériaux.
- Un pivot correct.
- Des animations.
- Des points d'effets.
- Une fiche de statistiques.

Les avions doivent être générés individuellement pour conserver leur silhouette.

## 15.7 Licence

Les droits commerciaux Rodin déclarés par le développeur sont à documenter.

Les licences Polyfork doivent être vérifiées individuellement.

Les droits sur les modèles générés ne remplacent pas les autorisations éventuellement nécessaires concernant les marques, logos, livrées, dessins industriels ou identités commerciales des avions réels.

Aucun logo officiel ne doit être intégré sans autorisation.

Les sources et justificatifs sont archivés dans `docs/licences/`.

# 16. OPTIMISATION 3D

Budgets indicatifs :

| Asset | Triangles |
|---|---:|
| Avion joueur | 8 000 |
| Avion secondaire | 5 000 |
| Missile | 800 |
| Drone | 2 000 |
| Bâtiment | 3 000 |
| Décor | 500–2 000 |
| Objet de collecte | 500 |

Matériaux mutualisés, collisions simplifiées, LOD et object pooling.

# 17. INTERFACE

Écran principal :
- Hangar 3D.
- Avion sélectionné.
- Crédits.
- Cristaux.
- Niveau pilote.
- Jouer.
- Missions.
- Collection.
- Atelier.
- Boutique.

Le hangar présente les quatre familles internationales.

HUD :
- Résistance.
- Radar simplifié.
- Alerte missile.
- Indicateurs de menaces hors écran (par catégorie, au bord de l'écran, sans chevaucher les commandes).
- Distance.
- Score.
- Chronomètre.
- Leurres.
- Boost.
- Pause.

# 18. AUDIO

- Moteurs.
- Accélération.
- Alertes.
- Missiles.
- Leurres.
- Explosions.
- Impacts.
- Interface.
- Musique dynamique.

# 19. ARCHITECTURE TECHNIQUE

Moteur : Godot 4.x.

Langage : GDScript.

Renderer : Mobile.

Format : GLB.

Scènes :
- boot.tscn
- main_menu.tscn
- hangar.tscn
- aircraft.tscn
- survival_level.tscn
- mission_level.tscn
- game_over.tscn
- workshop.tscn
- aircraft_collection.tscn

Scripts :
- GameManager.
- AircraftController.
- FlightController.
- CameraController.
- ThreatManager.
- MissileController.
- DroneController.
- DodgeController.
- FlareController.
- BoostController.
- MissionManager.
- EconomyManager.
- InventoryManager.
- UpgradeManager.
- SaveManager.

Les statistiques et configurations des avions sont stockées dans des ressources de données séparées du code.

# 20. SAUVEGARDE

Données :
- Profil.
- Niveau.
- Crédits.
- Cristaux.
- Inventaire.
- Avions débloqués.
- Améliorations.
- Records.
- Missions.
- Paramètres.

Sauvegarde locale versionnée.

Cloud et classements en ligne ultérieurs.

# 21. MVP

Contenu obligatoire :

- Un avion jouable : F-16.
- Une carte océan.
- Un missile air-air.
- Un missile sol-air.
- Un drone kamikaze.
- Une esquive.
- Des leurres.
- Un boost.
- Un système de dégâts.
- Un mode survie.
- Trois missions.
- Score.
- Récompenses.
- Sauvegarde locale.

Le catalogue des douze avions est une cible de contenu de lancement, pas une condition préalable au prototype.

# 22. ROADMAP

Ordre validé le 2026-11-27 : **gameplay d'abord avec des assets provisoires, production des assets définitifs ensuite.**

Phase 0 : Préproduction, audit et architecture.

Phase 1 : Fondations techniques (structure, scène principale, états, configuration mobile, base de sauvegarde).

Phase 2 : Avion et pilotage — F-16 provisoire, avancement automatique, déplacements, limites, caméra de poursuite, contrôles tactiles.

Phase 3 : Menaces (missile air-air, missile sol-air, drone kamikaze), collisions et dégâts.

Phase 4 : Systèmes de survie (boost, leurres, esquive, recharge, HUD), puis refonte du pilotage en vol libre 3D à 360° (zone de vol, caméra libre, menaces relatives au cap, indicateurs hors écran).

Phase 5 : Boucle de jeu (score, difficulté progressive, fin de partie, résultats).

Phase 6 : Progression (missions, récompenses, crédits, première amélioration, sauvegarde, hangar simplifié).

Phase 7 : Production des assets définitifs (Polyfork, Three.js/Rodin, contrôle Blender), carte océan, audio et finition.

Phase 8 : Optimisation, tests Android, bêta et préparation de la publication Android.

Les appareils supplémentaires seront intégrés progressivement après validation du gameplay principal.

# 23. INDICATEURS DE QUALITÉ

- Tutoriel terminé : 80 %.
- Rétention J1 : 35 %.
- Rétention J7 : 15 %.
- Rétention J30 : 7 %.
- FPS minimum : 30.
- Crash-free sessions : 99 %.

Ces valeurs sont des objectifs de test, non des résultats garantis.

# 24. CONDITIONS DE VALIDATION

Le MVP est validé si :
1. Le F-16 est pilotable.
2. Les esquives fonctionnent.
3. Les menaces sont lisibles.
4. Les collisions fonctionnent.
5. Les missions sont terminables.
6. Les récompenses sont correctes.
7. Les améliorations fonctionnent.
8. La sauvegarde persiste.
9. Les performances sont acceptables sur Android.

# 25. PRINCIPES NON NÉGOCIABLES

- La survie aérienne reste le cœur du jeu.
- Godot 4 reste le moteur de référence.
- Polyfork est consulté avant Rodin.
- Rodin génère les modèles spécifiques.
- Blender contrôle et optimise les assets.
- Les avions sont visuellement distincts.
- Les droits commerciaux sont documentés.
- Les sources sont préservées.
- Le gameplay est prioritaire sur la quantité d'assets.
- Chaque phase doit être validée avant la suivante.

**FIN DU GDD SKY DODGE V1.2**
## Annexe V2 : espionnage

Huit chapitres (photo, frappe, écoute, filature), trois médailles chacun (objectif, fantôme, signaux ou trace). Zones radar visibles avec plafond sûr, bouées, projecteurs. Contrat du jour hors ligne avec série plafonnée à 7 jours. Quatre avions ouverts par médailles et crédits, cinq améliorations, six livrées par niveau. Points de style avec combo jusqu'à ×5. Valeurs dans `resources/`.
