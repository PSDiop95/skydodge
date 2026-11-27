class_name CollisionLayers
extends RefCounted
## Couches de collision du projet (bits, 1 = couche 1). Seule source des valeurs :
## les noms lisibles sont aussi déclarés dans project.godot (layer_names/3d_physics).
##
## | Couche | Nom            | Contenu                         | Masque (détecte)  |
## |--------|----------------|---------------------------------|-------------------|
## | 1      | world          | décor solide (réservé)          | —                 |
## | 2      | player_hurtbox | zone d'impact de l'avion joueur | threats           |
## | 3      | threats        | missiles, drones                | — (passif)        |
## | 4      | countermeasures| leurres (réservé Phase 4)       | —                 |
##
## Seule la hurtbox du joueur surveille (monitoring) : une menace ne détecte rien
## elle-même, ce qui évite les doubles détections et les tests menace↔menace.

const WORLD: int = 1 << 0
const PLAYER_HURTBOX: int = 1 << 1
const THREATS: int = 1 << 2
const COUNTERMEASURES: int = 1 << 3
