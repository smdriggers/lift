class_name ControlSurfaceData
extends Resource

## Rudder and elevator damage and repair (DESIGN.md §8 [Proposed]). Starting values.

@export var max_health: float = 100.0
## Damage from one round hitting a fin or its control surface.
@export var damage_per_hit: float = 5.0
## Authority left just before the surface is shot away, and at full health.
@export var min_authority: float = 0.3
## Seconds of holding E at the cable quadrant for one repair step, and the health it restores.
@export var repair_time: float = 3.0
@export var repair_amount: float = 25.0
## Largest deflection of a rudder or elevator, for the visuals.
@export var max_deflection_deg: float = 25.0
