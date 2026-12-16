class_name DebugTools
extends Node

## In-game debug keys (IMPLEMENTATION.md §14):
## - F1: enemy fighters on/off (host only). Off also removes the fighters in the air.
## - F2: outside orbit camera. Mouse orbits the ship, the wheel zooms, F2 again returns.
##   The keys still work: walk, or work the station you're at (helm, telegraphs, bomb release,
##   a gun's trigger) and watch the ship answer from outside. The mouse stays with the camera.
## - F3: hide/show the HUD.

const ORBIT_TARGET := Vector3(0.0, 6.0, 0.0)
const ORBIT_MIN := 20.0
const ORBIT_MAX := 600.0
const ORBIT_SENSITIVITY := 0.005

var game: Game
var _orbit: Camera3D
var _yaw: float = -2.4
var _pitch: float = -0.25
var _distance: float = 180.0


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_F1:
			toggle_fighters()
		KEY_F2:
			toggle_orbit()
		KEY_F3:
			game.hud.visible = not game.hud.visible
		_:
			return
	get_viewport().set_input_as_handled()


## Host: fighters on or off. Turning them off clears the sky too.
func toggle_fighters() -> void:
	if not multiplayer.is_server():
		return
	game.waves.enabled = not game.waves.enabled
	if not game.waves.enabled:
		for f: Node in game.enemies.get_children():
			f.queue_free()


func fighters_on() -> bool:
	return game.waves.enabled


func orbiting() -> bool:
	return _orbit != null


func toggle_orbit() -> void:
	var p := game.local_player()
	if _orbit != null:
		_orbit.queue_free()
		_orbit = null
		if p != null:
			var cam := p.station.get_view_camera() if p.station != null else null
			if cam != null:
				cam.current = true
			else:
				p.camera.current = true
		return
	_orbit = Camera3D.new()
	_orbit.name = "DebugOrbitCamera"
	_orbit.far = 20000.0
	game.add_child(_orbit)
	_orbit.current = true
	_place_orbit()


func _input(event: InputEvent) -> void:
	if _orbit == null:
		return
	var mm := event as InputEventMouseMotion
	if mm != null:
		_yaw -= mm.relative.x * ORBIT_SENSITIVITY
		_pitch = clampf(_pitch - mm.relative.y * ORBIT_SENSITIVITY, -1.45, 1.45)
		_place_orbit()
		get_viewport().set_input_as_handled()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(_distance * 0.9, ORBIT_MIN)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(_distance * 1.1, ORBIT_MAX)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_place_orbit()
		get_viewport().set_input_as_handled()


## The camera lives in ship space, so it rides along with the ship.
func _place_orbit() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	_orbit.position = ORBIT_TARGET + dir * _distance
	_orbit.look_at(ORBIT_TARGET, Vector3.UP)


## For the HUD status line.
func status_text() -> String:
	var fighters := ("ON" if fighters_on() else "OFF") if multiplayer.is_server() else "host only"
	var hour := game.net_sky.x
	var clock := "%02d:%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]
	return "Debug  F1 fighters %s   F2 outside view %s   F3 hide HUD   sky %s  cloud %.2f  storm %.2f" % [fighters, "ON (mouse orbits, wheel zooms)" if orbiting() else "off", clock, game.net_sky.y, game.net_sky.z]
