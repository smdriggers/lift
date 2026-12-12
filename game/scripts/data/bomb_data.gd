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
## Every island has a painted target ring (DESIGN.md §7.5). A bomb landing within this of
## a ring's centre strikes it, m.
@export var target_radius: float = 30.0

@export_group("AI bomb aimer")
## The AI aimer opens the doors when an unstruck target ring is this close (horizontally), m.
@export var aimer_open_range: float = 1500.0
## It drops a bomb when the crosshairs are within this fraction of a ring's radius of its centre.
@export var aimer_release_fraction: float = 0.6
## After dropping on a ring it waits this long past the bomb's fall before trying it again, s.
@export var aimer_retry_after_fall: float = 2.0

@export_group("Release")
## Clamshell doors, shut to fully open (or back), s.
@export var door_time: float = 3.0
## Time between bombs in a stick, s.
@export var stick_interval: float = 0.35
## Bombs in a stick.
@export var stick_size: int = 6

@export_group("Look")
## A falling bomb trails smoke so its fall reads from the ship: seconds between puffs (0: none).
@export var trail_interval: float = 0.1
## How long each trail puff hangs in the air, s.
@export var trail_life: float = 3.5
## A bright spotting flare at a falling bomb's tail.
@export var tail_flare: bool = true


func capacity() -> int:
	return racks * bombs_per_rack


## Mass of a full load, kg.
func load_mass() -> float:
	return float(capacity()) * bomb_mass
