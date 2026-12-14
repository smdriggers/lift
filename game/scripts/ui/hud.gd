class_name Hud
extends CanvasLayer

## Prototype HUD: session/ship/combat status, station prompts and readouts, a crosshair,
## hit markers, and the optional lead-assist reticle (L, off by default: DESIGN.md §7.2).

const HIT_MARKER_TIME := 0.15
const KILL_MARKER_TIME := 0.6

var game: Game
var lead_assist: bool = false
var _status: Label
var _station: Label
var _panel: Label
var _overlay: Control
var _hit_time: float = 0.0
var _kill_time: float = 0.0


func _ready() -> void:
	_status = _label(Vector2(14.0, 10.0))
	_station = _label(Vector2(14.0, 0.0))
	_station.anchor_top = 1.0
	_station.anchor_bottom = 1.0
	_station.offset_top = -90.0
	# Big readouts a station draws beside the view (the comms panel's crew roster), monospaced.
	_panel = _label(Vector2(0.0, 0.0))
	_panel.anchor_left = 0.55
	_panel.anchor_top = 0.22
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Courier New", "monospace"])
	_panel.add_theme_font_override("font", mono)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	game.hit_confirmed.connect(_on_hit)


func _label(pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _on_hit(killed: bool) -> void:
	_hit_time = HIT_MARKER_TIME
	if killed:
		_kill_time = KILL_MARKER_TIME


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_lead_assist"):
		lead_assist = not lead_assist


func _process(delta: float) -> void:
	_hit_time = maxf(0.0, _hit_time - delta)
	_kill_time = maxf(0.0, _kill_time - delta)
	if game == null:
		return
	_status.text = game.status_text()
	var p := game.local_player()
	var lines := PackedStringArray()
	if p != null and p.station != null:
		lines.append(p.station.hud_text())
		lines.append("E  leave station")
	elif p != null and p.focus != null:
		lines.append("E  %s" % p.focus.prompt_text())
	elif p != null and p.focus_hold != null:
		lines.append(p.hold_text())
	else:
		lines.append("WASD move  Shift sprint  Space jump  E use  Esc free mouse   Ladders: W climbs, look down + W descends")
	if p != null:
		lines.append("Health %d   L  lead assist %s" % [ceili(p.vitals.health), "ON" if lead_assist else "OFF"])
	else:
		lines.append("L  lead assist %s" % ("ON" if lead_assist else "OFF"))
	_station.text = "\n".join(lines)
	var has_panel := p != null and p.station != null and p.station.has_method(&"panel_text")
	_panel.text = str(p.station.call(&"panel_text")) if has_panel else ""
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	var size := _overlay.size
	var c := size * 0.5
	var p := game.local_player() if game != null else null
	var turret: TurretStation = null
	if p != null and p.station is TurretStation:
		turret = p.station as TurretStation
	if turret != null:
		# Ring sight.
		_overlay.draw_arc(c, 26.0, 0.0, TAU, 48, Color(1, 1, 1, 0.75), 1.5)
		_overlay.draw_line(c + Vector2(-40, 0), c + Vector2(-10, 0), Color(1, 1, 1, 0.75), 1.5)
		_overlay.draw_line(c + Vector2(10, 0), c + Vector2(40, 0), Color(1, 1, 1, 0.75), 1.5)
		_overlay.draw_line(c + Vector2(0, 10), c + Vector2(0, 30), Color(1, 1, 1, 0.75), 1.5)
		if lead_assist:
			_draw_lead_markers(turret)
	else:
		_overlay.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, 0.8))
	if _hit_time > 0.0 or _kill_time > 0.0:
		var col := Color(1.0, 0.25, 0.2) if _kill_time > 0.0 else Color(1, 1, 1)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_overlay.draw_line(c + d * 8.0, c + d * 16.0, col, 2.0)
	_draw_fog_warning(size)
	if p != null and p.is_dead():
		var font := ThemeDB.fallback_font
		var text := "YOU WERE KILLED  -  respawning on the keel in %d s" % p.vitals.respawn_in
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		_overlay.draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 0.0, 0.0, 0.35))
		_overlay.draw_string_outline(font, Vector2((size.x - w) * 0.5, size.y * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, Color(0, 0, 0, 0.8))
		_overlay.draw_string(font, Vector2((size.x - w) * 0.5, size.y * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1.0, 0.85, 0.8))
	if _kill_time > 0.0:
		var font := ThemeDB.fallback_font
		_overlay.draw_string(font, c + Vector2(-24, -40), "KILL", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.3, 0.25))


## The sortie's banner: the win, the loss in the fog, or the fog countdown.
func _draw_fog_warning(size: Vector2) -> void:
	var sc := game.ship_controller
	var font := ThemeDB.fallback_font
	var text := ""
	var col := Color(1.0, 0.35, 0.25)
	if game.net_outcome == Game.Outcome.WON:
		text = "OBJECTIVE DESTROYED  -  MISSION COMPLETE"
		col = Color(0.55, 1.0, 0.5)
	elif sc.net_ship_lost:
		text = "SHIP LOST IN THE FOG  -  MISSION FAILED"
	elif sc.net_in_fog:
		text = "IN THE FOG  -  CLIMB OUT  %d s" % ceili(sc.net_fog_time_left)
	elif sc.net_fog_time_left < sc.fog_data.countdown - 0.5:
		text = "clear of the fog  -  clock recovering  %d s" % ceili(sc.net_fog_time_left)
		col = Color(1.0, 0.85, 0.4)
	if text == "":
		return
	var fs := 30
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2((size.x - w) * 0.5, size.y * 0.22)
	_overlay.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
	_overlay.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Lead-assist: a diamond where to aim for each fighter in front of the gun.
func _draw_lead_markers(turret: TurretStation) -> void:
	var cam := turret.get_view_camera()
	var sc := game.ship_controller
	var muzzle := turret.muzzle_world_position()
	var root := ShipFrame.world_root_transform(sc.display_pose)
	for f: Fighter in game.alive_fighters():
		if f.position.distance_to(muzzle) > 1500.0:
			continue
		var dir := Ballistics.lead_direction(muzzle, sc.net_velocity, f.position, f.net_velocity, turret.gun.muzzle_velocity, turret.gun.drag)
		var aim_scene := root * (muzzle + dir * 300.0)
		if cam.is_position_behind(aim_scene):
			continue
		var s := cam.unproject_position(aim_scene)
		var pts := PackedVector2Array([s + Vector2(0, -7), s + Vector2(7, 0), s + Vector2(0, 7), s + Vector2(-7, 0), s + Vector2(0, -7)])
		_overlay.draw_polyline(pts, Color(1.0, 0.85, 0.3, 0.9), 1.5)
