class_name EngineStation
extends Station

## The engine controls in an engine gondola (DESIGN.md §5.2, §6.1). The telegraph repeater
## shows the bridge's ORDER (red pointer). The crew answer with the reply handle (W / S, one
## notch at a time); the gondola's engines then run to the acknowledged setting.
## A tachometer shows the gondola's throttle.

## Which engine gondola (0-3).
@export var index: int = 0
@onready var _order_needle: Node3D = $OrderNeedle
@onready var _reply_handle: Node3D = $ReplyHandle
@onready var _tacho: Gauge = $Tachometer


## Dial angle for a telegraph setting: ASTERN at lower left round to FLANK at lower right.
static func setting_angle(setting: int) -> float:
	var n := EngineSim.SETTING_NAMES.size()
	return deg_to_rad(120.0) - deg_to_rad(240.0) * float(setting) / float(n - 1)


func _process(_delta: float) -> void:
	var g := game()
	if g == null or g.ship_controller == null:
		return
	var sc := g.ship_controller
	_order_needle.rotation.z = setting_angle(sc.ordered_setting(index))
	_reply_handle.rotation.z = setting_angle(sc.reply_setting(index))
	_tacho.set_fraction(absf(sc.engine_throttle(index)))


func local_input(event: InputEvent) -> bool:
	var g := game()
	if g == null:
		return false
	var reply := g.ship_controller.reply_setting(index)
	if event.is_action_pressed("move_forward"):
		submit(mini(reply + 1, EngineSim.SETTING_NAMES.size() - 1))
		return true
	if event.is_action_pressed("move_back"):
		submit(maxi(reply - 1, 0))
		return true
	return false


func _apply(v: Variant) -> void:
	var g := game()
	if g != null:
		g.ship_controller.set_engine_reply(index, int(v))


func hud_text() -> String:
	var g := game()
	if g == null:
		return ""
	var sc := g.ship_controller
	var order := sc.ordered_setting(index)
	var reply := sc.reply_setting(index)
	var state := "ANSWERED" if order == reply else "ORDER %s - answer it!" % EngineSim.setting_name(order)
	return "Gondola %d   bridge orders %s   reply %s   throttle %d%%   %s   [W/S move the reply handle]" % [
		index + 1, EngineSim.setting_name(order), EngineSim.setting_name(reply), int(sc.engine_throttle(index) * 100.0), state]
