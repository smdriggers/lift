class_name PlayerData
extends Resource

## Crew-member tunables (DESIGN.md §4.4 / §4.9). Starting values.

## Movement, m/s. DESIGN.md §5.1: walking is the reference jog of 6.6 ft/s (2 m/s), so the
## full keel takes about 103 s; a sprint covers it in about half a minute.
@export var walk_speed: float = 2.0
@export var sprint_speed: float = 6.0
@export var climb_speed: float = 1.6
@export var jump_velocity: float = 3.2
@export var max_health: float = 100.0
## Seconds between being killed and respawning on the keel amidships.
@export var respawn_delay: float = 8.0
## Hit spheres along the body (feet origin, ship space), radius in m.
@export var hit_radius: float = 0.32
