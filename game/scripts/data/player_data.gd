class_name PlayerData
extends Resource

## Crew-member tunables (DESIGN.md §4.4 / §4.9). Starting values.

@export var max_health: float = 100.0
## Seconds between being killed and respawning on the keel amidships.
@export var respawn_delay: float = 8.0
## Hit spheres along the body (feet origin, ship space), radius in m.
@export var hit_radius: float = 0.32
