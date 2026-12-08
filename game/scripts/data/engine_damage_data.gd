class_name EngineDamageData
extends Resource

## Engine damage, fire and repair tunables (DESIGN.md §8 [Proposed]). Starting values.

@export var max_health: float = 100.0
## Damage to an engine from one round that hits its gondola.
@export var damage_per_hit: float = 4.0
## Below this fraction of health, each hit may set the engine on fire.
@export var fire_threshold: float = 0.6
@export var fire_chance_per_hit: float = 0.12
## Health lost per second while burning.
@export var fire_damage_rate: float = 3.0
## Seconds of holding E to put a fire out.
@export var extinguish_time: float = 3.0
## Seconds of holding E for one repair step, and how much health it restores.
@export var repair_time: float = 3.0
@export var repair_amount: float = 25.0
## Power at zero health (just before the engine stops) and at full health.
@export var min_power: float = 0.4
