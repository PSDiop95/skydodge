class_name FlareProfile
extends Resource
## Réglages des leurres thermiques (données uniquement). Valeurs initiales validées le 2026-11-27.
## Les conditions de détournement (portée, cône) sont celles du ThreatProfile de chaque missile.

## Stock maximal de leurres.
@export_range(1, 20, 1) var max_stock: int = 3
## Temps de recharge d'un leurre (s).
@export_range(0.1, 120.0, 0.1) var recharge_interval: float = 6.0
## Durée de vie d'un leurre largué (s). À sa disparition, le missile détourné reprend sa poursuite.
@export_range(0.1, 10.0, 0.1) var lifetime: float = 2.5
## Vitesse d'éjection (m/s) dans le repère de TRAJECTOIRE de l'avion (X droite, Y haut,
## Z arrière), vers l'arrière et le bas. Avec `inherit_velocity`, règle la
## dérive du leurre derrière l'avion : trop rapide, il sort du champ de la caméra.
@export var eject_velocity: Vector3 = Vector3(0.0, -1.0, 0.5)
## Part de la vitesse de l'avion conservée par le leurre au largage (0..1).
@export_range(0.0, 1.0, 0.01) var inherit_velocity: float = 1.0
## Point de largage dans le repère de trajectoire de l'avion (m) : sous le fuselage,
## pour ne pas masquer l'avion.
@export var eject_offset: Vector3 = Vector3(0.0, -0.8, 0.5)
## Gravité appliquée au leurre (m/s²).
@export_range(0.0, 30.0, 0.1) var gravity: float = 1.5
## Distance à laquelle un missile détourné explose sur le leurre (m).
@export_range(0.1, 20.0, 0.1) var detonation_radius: float = 3.0
