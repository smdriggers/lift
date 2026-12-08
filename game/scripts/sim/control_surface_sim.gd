class_name ControlSurfaceSim
extends RefCounted

## Rudder and elevator damage (DESIGN.md §8 [Proposed]). Pure logic.
## Hits on a fin wear down its surface's health. A damaged surface gives less authority; at
## zero it gives none (it's shot away or its cables are cut) until repaired.

const RUDDER := 0
const ELEVATOR := 1
const NAMES := ["rudder", "elevator"]

var data: ControlSurfaceData
var health: PackedFloat32Array = PackedFloat32Array()


func _init(p_data: ControlSurfaceData = null) -> void:
	data = p_data if p_data != null else ControlSurfaceData.new()
	health = PackedFloat32Array([data.max_health, data.max_health])


func hit(i: int) -> void:
	health[i] = maxf(health[i] - data.damage_per_hit, 0.0)


## One repair step. Returns true if it restored anything.
func repair(i: int) -> bool:
	if health[i] >= data.max_health:
		return false
	health[i] = minf(health[i] + data.repair_amount, data.max_health)
	return true


## Fraction of the helmsman's input that reaches the ship.
func authority(i: int) -> float:
	if health[i] <= 0.0:
		return 0.0
	return lerpf(data.min_authority, 1.0, health[i] / data.max_health)
