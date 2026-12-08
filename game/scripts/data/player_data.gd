class_name PlayerData
extends Resource

## Crew-member tunables (DESIGN.md §4.4 / §4.9). Starting values.

@export var max_health: float = 100.0
## Seconds between being killed and respawning on the keel amidships.
@export var respawn_delay: float = 8.0
## Hit spheres along the body (feet origin, ship space), radius in m.
@export var hit_radius: float = 0.32
## Wounds (DESIGN.md §8 [Proposed]): below this fraction of health a crew member is wounded,
## moves at wounded_speed_factor and can't sprint, until treated at the medical locker.
@export var wounded_threshold: float = 0.4
@export var wounded_speed_factor: float = 0.65
## Seconds of holding E at the medical locker for one treatment, and the health it restores.
@export var treat_time: float = 2.5
@export var treat_amount: float = 35.0
