class_name TelegraphStation
extends Station

## Engine telegraph on the bridge (DESIGN.md §6.1). One per side: it sets the ORDER for both
## engine gondolas on that side. The gondolas acknowledge (EngineSim); the dial shows both.
## W / S move the handle one notch.

## -1 port, 1 starboard.
@export var side: int = -1
var order: int = EngineSim.DEFAULT_ORDER
@onready var _handle: Node3D = $Handle
@onready var _ack_needle: Node3D = $AckNeedle


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["order"])


func _apply(v: Variant) -> void:
	order = clampi(int(v), 0, EngineSim.SETTING_NAMES.size() - 1)


static func _angle_for(o: int) -> float:
	# ASTERN at the left, FLANK at the right of the dial.
	return lerpf(1.6, -1.6, float(o) / float(EngineSim.SETTING_NAMES.size() - 1))


func _process(_delta: float) -> void:
	_handle.rotation.z = _angle_for(order)
	var g := game()
	if g != null:
		_ack_needle.rotation.z = _angle_for(g.ship_controller.acknowledged_order(side))


func local_physics(_delta: float) -> void:
	var step := 0
	if Input.is_action_just_pressed("move_forward"):
		step = 1
	elif Input.is_action_just_pressed("move_back"):
		step = -1
	if step != 0:
		submit(clampi(order + step, 0, EngineSim.SETTING_NAMES.size() - 1))


func hud_text() -> String:
	var g := game()
	var ack := order
	if g != null:
		ack = g.ship_controller.acknowledged_order(side)
	return "%s   ordered %s   engines answer %s   [W/S move handle]" % [
		display_name.capitalize(), EngineSim.setting_name(order), EngineSim.setting_name(ack)]
