class_name FighterWave
extends Node

## One wave of enemy fighters in a level (DESIGN.md §7.4). The level's waves are the children of
## its "Waves" node, sent in order: each comes `delay` seconds after the one before it has been
## shot down (the first, `delay` seconds after the start). WaveDirector sends them.

@export_range(1, 12) var fighters: int = 2
## Seconds after the previous wave is down (for the first wave: after the start).
@export var delay: float = 10.0
## How far from the ship they appear (m).
@export var distance: float = 2400.0
