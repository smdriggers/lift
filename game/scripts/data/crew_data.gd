class_name CrewData
extends Resource

## AI crew tunables (DESIGN.md §8, IMPLEMENTATION.md §4.6). Starting values; bots move like
## players do (PlayerData) so neither out-runs the other on the same errand.

## Movement, m/s. Bots walk when idle and run (players' sprint is 6) when sent somewhere.
@export var walk_speed: float = 2.0
@export var run_speed: float = 4.5
@export var climb_speed: float = 1.6
## A hop over a gap (the keel hatches): seconds in the air and the arc's height, m.
@export var jump_time: float = 0.45
@export var jump_height: float = 0.35
@export var max_health: float = 100.0
@export var hit_radius: float = 0.32
