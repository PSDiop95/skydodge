# SKY DODGE V2 : « Voir sans être vu »

Décision du propriétaire, le 24 décembre 2026 : faire de SKY DODGE le meilleur jeu d'aviation d'espionnage, avec carte blanche sur le code et les règles. La survie aérienne reste la sanction. L'infiltration devient le cœur du jeu.

## 1. Constat sur l'existant

| Constat | Preuve | Conséquence pour le joueur |
|---|---|---|
| Une mission dure 22 à 37 s | Simulations de `docs/operations.md` | Pas de montée en tension |
| Environ 500 m de mer vide autour du départ | `OceanLayout.CLEAR_RADIUS` | Rien à faire pendant l'approche |
| La couverture radar est invisible | `radar_watch.gd` calcule un rayon jamais dessiné | La détection paraît arbitraire |
| Une mission réussie n'a plus d'intérêt | Prime unique, aucune note | Aucune raison de rejouer |
| Un seul avion, une seule amélioration | `aircraft_catalog.tres` | Rien à convoiter |
| Cinq statistiques sur six sans effet | Commentaire de `AircraftDefinition` | L'atelier promet ce qu'il ne fait pas |
| Aucune raison de revenir demain | Pas de contenu daté | Rétention J1 fragile |
| Hangar vide, HUD en rectangles, pas de mise en scène | Captures du 24 décembre | Première impression de prototype |
| Volumes et inversion codés mais sans écran | `AudioManager`, `invert_vertical` | Réglages inaccessibles |

## 2. Liste V2

Priorité A : ce qui change le jeu. B : ce qui l'enrichit. C : après validation sur de vrais joueurs.

### Espionnage

| Réf. | Élément | Priorité | État |
|---|---|---|---|
| E1 | Nappe radar visible à 65 m d'altitude : passer dessous ou être vu | A | Fait |
| E2 | Bouées radar sur le trajet, à contourner ou à survoler au ras de l'eau | A | Fait |
| E3 | Drones sentinelles avec projecteur visible | A | Fait |
| E4 | Écoute : rester près d'un navire pour intercepter sa transmission | A | Fait |
| E5 | Filature : suivre un avion courrier sans entrer dans son champ de vision | A | Fait |
| E6 | Signaux à intercepter le long du trajet | A | Fait |
| E7 | Campagne portée de cinq à huit chapitres, avec final | A | Fait |
| E8 | Radar de bord : cible, zones, menaces, retour | A | Fait |
| E9 | Radio de mission : ordres, conseils au bon moment, ennemi qui réagit | A | Fait |
| E10 | Choix de fin et embranchements de campagne | C | Non commencé |
| E11 | Comparaison de deux clichés, faux convoi | C | Non commencé |

### Sensations

| Réf. | Élément | Priorité | État |
|---|---|---|---|
| S1 | Frôlement et esquive parfaite : ralenti bref, combo jusqu'à ×5 | A | Fait |
| S2 | Rase-mer récompensé, ombre de l'avion sur l'eau pour juger l'altitude | A | Fait |
| S3 | Plan d'ouverture et plan d'exfiltration | A | Fait |
| S4 | Secousses de caméra, onde de choc du boost, flamme à plusieurs couches | A | Fait |
| S5 | Ambiances : aube, crépuscule, nuit étoilée, orage | A | Fait |
| S6 | Musique d'infiltration qui bascule à l'interception, vibrations | A | Fait |
| S7 | Second théâtre d'opérations (montagnes ou désert) | C | Non commencé |

### Rétention

| Réf. | Élément | Priorité | État |
|---|---|---|---|
| R1 | Trois médailles par mission : Objectif, Fantôme, Signaux | A | Fait |
| R2 | Contrat du jour, différent chaque jour, avec série de jours | A | Fait |
| R3 | Flotte de quatre avions aux silhouettes et styles distincts | A | Fait |
| R4 | Statistiques et améliorations qui agissent réellement en vol | A | Fait |
| R5 | Grades et livrées gagnés en jouant | B | Fait |
| R6 | Prochain objectif affiché après chaque vol | A | Fait |
| R7 | Classements, sauvegarde en ligne, saisons | C | Hors périmètre : exige un serveur |

### Confort et technique

| Réf. | Élément | Priorité | État |
|---|---|---|---|
| T1 | Hangar refait, navigation par onglets, réglages | A | Fait |
| T2 | Textes de campagne dans les ressources, plus dans l'interface | B | Fait |
| T3 | Sauvegardes existantes conservées sans migration destructive | A | Fait |
| T4 | Suite de tests lancée en parallèle | B | Fait |
| T5 | Mesure sur Galaxy A23 | A | Fait |
| T6 | Version de distribution signée, iOS, tests sur plusieurs téléphones | C | Décision du propriétaire |

## 3. Règles retenues

- Aucun serveur, aucun achat, aucune publicité dans la V2.
- Rien ne se perd : manquer un jour remet la série à un, sans retirer de récompense.
- Aucun avion n'est vendu contre de l'argent réel. Les avions demandent des médailles et des crédits.
- Le F-16 garde exactement ses valeurs actuelles. Il reste la référence d'équilibrage.
- Ralentis et vibrations sont désactivables.
