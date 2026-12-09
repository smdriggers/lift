class_name FogFloorSim
extends RefCounted

## The fog-floor countdown (DESIGN.md §6.5). Pure logic: no Node dependencies.
## While the ship's lowest point is below the fog the clock runs down; clear of the fog it
## recovers at recover_rate. At zero the ship is lost, and stays lost.

var data: FogFloorData
var time_left: float
var in_fog: bool = false
var lost: bool = false


func _init(p_data: FogFloorData = null) -> void:
	data = p_data if p_data != null else FogFloorData.new()
	time_left = data.countdown


func step(dt: float, lowest_altitude: float, fog_altitude: float) -> void:
	if lost:
		return
	in_fog = lowest_altitude < fog_altitude
	if in_fog:
		time_left = maxf(time_left - dt, 0.0)
		if time_left <= 0.0:
			lost = true
	else:
		time_left = minf(time_left + data.recover_rate * dt, data.countdown)
