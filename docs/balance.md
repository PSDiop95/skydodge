# SKY DODGE — Équilibrage (Phase 7, T7.7)

Outil : `tests/balance/balance_sim.gd` (rejoue de vraies parties de survie, 60 Hz simulés, graines fixes).
Commande : `build/balance/run.sh <sortie> <graines> <durée_s> [pols=a,b] [aam.turn_rate_degrees=70 …]`
(les surcharges s'appliquent en mémoire, sans toucher aux fichiers).

Pilotes automatiques : **passif** (aucune entrée), **circulaire** (virage serré permanent),
**lent** (réagit 0,9 s après l'apparition), **vif** (0,45 s). Les deux derniers esquivent perpendiculairement,
lâchent un leurre sous 2,2 s et esquivent sous 0,55 s. Ce sont des pilotes à information parfaite : un humain
fera moins bien (essais scriptés sur SM-A235F, entrées aveugles : fin de partie à 36–41 s).

## Constat initial (6 graines, 240 s max)

| Pilote | Vie moy. | Impacts | Niveau | Crédits |
|---|---|---|---|---|
| passif | 20,9 s | 23 | 1 | 50 |
| circulaire | **240 s (plafond, 6/6)** | **0** | 5 | 250 |
| lent | 240 s (6/6) | 3 | 5 | 250 |
| vif | 240 s (6/6) | 0 | 5 | 250 |

Problèmes : (1) le virage serré permanent évite 100 % des menaces (point ouvert depuis la Phase 5) ;
(2) aucune différence de niveau entre pilotes ; (3) récompenses au plafond à 4 min sans effort.
Réaction offerte à l'apparition : air-air ≥ 4,0 s, drone ≥ 4,2 s, sol-air ≥ 7,4 s (généreux, inchangé).

## Essais comparatifs (surcharges en mémoire, 4 graines, 180 s)

| Variante | circulaire | lent | vif |
|---|---|---|---|
| Cônes seuls (AAM 110°, SAM 150°, drone 120°) | 57 s | 180 s (4/4) | 180 s (4/4) |
| **+ virages AAM/SAM 70°/s, drone 90°/s (retenue)** | **29 s** | 180 s (4/4) | 162 s |
| + AAM 90°/s, vitesse 50 | 28 s | 154 s | 143 s |
| + virages 130/120/120°/s | 29 s | 167 s | 167 s |

Un premier lot d'essais était invalide (les surcharges étaient libérées du cache avant la partie) : refait après correction.
Intervalles ×0,8 et plafond +1 (300 s, 6 graines) : sans effet net sur ces pilotes (bruit), **non retenus**.

## Valeurs modifiées (`resources/enemies/*.tres`)

| Menace | `lock_cone_degrees` | `turn_rate_degrees` |
|---|---|---|
| Missile air-air | 60 → **110** | 40 → **70** |
| Missile sol-air | 120 → **150** | 45 → **70** |
| Drone kamikaze | 75 → **120** | 70 → **90** |

Non modifiés : vitesses, dégâts, résistance (100), intervalles et plafonds des 5 paliers, boost, leurres, esquive, économie.

## Résultat (6 graines, 240 s max)

| Pilote | Vie moy. | Impacts | Niveau | Crédits |
|---|---|---|---|---|
| passif | 20,9 s | 24 | 1 | 50 |
| circulaire | **28,9 s** | 18 | 1 | 50 |
| lent | 214 s (4/6 au plafond, min 160 s) | 12 | 5 | 225 |
| vif | 239 s (5/6) | 12 | 5 | 246 |

Impacts par tranche de 30 s (pilote lent) : 0, 2, 0, 4, 1, 3, 1, 1 — aucun impact pendant les 30 premières secondes ; les impacts apparaissent après 30 s et se répartissent sur la suite.

## Effets de bord et limites

- **Changement d'identité de l'évitement** : le virage seul ne « sème » plus le missile (cône élargi) ; les parades sont le leurre, l'esquive et le demi-tour (démi-tour validé par `pursuit_scenarios`, scénario E). Test H mis à jour en conséquence (justifié dans le fichier).
- Les pilotes experts atteignent encore le plafond de 240 s : la montée de difficulté tardive reste douce pour eux. Piste non retenue faute de preuve : plafond +1 au palier 4-5. À réévaluer avec de vrais joueurs.
- Récompenses : plafond de 250 crédits atteint vers 240 s de survie ; un joueur moyen (30–60 s) reçoit 50–100 : cohérent, inchangé.
- Aucune mesure sur joueurs humains : **à valider en essai manuel sur appareil.**
