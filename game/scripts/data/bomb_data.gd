class_name BombData
extends Resource

## Tunables for the bomb bay and its bombs (DESIGN.md §7.5, IMPLEMENTATION.md §4.8). Starting
## values. The standard bomb is a WW2-style 250 lb general-purpose bomb.

@export_group("Load")
## Four racks, two each side of the keel catwalk, six bombs each (DESIGN.md §7.5).
@export var racks: int = 4
@export var bombs_per_rack: int = 6
## One bomb, kg (250 lb).
@export var bomb_mass: float = 113.0

@export_group("Bomb")
@export var bomb_length: float = 1.2
@export var bomb_radius: float = 0.14
## Quadratic drag, 1/m: a = -k |v| v. 1.6e-4 gives a terminal velocity of about 250 m/s.
@export var drag: float = 1.6e-4
## A bomb that hasn't hit anything after this long is dropped from the simulation, s.
@export var fall_life: float = 120.0

@export_group("Targets")
## Painted target rings on the islands nearest the start (DESIGN.md §7.5 [Proposed]).
@export var target_count: int = 6
## A bomb landing within this of a ring's centre strikes it, m.
@export var target_radius: float = 30.0
## Only islands at least this wide get a ring, m.
@export var target_min_island_radius: float = 60.0

@export_group("Release")
## Clamshell doors, shut to fully open (or back), s.
@export var door_time: float = 3.0
## Time between bombs in a stick, s.
@export var stick_interval: float = 0.35
## Bombs in a stick.
@export var stick_size: int = 6


func capacity() -> int:
	return racks * bombs_per_rack


## Mass of a full load, kg.
func load_mass() -> float:
	return float(capacity()) * bomb_mass
