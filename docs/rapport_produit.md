# SKY DODGE — Du prototype au lancement commercial

**Rapport de décision • 23 décembre 2026 • Android 0.1.0 debug**

## 1. Décision proposée

Financer d’abord une version pilote centrée sur la reconnaissance aérienne. Le moment à vendre est celui où le joueur retrouve dans son dossier le cliché qu’il a risqué son avion pour rapporter. Une vidéo de dix secondes doit montrer l’approche au ras de l’eau, la silhouette thermique du navire, la capture puis le retour sous alerte missile.

Je propose de mesurer le Top 5 dans le classement gratuit des jeux d’action en France, sur chaque boutique séparément, pendant sept jours consécutifs, si la catégorie retenue est bien disponible et pertinente. Consigner le rang quotidien à heure fixe. Suivre séparément le classement général et le chiffre d’affaires. Ce périmètre et ce pays restent à valider. Aucun résultat actuel ne permet de prévoir un rang, un volume de téléchargements nécessaire ou un bénéfice.

## 2. Ce qui existe aujourd’hui

| Domaine | Travail réalisé | Limite actuelle |
|---|---|---|
| Vol | Pilotage tactile, boost, esquive, leurres, alertes, résistance, survie et récompenses | Un seul appareil jouable au catalogue. Refaire le test de virage continu avant de promettre une difficulté équilibrée |
| Océan | Trois dispositions reproductibles, île, plateformes, convoi, porte-avions, vagues et effets de vitesse | La variété visuelle repose sur le même théâtre d’opérations |
| Campagne Méridien | Prisme, Sillage, Éclipse, Spectre et Minuit. Briefings, rapports, furtivité, photos avec zoom, frappes et extraction | Cinq chapitres. Les essais automatisés prolongés concernent surtout Spectre et Minuit |
| Photo | Caméra dédiée sans HUD, IR, compression en arrière-plan, galerie locale | Un chemin PNG par mission. Rejouer peut remplacer le cliché précédent |
| Optimisation | Chargement en arrière-plan, préparation des effets, tampon photo réutilisé, radar séparé du fond de carte | Un Galaxy A23 mesuré. Aucun résultat iPhone ni build de distribution validé |
| Commercial | Progression et monnaie du jeu | Aucune vente, rétention, attribution publicitaire ou rentabilité démontrée |

## 3. Améliorations par ordre de priorité

### P0 — Rendre la première mission compréhensible et stable

1. Tester Prisme avec dix nouveaux joueurs sans aide orale. Observer où ils perdent la cible, confondent altitude et distance ou oublient l’extraction. Viser huit réussites autonomes sur dix avant une cohorte plus large.
2. Au viseur, afficher la seule cause qui empêche le cliché, par exemple « cible masquée », « rapprochez-vous » ou « stabilisez le cadre ». Au retour, montrer le cliché, le renseignement découvert et sa conséquence sur Sillage.
3. Proposer un briefing accélérable, un rappel de l’objectif en vol, des sous-titres et une option de réduction des animations. Vérifier le contraste IR, le jeu en mode silencieux et les commandes pour gauchers.
4. Mesurer du toucher Décoller à la première commande réellement prise en compte. Cibler un p95 sous 2 s à froid et sous 500 ms à chaud sur le matériel de référence. Répéter vingt fois, tester aussi les interruptions, la reprise, la saturation du stockage et une sauvegarde après mise à jour.
5. Produire une version Android de distribution, retirer les entrées de débogage, préparer un export iOS et tester sur plusieurs GPU et au moins deux générations d’iPhone. Surveiller les crashs et blocages par modèle dans [Android vitals](https://developer.android.com/topic/performance/vitals).

### P1 — Donner envie de revenir

| Prototype | Intérêt pour le joueur | Critère de décision |
|---|---|---|
| **Double exposition** | Comparer deux photos du même port à des heures différentes et repérer le navire disparu | Les joueurs comprennent le changement sans marqueur permanent |
| **Faux signal** | Distinguer le vrai convoi d’un leurre en recoupant photo et IR | Les échecs sont expliqués au débriefing et donnent envie de réessayer |
| **Dernière fenêtre** | Choisir entre rentrer avec une preuve suffisante et risquer un second passage pour une meilleure image | Les deux choix sont utilisés par les testeurs |
| **Album de renseignement** | Conserver le meilleur cliché et le dernier, annoter la découverte, partager une carte sans données personnelles | Mesurer la réouverture volontaire de la galerie et le coût de stockage |
| **Contrat hebdomadaire** | Même trajet pour tous, notes de discrétion, cadrage et extraction | Comparer le retour à sept jours avec un groupe témoin |

Introduire ensuite un avion de reconnaissance stable au zoom et un intercepteur agile, chacun avec une contrepartie. Valider les trajectoires, la lisibilité et le coût GPU. Reporter les grands environnements supplémentaires, le multijoueur et les saisons payantes jusqu’à validation du plaisir de rejouer.

## 4. Modèle économique à tester

Conserver la campagne initiale accessible. Tester d’abord un pack de livrées et d’insignes à 2,99 € puis une extension narrative complète à 4,99 €. Ces prix sont des hypothèses à localiser. Ne vendre ni précision de visée ni avantage de furtivité. Si les joueurs le demandent, tester une publicité volontaire après un débriefing contre une décoration. Garder un groupe sans publicité et arrêter si la rétention se dégrade.

**Exemple de calcul, entièrement fictif.** Sur 10 000 installations, 3 % d’acheteurs dépensant 8 € nets en moyenne produisent 2 400 €. Avec 0,06 € de publicité nette par installation, ajouter 600 €. Après 400 € de coûts variables hors acquisition, il reste 2 600 €, soit 0,26 € par installation avant acquisition et coûts fixes. Si chaque installation coûte 0,35 €, la perte atteint 900 € avant coûts fixes. À 0,18 €, il reste 800 € pour couvrir les coûts fixes. Avec 4 000 € de coûts fixes sur la même période, il faudrait 50 000 installations à marge identique pour atteindre l’équilibre.

Calculer les revenus nets après commissions, remboursements et prélèvements applicables, sans double déduction. Séparer les installations payantes et organiques. Mesurer par pays, système et canal sur une même période. N’augmenter le budget que si les recettes nettes par joueur moins les coûts variables couvrent le coût d’acquisition avec une marge de sécurité, sur plusieurs cohortes. Un bon classement peut coexister avec des pertes.

## 5. Plan de lancement et indicateurs

| Étape indicative | Livraison | Condition pour poursuivre |
|---|---|---|
| Semaines 1–2 | Première mission, captures de performance, parcours instrumenté, tests utilisateurs | 8/10 débutants autonomes, aucun défaut bloquant de sauvegarde ou d’extraction |
| Semaines 3–5 | Deux prototypes de missions, album, version iOS de test, essais sur appareils modestes | Progression et achats de test restaurables si activés. Vérifier l’autonomie et la mémoire sur 30 minutes |
| Semaines 6–8 | Lancement limité, deux variantes de page et une offre cosmétique | Étudier les cohortes J1 et J7, les désinstallations, les avis et les achats remboursés |
| Semaines 9–12 et au-delà | Analyse J30, correction des abandons, acquisition plafonnée | Élargir uniquement après validation de la marge et d’un rythme de production soutenable |

Propositions de seuils internes à réviser après le pilote, sans valeur de référence sectorielle ni garantie de classement. Viser 75 % de première mission terminée, 35 % de retour le lendemain, 15 % à J7 et 6 % à J30. Définir le retour comme une session le jour concerné parmi les nouveaux joueurs du jour zéro. Pour 1 000 joueurs et 15 % de retour observé, l’incertitude statistique approximative à 95 % est de ±2,2 points. Éviter de décider sur quelques achats.

Instrumenter ouverture du briefing, décollage, premier verrouillage, photo, extraction, cause d’échec, reprise, ouverture de galerie et achat confirmé. Mesurer les durées et les abandons par étape. Ne pas transmettre les PNG dans l’analytique. Vérifier les déclarations de confidentialité, les droits des modèles, noms, sons et polices et les parcours d’achat avant publication.

Tester un visuel de porte-avions en IR face à une poursuite de jour, avec la même promesse et le même budget. Comparer la conversion de la page puis la qualité des installations à J7. Utiliser les outils officiels [Apple Product Page Optimization](https://developer.apple.com/app-store/product-page-optimization/) et [Google Play Store Listing Experiments](https://play.google.com/console/about/store-listing-experiments/). Préparer textes et vidéos en français et en anglais à partir du jeu réel.

**Décisions du propriétaire.** Valider le territoire et le classement visé, le budget maximal de perte du pilote et le choix entre cosmétiques seuls ou cosmétiques avec extension. Aucun achat publicitaire, paiement ou envoi aux boutiques n’a été effectué.
