class_name FighterBase
extends Node3D

## An enemy airfield on an island (DESIGN.md §7.4, IMPLEMENTATION.md §15, levels). Put it on the
## island's top, where the fighters take off; its BombTarget child is the airfield to bomb, which
## stops it (FighterBaseSim). The host's WaveDirector runs it. The chart marks it.

## Fighters in each squadron it sends.
@export_range(1, 12) var squadron: int = 3
## How many squadrons it can send in all.
@export_range(1, 20) var sorties: int = 3
## It scrambles when the ship comes within this distance (m, horizontal).
@export var scramble_range: float = 8000.0
## Seconds after a squadron is shot down before it sends the next.
@export var rearm_time: float = 90.0


func sim() -> FighterBaseSim:
	return FighterBaseSim.new(squadron, sorties, scramble_range, rearm_time)


## The airfield's target, if it has one.
func airfield() -> BombTarget:
	for n: Node in find_children("*", "BombTarget", true, false):
		return n as BombTarget
	return null
