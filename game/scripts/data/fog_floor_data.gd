class_name FogFloorData
extends Resource

## Fog floor rules (DESIGN.md §6.5). Starting values.

## Seconds the ship can spend with its lowest point in the fog before it is lost.
@export var countdown: float = 60.0
## Countdown seconds regained per second once clear of the fog.
@export var recover_rate: float = 1.0
