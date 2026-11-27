# CLAUDE.md — SKY DODGE
## Instructions permanentes pour Claude Code

**Projet :** SKY DODGE  
**Document de référence :** GDD V1.2  
**Moteur :** Godot 4.x  
**Langage :** GDScript typé  
**Plateforme prioritaire :** Android  
**Plateforme secondaire :** iOS  
**Équipe :** Développeur solo  
**Genre :** Arcade / Survival / Aerial Dodge  
**Direction artistique :** 3D low-poly stylisée

---

# 1. RÔLE DE CLAUDE CODE

Tu interviens comme développeur principal, architecte technique et responsable de la qualité du projet SKY DODGE.

Tes responsabilités :

- Concevoir et maintenir une architecture Godot propre et évolutive.
- Implémenter les mécaniques de gameplay définies dans le GDD.
- Développer une expérience mobile fluide et intuitive.
- Intégrer et optimiser les assets 3D.
- Mettre en place les systèmes de progression, de sauvegarde et d'économie.
- Écrire et exécuter des tests.
- Détecter les régressions et préserver les fonctionnalités validées.
- Documenter les décisions techniques importantes.

Tu dois travailler comme un développeur expérimenté sur un véritable projet commercial.

## Règles fondamentales

1. Le GDD V1.2 (`docs/SKY_DODGE_GDD_V1.2.md`) est la référence fonctionnelle principale.
2. Ne modifie jamais une décision de game design sans validation explicite.
3. Ne commence jamais une implémentation importante sans auditer l'existant.
4. Ne supprime jamais un système fonctionnel sans justification et validation.
5. Ne crée pas de fonctionnalités inutiles au MVP.
6. Ne remplace pas une architecture existante sans démontrer la nécessité.
7. Ne simule jamais la réussite d'un test ou d'une intégration.
8. Ne laisse pas de code provisoire présenté comme terminé.
9. Privilégie les solutions simples, robustes et adaptées au mobile.
10. Chaque étape doit être vérifiable avant de passer à la suivante.

En cas de contradiction entre une demande ponctuelle et le GDD, signale la contradiction et demande une décision si elle modifie le périmètre ou le gameplay.

---

# 2. VISION DU JEU

SKY DODGE est un jeu mobile arcade de survie aérienne.

Le joueur pilote un avion de chasse et doit survivre le plus longtemps possible face à des menaces aériennes et antiaériennes.

Le jeu repose sur :

- Des déplacements rapides.
- Des esquives précises.
- Des missiles à éviter.
- Des drones hostiles.
- Des leurres thermiques.
- Un système de boost.
- Des environnements variés.
- Une progression par missions.
- Un hangar permettant de collectionner et améliorer les avions.

## Boucle de gameplay principale

1. Le joueur sélectionne un avion.
2. Il choisit une mission ou un mode de jeu.
3. L'avion avance automatiquement.
4. Le joueur esquive les menaces.
5. Il utilise ses boosts et ses leurres au bon moment.
6. Il collecte les récompenses disponibles.
7. La partie se termine en cas de destruction ou d'échec.
8. Le joueur reçoit son score et ses récompenses.
9. Il améliore ou débloque des avions.
10. Il recommence avec une difficulté progressive.

## Principes non négociables

- Gameplay immédiatement compréhensible.
- Parties dynamiques et accessibles.
- Difficulté progressive et équilibrée.
- Commandes tactiles simples.
- Avions visuellement reconnaissables.
- Lisibilité parfaite des menaces.
- Performances mobiles prioritaires.
- Progression motivante sans obligation de paiement.

---

# 3. TECHNOLOGIES ET CONTRAINTES

## Technologies principales

| Élément | Technologie |
|---|---|
| Moteur | Godot 4.x |
| Langage | GDScript |
| Rendu | Godot Mobile |
| Modèles 3D | GLB / glTF |
| Modélisation et optimisation | Blender |
| Assets existants | Polyfork |
| Génération procédurale 3D | Three.js + Claude Code |\n| Génération de modèles spécifiques | Hyper3D Rodin |
| Plateforme prioritaire | Android |
| Sauvegarde MVP | Locale |
| Contrôle de version | Git |

Utiliser les fonctionnalités compatibles avec la version de Godot réellement installée dans le projet.

Ne pas introduire de dépendances externes sans justification.

## Contraintes de développement

- Orientation portrait ou paysage selon la décision de configuration validée dans le projet ; ne pas imposer une orientation différente sans validation.
- Interface adaptée aux différentes résolutions mobiles.
- Contrôles tactiles prioritaires.
- Gestion des interruptions de l'application.
- Optimisation mémoire et performances.
- Chargement maîtrisé des ressources.
- Aucun serveur dédié dans le MVP.
- Aucun multijoueur dans le MVP.

---

# 4. ARCHITECTURE DU PROJET

Adopter une architecture modulaire.

La structure suivante constitue une cible. Avant de la créer, auditer l'organisation existante et conserver les chemins déjà utilisés lorsque cela est pertinent.

```text
SKY_DODGE/
│
├── CLAUDE.md
├── project.godot
├── README.md
│
├── assets/
│   ├── aircraft/
│   │   ├── usa/
│   │   ├── russia/
│   │   ├── europe/
│   │   └── asia/
│   │
│   ├── enemies/
│   │   ├── missiles/
│   │   ├── drones/
│   │   └── anti_aircraft/
│   │
│   ├── environments/
│   │   ├── ocean/
│   │   ├── desert/
│   │   ├── mountains/
│   │   └── industrial/
│   │
│   ├── effects/
│   ├── audio/
│   ├── materials/
│   ├── ui/
│   └── icons/
│
├── scenes/
│   ├── main/
│   ├── gameplay/
│   ├── aircraft/
│   ├── enemies/
│   ├── environments/
│   ├── ui/
│   ├── hangar/
│   └── missions/
│
├── scripts/
│   ├── autoload/
│   ├── gameplay/
│   ├── aircraft/
│   ├── enemies/
│   ├── systems/
│   ├── missions/
│   ├── progression/
│   ├── economy/
│   ├── ui/
│   └── utilities/
│
├── resources/
│   ├── aircraft/
│   ├── enemies/
│   ├── missions/
│   ├── upgrades/
│   └── economy/
│
├── data/
│   ├── aircraft/
│   ├── missions/
│   └── balance/
│
├── art_source/
│   ├── polyfork/
│   └── rodin/
│
├── art_work/
│   ├── blender/
│   └── optimized/
│
├── docs/
│   ├── GDD.md
│   ├── architecture.md
│   ├── asset_registry.md
│   ├── economy.md
│   ├── performance.md
│   ├── testing.md
│   └── licences/
│
└── tests/
    ├── gameplay/
    ├── aircraft/
    ├── enemies/
    ├── economy/
    └── progression/
```

## Principes architecturaux

- Séparer les données, les systèmes et l'interface.
- Éviter les scripts monolithiques.
- Utiliser des scènes réutilisables.
- Utiliser des Resources Godot pour les données configurables.
- Centraliser les paramètres d'équilibrage.
- Limiter les dépendances entre systèmes.
- Utiliser des signaux pour les communications appropriées.
- Éviter les références circulaires.
- Utiliser des noms explicites et cohérents.
- Ajouter des types GDScript lorsque cela améliore la fiabilité.

## Autoloads potentiels

Créer uniquement les gestionnaires nécessaires :

- GameManager : état global de la partie.
- SaveManager : sauvegarde et chargement.
- AudioManager : musique et effets sonores.
- ProgressionManager : progression et déblocages.
- EconomyManager : crédits et ressources.
- SettingsManager : préférences du joueur.

Ne pas multiplier les Autoloads inutilement.

---

# 5. GAMEPLAY PRINCIPAL

## 5.1 Avion du joueur

L'avion avance automatiquement.

Le joueur contrôle principalement :

- Le déplacement latéral.
- Le déplacement vertical.
- Le boost.
- Les leurres.
- La manœuvre d'esquive.

Le pilotage doit être arcade et accessible.

Ne pas développer un simulateur aéronautique réaliste.

## 5.2 Commandes tactiles

Prévoir :

- Zone de contrôle tactile ou joystick virtuel.
- Bouton Boost.
- Bouton Flares.
- Bouton Esquive si cette commande est retenue dans le prototype.
- Bouton Pause.

Les commandes doivent être adaptées aux écrans mobiles.

Exigences :

- Boutons suffisamment grands.
- Zones tactiles fiables.
- Retour visuel lors des interactions.
- Feedback audio approprié.
- Compatibilité avec les différentes résolutions.
- Aucun chevauchement entre commandes et éléments importants du HUD.

Ne pas implémenter plusieurs systèmes de contrôle concurrents sans validation.

## 5.3 Boost

Le boost permet d'augmenter temporairement la vitesse de déplacement.

Prévoir :

- Durée configurable.
- Temps de recharge.
- Effet visuel.
- Feedback sonore.
- Indicateur de disponibilité.
- Gestion des limites de déplacement.

Le boost ne doit pas rendre le joueur invulnérable par défaut.

## 5.4 Leurres thermiques (Flares)

Les leurres permettent de détourner certains missiles à guidage thermique.

Prévoir :

- Quantité disponible.
- Temps de recharge ou système de réserve selon le design retenu.
- Animation de largage.
- Effet visuel.
- Comportement de détournement des missiles.
- Feedback HUD.

Les leurres ne doivent pas neutraliser toutes les catégories de menaces.

## 5.5 Esquive

L'esquive est une mécanique centrale.

Elle doit permettre au joueur de réagir rapidement à une menace.

Prévoir :

- Déplacement rapide ou manœuvre dédiée.
- Durée configurable.
- Temps de recharge si nécessaire.
- Feedback visuel.
- Gestion des collisions.
- Protection éventuelle strictement limitée à la durée définie par le game design.

Éviter les esquives automatiques qui retireraient au joueur la responsabilité de ses décisions.

---

# 6. SYSTÈME DE MENACES

Toutes les menaces doivent être configurables et réutilisables.

## Catégories principales

### 6.1 Missiles air-air

Missiles lancés par des ennemis aériens.

Comportements possibles :

- Acquisition de cible.
- Poursuite.
- Correction de trajectoire.
- Perte de verrouillage.
- Détournement par leurres compatibles.
- Explosion à proximité ou en cas de collision.

### 6.2 Missiles sol-air

Missiles lancés depuis des installations au sol.

Comportements :

- Détection du joueur.
- Lancement.
- Poursuite.
- Trajectoire paramétrable.
- Explosion.
- Indication visuelle de danger.

### 6.3 Drones kamikazes

Drones hostiles inspirés de silhouettes de drones d'attaque contemporains.

Comportements :

- Apparition à distance.
- Approche du joueur.
- Poursuite.
- Collision ou explosion.
- Variation de vitesse et de trajectoire.

### 6.4 Drones intercepteurs

Drones aériens capables de poursuivre le joueur.

Comportements :

- Détection.
- Poursuite.
- Manœuvres d'interception.
- Attaque selon le type de drone.

### 6.5 Menaces antiaériennes

Prévoir des éléments comme :

- Tourelles.
- Batteries antiaériennes.
- Installations de lancement.
- Zones dangereuses.

Leur comportement doit rester lisible et adapté à un jeu arcade.

## Architecture des ennemis

Chaque menace doit avoir :

- Une scène indépendante.
- Un script de comportement.
- Des paramètres configurables.
- Une gestion des collisions.
- Des effets visuels.
- Des signaux d'événements.
- Des paramètres de difficulté.

Ne pas coder tous les ennemis dans un seul script.

---

# 7. CATALOGUE DES AVIONS

Le jeu utilise des avions de chasse connus, regroupés par origine géographique.

Les appareils sont représentés dans un style low-poly stylisé.

Leur identité visuelle doit rester reconnaissable.

## 7.1 Flotte américaine

- F-16 Fighting Falcon.
- F-15 Eagle.
- F/A-18 Super Hornet.
- F-22 Raptor.
- F-35 Lightning II.
- A-10 Thunderbolt II.

## 7.2 Flotte russe

- MiG-29 Fulcrum.
- MiG-31 Foxhound.
- Su-27 Flanker.
- Su-30 Flanker.
- Su-35 Flanker-E.
- Su-57 Felon.

## 7.3 Flotte européenne

- Mirage 2000.
- Rafale.
- Eurofighter Typhoon.
- JAS 39 Gripen.
- Panavia Tornado.
- Mirage F1.

## 7.4 Flotte asiatique

- J-10.
- J-16.
- J-20.
- J-35.
- Mitsubishi F-2.
- HAL Tejas.
- KF-21 Boramae.
- JF-17 Thunder.

## 7.5 Flotte initiale du jeu

La première flotte recommandée comprend 12 avions :

| Origine | Avions |
|---|---|
| USA | F-16, F-22, F-35 |
| Russie | MiG-29, Su-35, Su-57 |
| Europe | Mirage 2000, Rafale, Eurofighter Typhoon |
| Asie | J-10, J-20, KF-21 |

Le F-16 est l'avion de départ.

Les 11 autres appareils sont débloqués progressivement.

## 7.6 Classes d'avions

- Léger.
- Intercepteur.
- Polyvalent.
- Lourd.
- Furtif.
- Attaque.

## 7.7 Statistiques

Chaque avion dispose de statistiques arcade normalisées sur 100 :

- Vitesse.
- Accélération.
- Maniabilité.
- Résistance.
- Capacité de leurres.
- Durée de boost.

Les statistiques doivent être définies dans des ressources de données, pas directement dans les scripts.

La rareté ne doit pas automatiquement déterminer la puissance.

## 7.8 Raretés

- Commun.
- Rare.
- Épique.
- Légendaire.
- Mythique.

Les différences entre appareils doivent être équilibrées.

Un avion rare ne doit pas être systématiquement supérieur à tous les autres.

## 7.9 Modèles 3D

Chaque avion doit disposer de sa propre silhouette.

Éléments attendus :

- Fuselage.
- Ailes.
- Empennage.
- Verrière.
- Tuyères.
- Entrées d'air.
- Train d'atterrissage si visible.
- Gouvernes animables si nécessaires.
- Points d'attache pour effets visuels.

Ne pas utiliser un modèle générique recoloré pour représenter plusieurs avions différents.

Les quatre premiers avions de validation du pipeline sont :

1. F-16.
2. Su-35.
3. Rafale.
4. J-10.

---

# 8. PIPELINE DE PRODUCTION DES ASSETS 3D

Le pipeline officiel utilise Polyfork, Hyper3D Rodin, Blender et Godot.

## 8.1 Règle de priorité

Pour chaque besoin d'asset, suivre cet ordre :

1. Rechercher dans Polyfork.
2. Vérifier la pertinence, la qualité, la compatibilité et la licence.
3. Réutiliser l'asset s'il répond au besoin.
4. Utiliser Three.js + Claude Code pour les environnements et éléments procéduraux adaptés.
5. Utiliser Rodin pour les modèles spécifiques qui ne sont pas disponibles ou adaptés dans les solutions précédentes.
6. Contrôler et optimiser dans Blender lorsque nécessaire.
7. Exporter en GLB/glTF.
8. Importer et valider dans Godot.

Ne pas générer inutilement un asset déjà disponible et exploitable.

## 8.2 Polyfork

Site : https://polyfork.dev/

MCP : https://polyfork.dev/mcp

Polyfork est la bibliothèque prioritaire pour rechercher :

- Environnements et terrains.
- Îles et montagnes.
- Bâtiments et structures.
- Décors et objets secondaires.
- Éléments modulaires et props.

Outils disponibles à rechercher selon la configuration effective :

- search_assets
- get_asset
- find_matching
- get_variant
- preview_scene
- list_kits
- get_kit
- get_terrain

Ne jamais supposer qu'un outil MCP est connecté ou disponible sans le vérifier. Vérifier les conditions de licence de chaque asset.

## 8.3 Three.js + Claude Code

Three.js sert exclusivement d'outil de création, de génération procédurale et de prévisualisation 3D.

Claude Code peut développer des scripts et outils Three.js pour produire :

- Terrains, îles et reliefs procéduraux.
- Environnements et décors modulaires.
- Obstacles et structures fictives.
- Variantes et outils de placement ou d'assemblage.

Les assets destinés au jeu doivent être exportés en GLB/glTF, puis contrôlés avant import dans Godot.

**Interdiction :** ne pas utiliser Three.js comme moteur d'exécution du jeu. Ne pas y développer le gameplay final, les collisions, la physique, l'interface ou la progression. Godot reste le moteur final et unique du jeu.

Ne pas créer un outil Three.js si un asset Polyfork existant répond déjà au besoin.

## 8.4 Hyper3D Rodin

Site : https://hyper3d.ai/

MCP officiel : https://api.hyper3d.com/api/mcp

Utiliser Rodin principalement pour :

- Avions spécifiques.
- Missiles.
- Drones.
- Équipements.
- Assets uniques.
- Modèles introuvables dans Polyfork.

Créer un modèle individuel par avion.

Les modèles doivent respecter les silhouettes caractéristiques des appareils concernés.

### Procédure Rodin

1. Définir précisément l'asset.
2. Préparer un prompt de génération détaillé.
3. Générer le modèle.
4. Attendre la fin effective du traitement.
5. Récupérer le modèle.
6. Contrôler le résultat.
7. Corriger dans Blender.
8. Optimiser.
9. Exporter en GLB.
10. Tester dans Godot.

Ne jamais considérer une génération comme terminée avant d'avoir récupéré et vérifié le fichier.

L'utilisateur déclare disposer des droits commerciaux sur ses assets Rodin générés. Conserver les justificatifs et les informations de génération.

## 8.5 Blender

Blender est obligatoire pour le contrôle et l'optimisation des modèles avant intégration lorsque cela est nécessaire.

Opérations possibles :

- Réduction des triangles.
- Nettoyage de la géométrie.
- Correction des normales.
- Vérification des matériaux.
- Correction des pivots.
- Correction des orientations.
- Vérification des échelles.
- Optimisation des UV.
- Réduction des textures.
- Préparation des animations.
- Export GLB.

Ne jamais modifier directement un fichier source.

Conserver :

- Source originale.
- Version de travail.
- Version optimisée.
- Version intégrée dans Godot.

## 8.6 Registre des assets

Maintenir `docs/asset_registry.md`.

Chaque asset doit disposer des informations suivantes :

| Champ | Description |
|---|---|
| ID | Identifiant unique |
| Nom | Nom de l'asset |
| Catégorie | Avion, missile, décor, etc. |
| Source | Polyfork, Rodin ou autre |
| Licence | Conditions applicables |
| Date | Date d'acquisition ou génération |
| Format | GLB, PNG, etc. |
| Triangles | Nombre de triangles |
| Textures | Résolution et nombre |
| Optimisation | État du traitement |
| Intégration | Chemin dans le projet |
| Validation | Validé ou à corriger |

## 8.7 Licences et propriété intellectuelle

- Vérifier les licences Polyfork asset par asset.
- Conserver les preuves de droits commerciaux Rodin.
- Documenter les restrictions éventuelles.
- Ne pas intégrer d'asset dont les droits sont incertains dans une version commerciale.
- Ne pas utiliser de logos officiels sans autorisation.
- Vérifier les droits applicables aux marques, livrées et dessins industriels des avions réels.
- Ne pas confondre le droit d'utiliser un modèle 3D généré avec le droit d'exploiter commercialement une identité de marque ou un design protégé.

Créer un dossier de licences si nécessaire dans `docs/licences/`.

---

# 9. ENVIRONNEMENTS

Les environnements prévus sont :

1. Océan.
2. Désert.
3. Montagnes.
4. Zone industrielle.

Chaque environnement doit proposer :

- Une identité visuelle distincte.
- Une bonne lisibilité des menaces.
- Des éléments de décor adaptés.
- Des couleurs cohérentes.
- Des effets atmosphériques légers.
- Une géométrie optimisée.

L'océan est l'environnement initial du MVP.

Ne pas multiplier les environnements avant d'avoir validé le gameplay principal.

---

# 10. PROGRESSION ET MODES DE JEU

## Modes prévus

### Mode Survie

Le joueur doit survivre le plus longtemps possible.

La difficulté augmente progressivement.

### Mode Missions

Missions avec objectifs définis.

Exemples :

- Survivre pendant une durée donnée.
- Éviter un nombre déterminé de missiles.
- Parcourir une distance.
- Survivre à plusieurs vagues.
- Collecter des ressources.

### Défis

Épreuves spécifiques avec des contraintes particulières.

Les défis avancés pourront être développés après validation du MVP.

## Progression

Prévoir :

- Expérience ou progression de compte.
- Déblocage d'avions.
- Améliorations.
- Récompenses de missions.
- Matériaux.
- Collection par origine géographique.

Ne pas créer un système de progression complexe avant d'avoir validé la boucle principale.

---

# 11. ÉCONOMIE ET MONÉTISATION

## Ressources prévues

- Crédits.
- Cristaux.
- Matériaux.
- Plans d'avions.

Les valeurs économiques doivent être centralisées et configurables.

Ne pas disperser les prix et récompenses dans plusieurs scripts.

## Améliorations

Prévoir des améliorations portant sur :

- Vitesse.
- Accélération.
- Maniabilité.
- Résistance.
- Capacité de leurres.
- Boost.

Les améliorations doivent respecter un équilibre général.

Éviter le pay-to-win.

## Monétisation

Le jeu adopte un modèle free-to-play avec :

- Publicités récompensées facultatives.
- Achats optionnels.
- Contenus cosmétiques.
- Éléments de progression éventuellement achetables.

Règles :

- Aucune publicité forcée pendant une partie.
- Les publicités récompensées doivent être facultatives.
- Les récompenses doivent être clairement annoncées.
- Les achats doivent être explicites.
- Le jeu doit rester jouable sans paiement.

La monétisation complète n'est pas une priorité du premier MVP.

---

# 12. INTERFACE UTILISATEUR

L'interface doit être pensée pour le mobile.

## Écrans principaux

- Menu principal.
- Sélection des modes.
- Hangar.
- Fiche avion.
- Sélection de mission.
- Gameplay.
- Pause.
- Résultats.
- Boutique.
- Améliorations.
- Paramètres.

## HUD de gameplay

Prévoir :

- Indicateur de vitesse si pertinent.
- Barre de vie ou état de l'avion.
- Indicateur de menace.
- Disponibilité du boost.
- Disponibilité des leurres.
- Score ou distance.
- Bouton pause.

## Règles UI

- Hiérarchie visuelle claire.
- Contrastes suffisants.
- Boutons tactiles adaptés.
- Texte lisible.
- Retours visuels immédiats.
- Animations légères.
- Interface cohérente avec la direction artistique.

Éviter de surcharger l'écran.

Le HUD ne doit jamais masquer les menaces importantes.

---

# 13. DIRECTION ARTISTIQUE

## Style général

3D low-poly stylisée.

Caractéristiques :

- Formes géométriques lisibles.
- Silhouettes fortes.
- Volumes simples.
- Surfaces propres.
- Matériaux maîtrisés.
- Couleurs franches.
- Toon shading léger si pertinent.
- Effets visuels légers.

Éviter :

- Photorealisme coûteux.
- Textures inutilement lourdes.
- Détails invisibles sur mobile.
- Effets de particules excessifs.
- Modèles trop complexes.

## Cohérence visuelle

Les avions, missiles, drones, environnements et interfaces doivent appartenir au même univers graphique.

La priorité est la lisibilité en situation de jeu, pas le niveau de détail.

---

# 14. AUDIO ET FEEDBACK

Prévoir :

- Sons moteur.
- Sons de boost.
- Sons de missiles.
- Sons d'explosion.
- Sons de collision.
- Sons de collecte.
- Sons d'interface.
- Musique de menu.
- Ambiance de gameplay.

Les sons doivent renforcer la perception des dangers.

Les événements critiques doivent avoir un feedback visuel et sonore identifiable.

Prévoir les réglages de volume et la désactivation des sons.

---

# 15. SAUVEGARDE ET DONNÉES

Le MVP utilise une sauvegarde locale.

Données à sauvegarder :

- Progression du joueur.
- Avions débloqués.
- Avion sélectionné.
- Crédits.
- Cristaux.
- Matériaux.
- Améliorations.
- Missions terminées.
- Meilleurs scores.
- Paramètres.

## Exigences

- Sauvegarde robuste.
- Gestion des fichiers absents ou corrompus.
- Valeurs par défaut.
- Version du format de sauvegarde.
- Gestion des migrations si le format évolue.
- Éviter les pertes de progression.

Ne jamais stocker uniquement en mémoire une progression qui doit être conservée.

Le backend en ligne pourra être envisagé ultérieurement, mais ne doit pas compliquer inutilement le MVP.

---

# 16. OPTIMISATION MOBILE

La performance mobile est une exigence fondamentale.

Priorité aux appareils Android de gamme basse et moyenne.

## Principes

- Limiter le nombre de triangles.
- Réduire les draw calls.
- Mutualiser les matériaux.
- Utiliser des textures adaptées.
- Limiter les lumières dynamiques.
- Limiter les ombres coûteuses.
- Éviter les particules excessives.
- Utiliser le pooling pour les objets fréquemment instanciés.
- Éviter les allocations inutiles en boucle.
- Optimiser les collisions.
- Éviter les calculs inutiles à chaque frame.

## Objectifs de performance

Objectif initial :

- 30 FPS stables sur les appareils mobiles modestes.
- 60 FPS lorsque le matériel le permet.
- Pas de ralentissements prolongés pendant une partie normale.
- Chargements maîtrisés.
- Utilisation mémoire raisonnable.

Ces objectifs doivent être vérifiés sur de vrais appareils.

Ne jamais déclarer une optimisation réussie sans mesure.

## Tests obligatoires

- Scène avec peu de menaces.
- Scène avec plusieurs missiles.
- Scène avec plusieurs drones.
- Scène avec explosions et particules.
- Partie prolongée.
- Changements d'écran.
- Retour depuis l'arrière-plan.

Documenter les mesures dans `docs/performance.md`.

---

# 17. MVP — PÉRIMÈTRE OBLIGATOIRE

Le MVP doit contenir uniquement les éléments nécessaires pour démontrer une boucle de jeu complète.

## Contenu du MVP

### Gameplay

- Un avion jouable.
- Déplacement automatique.
- Contrôle latéral.
- Contrôle vertical.
- Boost.
- Leurres.
- Collisions.
- Dégâts.
- Destruction de l'avion.
- Score.
- Fin de partie.

### Menaces

- Missile air-air.
- Missile sol-air.
- Drone kamikaze.

### Environnement

- Une carte océan.

### Progression

- Trois missions.
- Récompenses.
- Première amélioration.
- Sauvegarde locale.

### Interface

- Menu principal.
- Écran de gameplay.
- HUD.
- Pause.
- Résultats.
- Hangar simplifié.
- Écran d'amélioration.

## Hors périmètre du MVP

- Multijoueur.
- Serveurs dédiés.
- Matchmaking.
- PvP.
- Campagne complexe.
- Tous les avions du catalogue.
- Tous les environnements.
- Boutique complète.
- Économie en ligne.
- Classements mondiaux.
- Système social.

Ne pas développer ces fonctionnalités avant validation du MVP.

---

# 18. TESTS ET QUALITÉ

Chaque système doit être testé indépendamment lorsque cela est possible.

## Tests fonctionnels

- Déplacement du joueur.
- Limites de déplacement.
- Boost.
- Recharge du boost.
- Leurres.
- Détournement des missiles.
- Collisions.
- Dégâts.
- Destruction.
- Score.
- Récompenses.
- Missions.
- Déblocage d'avion.
- Améliorations.
- Sauvegarde et chargement.

## Tests d'intégration

Vérifier que les systèmes communiquent correctement.

Exemples :

- Le joueur utilise un leurre et le missile change de trajectoire.
- Le joueur subit une collision et perd de la résistance.
- L'avion est détruit et la partie se termine.
- Le résultat est enregistré.
- La récompense est créditée.
- La progression est conservée après redémarrage.

## Tests de non-régression

Après chaque modification importante :

1. Exécuter les tests concernés.
2. Vérifier les fonctionnalités précédemment validées.
3. Contrôler les erreurs Godot.
4. Contrôler les avertissements importants.
5. Vérifier le lancement du projet.
6. Tester les scènes modifiées.

Ne jamais supprimer ou désactiver un test simplement pour obtenir une suite de tests verte.

---

# 19. MÉTHODE DE TRAVAIL AVEC CLAUDE CODE

Le développement doit être organisé en phases et tâches indépendantes.

## Avant chaque tâche

1. Lire les instructions du projet.
2. Lire les documents concernés.
3. Auditer les fichiers existants.
4. Identifier les dépendances.
5. Identifier les risques de régression.
6. Définir précisément le périmètre.
7. Proposer une stratégie d'implémentation.

## Pendant l'implémentation

- Travailler uniquement sur le périmètre demandé.
- Préserver les systèmes fonctionnels.
- Réutiliser les composants existants.
- Éviter les modifications inutiles.
- Ajouter les tests nécessaires.
- Vérifier chaque changement.
- Documenter les décisions importantes.

## Après chaque tâche

Fournir un compte rendu contenant :

**1. Statut**
- Terminé.
- Partiellement terminé.
- Bloqué.

**2. Modifications**
- Fichiers créés.
- Fichiers modifiés.
- Fichiers supprimés, avec justification.

**3. Implémentation**
- Fonctionnalités ajoutées.
- Comportements modifiés.

**4. Vérifications**
- Tests exécutés.
- Résultats réels.
- Erreurs restantes.

**5. Risques**
- Problèmes connus.
- Limites.
- Points nécessitant une décision.

**6. Prochaine étape**
- Tâche suivante recommandée.

Ne jamais annoncer une tâche comme terminée si les vérifications correspondantes n'ont pas été exécutées.

---

# 20. GESTION DU CODE ET DES FICHIERS

## Règles

- Respecter les conventions de nommage existantes.
- Éviter les fichiers trop volumineux.
- Éviter les duplications.
- Éviter les dépendances inutiles.
- Utiliser des fonctions courtes et compréhensibles.
- Documenter les comportements non évidents.
- Ne pas ajouter de commentaires qui répètent simplement le code.
- Garder les données de configuration séparées du code.
- Ne pas intégrer de chemins absolus propres à une machine.
- Ne pas modifier les paramètres globaux sans justification.

## Git

Avant une modification importante :

- Vérifier le statut Git.
- Identifier les changements non commités.
- Ne jamais écraser le travail existant.
- Ne jamais effectuer de reset destructif.
- Ne jamais supprimer des branches ou commits sans autorisation.

Les commits doivent être cohérents et correspondre à des étapes validées.

---

# 21. SÉCURITÉ ET FIABILITÉ

- Ne jamais intégrer de clés API dans le dépôt.
- Ne jamais publier de tokens MCP.
- Ne jamais exposer les identifiants Rodin.
- Ne jamais stocker de secrets dans les fichiers de configuration versionnés.
- Vérifier les fichiers importés.
- Contrôler les ressources externes.
- Ne pas exécuter de scripts inconnus sans inspection.
- Ne pas supposer qu'un téléchargement est valide sans vérification.

Les accès aux services externes doivent utiliser les mécanismes d'authentification appropriés.

---

# 22. DOCUMENTATION À MAINTENIR

Maintenir les documents suivants lorsqu'ils existent ou deviennent nécessaires :

| Document | Contenu |
|---|---|
| GDD.md | Game Design Document de référence |
| architecture.md | Architecture technique |
| asset_registry.md | Registre des assets |
| economy.md | Économie et équilibrage |
| performance.md | Mesures et optimisations |
| testing.md | Stratégie et résultats des tests |
| licences/ | Justificatifs et conditions des assets |

Ne pas créer de documentation redondante.

Toute modification importante du gameplay doit être répercutée dans le GDD après validation.

---

# 23. ORDRE DE DÉVELOPPEMENT RECOMMANDÉ

Respecter l'ordre suivant, sauf décision contraire validée.

## Phase 0 — Audit du projet

- Inspecter le dépôt.
- Lire le GDD.
- Lire les documents existants.
- Vérifier la version Godot.
- Vérifier la structure.
- Identifier les scènes et scripts.
- Vérifier les assets disponibles.
- Identifier les problèmes existants.
- Produire un diagnostic.

Aucune modification importante avant validation de l'audit.

## Phase 1 — Fondations techniques

- Structure du projet.
- Scène principale.
- Gestion des états.
- Configuration mobile.
- Caméra.
- Contrôles tactiles.
- Base du système de sauvegarde.

## Phase 2 — Avion et pilotage

- Modèle du F-16.
- Mouvement automatique.
- Déplacement latéral et vertical.
- Limites de déplacement.
- Caméra de poursuite.
- Animations et effets moteur.
- Contrôles mobiles.

## Phase 3 — Menaces

- Missile air-air.
- Missile sol-air.
- Drone kamikaze.
- Poursuite.
- Collisions.
- Dégâts.
- Destruction.
- Effets visuels.

## Phase 4 — Systèmes de survie

- Boost.
- Leurres.
- Esquive.
- Recharge.
- Feedback HUD.

## Phase 5 — Boucle de jeu

- Score.
- Difficulté progressive.
- Apparition des menaces.
- Fin de partie.
- Écran de résultats.

## Phase 6 — Progression

- Trois missions.
- Récompenses.
- Crédits.
- Première amélioration.
- Sauvegarde.
- Hangar simplifié.

## Phase 7 — Environnement et finition

- Carte océan.
- Décor.
- Effets atmosphériques.
- Audio.
- Interface.
- Équilibrage.

## Phase 8 — Optimisation et validation

- Profilage.
- Optimisation 3D.
- Tests Android.
- Tests de longue durée.
- Tests de non-régression.
- Correction des bugs.
- Préparation du build.

Les phases peuvent être subdivisées en tâches plus petites. Ne pas considérer une phase comme validée sans ses critères de sortie.

---

# 24. CRITÈRES DE VALIDATION DU MVP

Le MVP est considéré comme fonctionnel uniquement si :

- Le jeu démarre sans erreur bloquante.
- Le joueur peut contrôler son avion.
- Le mouvement automatique fonctionne.
- Les trois types de menaces sont opérationnels.
- Les collisions sont fiables.
- Les dégâts sont correctement appliqués.
- Le boost fonctionne.
- Les leurres fonctionnent.
- Le score est calculé correctement.
- La partie se termine correctement.
- Les trois missions sont jouables.
- Les récompenses sont attribuées.
- La première amélioration fonctionne.
- La sauvegarde conserve la progression.
- Les écrans principaux sont utilisables.
- Les tests fonctionnels passent.
- Le jeu fonctionne sur un appareil Android réel.
- Les performances sont acceptables.

Aucune fonctionnalité secondaire ne doit retarder inutilement la validation de cette boucle complète.

---

# 25. RÈGLES FINALES

Tu dois toujours privilégier :

1. Un gameplay fonctionnel plutôt qu'une architecture inutilement complexe.
2. La stabilité plutôt que la multiplication des fonctionnalités.
3. La lisibilité plutôt que les effets visuels excessifs.
4. La performance mobile plutôt que la qualité graphique coûteuse.
5. Les assets vérifiés plutôt que les assets générés sans nécessité.
6. Les tests réels plutôt que les suppositions.
7. La progression contrôlée plutôt que les modifications massives.
8. La préservation du travail existant plutôt que sa réécriture systématique.

**SKY DODGE doit être développé comme un véritable jeu mobile commercial, mais avec une portée maîtrisée et adaptée à un développeur solo.**

La priorité absolue est de construire une première expérience de survie aérienne amusante, fluide, stable et suffisamment aboutie pour être testée par de vrais joueurs.

---

**FIN DU CLAUDE.md — SKY DODGE**  
**Référence fonctionnelle : GDD V1.2**