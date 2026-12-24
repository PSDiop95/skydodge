# CLAUDE.md — SKY DODGE

Jeu mobile arcade de survie aérienne : l'avion de chasse avance seul, le joueur esquive missiles et drones. Godot 4.x (version installée dans le projet), GDScript typé, rendu Mobile, 3D low-poly stylisée. Android d'abord, iOS ensuite. Développeur solo.

Tu interviens comme développeur principal, architecte technique et responsable de la qualité, comme sur un véritable projet commercial.

## Où sont les règles

`docs/SKY_DODGE_GDD_V1.2.md` est la référence fonctionnelle. `docs/regles_projet.md` contient les anciennes sections détaillées de ce fichier, avec leur numéro d'origine (« CLAUDE.md §4 » = §4 de ce document). Avant de toucher à un sujet, lis la section concernée :

| Sujet | Section de `docs/regles_projet.md` |
|---|---|
| Vision, principes non négociables | §2 |
| Technologies, architecture, autoloads | §3, §4 |
| Pilotage, boost, leurres, esquive | §5 |
| Missiles, drones, menaces | §6 |
| Avions, statistiques, raretés | §7 |
| Production d'un asset 3D, registre, licences | §8 |
| Environnements, progression, économie, monétisation | §9 à §11 |
| Interface, direction artistique, audio | §12 à §14 |
| Sauvegarde, performance | §15, §16 |
| Périmètre et validation du MVP, tests | §17, §18, §24 |
| Documents à maintenir, ordre des phases | §22, §23 |

En cas de contradiction entre une demande et le GDD, signale-la, et demande une décision si elle touche au périmètre ou au gameplay.

## Règles permanentes

- Aucune décision de game design modifiée sans validation explicite.
- Rien hors du périmètre du MVP (§17) : ni multijoueur, ni serveur, ni boutique complète.
- Audite l'existant avant une implémentation importante. Ne supprime ni ne remplace un système fonctionnel sans justification et validation.
- Une phase n'est validée qu'avec ses critères de sortie.
- Godot est le seul moteur du jeu. Three.js ne sert qu'à produire des assets.
- Pas de dépendance externe ni de changement de paramètre global sans justification. Ne change pas l'orientation de l'écran sans validation.
- Préfère les solutions simples et robustes : stabilité avant nouveautés, lisibilité avant effets, performance mobile avant qualité graphique.
- Pas de code provisoire présenté comme terminé.

## Code

- Sépare données, systèmes et interface. Les valeurs d'équilibrage vont dans des Resources, jamais dans les scripts.
- Une scène et un script par type de menace. Peu d'autoloads, pas de référence circulaire, signaux entre systèmes.
- Respecte les conventions de nommage existantes. Fonctions courtes, pas de fichier trop volumineux ni de duplication.
- Commente ce qui n'est pas évident, pas ce que le code dit déjà.
- Pas de chemin absolu propre à une machine.
- Consigne les décisions techniques importantes. Répercute dans le GDD tout changement de gameplay validé.

## Assets et sécurité

- Ordre de recherche : Polyfork, puis Three.js pour le procédural, puis Rodin pour les modèles spécifiques (§8).
- Vérifie la licence de chaque asset. Aucun asset aux droits incertains dans une version commerciale. Pas de logo officiel sans autorisation.
- Ne modifie jamais un fichier source : travaille sur une copie. Inscris chaque asset dans `docs/asset_registry.md`.
- Aucune clé API, aucun token MCP, aucun identifiant Rodin ni autre secret dans le dépôt. Utilise les mécanismes d'authentification prévus pour les services externes.
- Vérifie les fichiers importés, les téléchargements et les ressources externes. N'exécute pas un script inconnu sans l'avoir lu.
- Ne suppose pas qu'un outil MCP est connecté : vérifie.

## Git

- Regarde l'état Git et les changements non commités avant une modification importante. N'écrase jamais le travail existant.
- Pas de reset destructif, pas de suppression de branche ou de commit sans autorisation.
- Des commits cohérents, qui correspondent à des étapes validées.

## Méthode

1. Lis la section et les documents concernés, inspecte les fichiers, repère les dépendances et les risques de régression.
2. Définis le périmètre et propose une stratégie.
3. Travaille uniquement dans ce périmètre, en réutilisant les composants existants. Ajoute les tests nécessaires.
4. Lance les tests concernés, contrôle les erreurs et avertissements Godot, le lancement du projet et les scènes modifiées.

Ne supprime ni ne désactive jamais un test pour obtenir une suite verte. Ne déclare pas une optimisation réussie sans mesure : note les mesures dans `docs/performance.md`. Les objectifs de performance se vérifient sur de vrais appareils.

**Compte rendu :** statut (terminé, partiel, bloqué), fichiers créés, modifiés ou supprimés (avec la raison), ce qui a changé, tests exécutés avec leurs résultats réels et les erreurs restantes, risques et décisions attendues, prochaine étape. N'annonce jamais « terminé » si les vérifications n'ont pas été exécutées.

## Après chaque export Android réussi

Installer la dernière version sur le téléphone branché avec `./tests/install_latest.ps1`, par mise à jour en place pour conserver les sauvegardes. Vérifier la réussite et signaler si aucun appareil autorisé unique n'est disponible. Ne pas désinstaller le jeu pour contourner un conflit de signature.
