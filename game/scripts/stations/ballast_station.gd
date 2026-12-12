class_name BallastStation
extends Station

## Bridge ballast panel (DESIGN.md §6.2-6.3): one toggle per water-ballast bag along the keel.
## A/D choose a bag, W releases it (it drains in seconds), S sends the engines' recovered water
## into it (it refills over minutes, only while the engines run); S on the same bag stops that.
## Submitted values: bag >= 0 releases it, -(bag + 1) fills it.

var _selected: int = 0
var _toggles: Array[Node3D] = []
var _levels: Array[MeshInstance3D] = []
@onready var _select_mark: MeshInstance3D = $SelectMark


func _bag_count() -> int:
	var g := game()
	if g != null and g.ship_controller != null:
		return g.ship_controller.net_ballast.size()
	return BuoyancyData.new().ballast_bag_count


func _ready() -> void:
	# A toggle (Toggle_i) and sight-glass level (Level_i) per bag, in bag order.
	var i := 0
	while has_node("Toggle_%d" % i):
		_toggles.append(get_node("Toggle_%d" % i) as Node3D)
		_levels.append(get_node("Level_%d" % i) as MeshInstance3D)
		i += 1
	super()


func _process(_delta: float) -> void:
	var g := game()
	if g == null or g.ship_controller == null:
		return
	var bags := g.ship_controller.net_ballast
	var full := g.ship_controller.buoyancy_data.ballast_bag_mass
	for i: int in mini(bags.size(), _toggles.size()):
		var f := clampf(bags[i] / full, 0.0, 1.0)
		_levels[i].scale.y = maxf(f, 0.01)
		_levels[i].position.y = 1.23 + 0.09 * f
		if i == g.ship_controller.net_fill_bag and f < 0.999:
			_toggles[i].rotation.x = -PI * 0.25 # pushed up: filling
		else:
			_toggles[i].rotation.x = 0.0 if f >= 0.999 else PI * 0.6 # thrown down towards the user
	var mine := g.local_player() != null and g.local_player().station == self
	_select_mark.visible = mine
	if mine and _selected < _toggles.size():
		_select_mark.position = _toggles[_selected].position + Vector3(0.0, -0.05, 0.02)


func local_input(event: InputEvent) -> bool:
	var n := _bag_count()
	if event.is_action_pressed("move_left"):
		_selected = (_selected - 1 + n) % n
		return true
	if event.is_action_pressed("move_right"):
		_selected = (_selected + 1) % n
		return true
	if event.is_action_pressed("move_forward"):
		submit(_selected)
		return true
	if event.is_action_pressed("move_back"):
		submit(-(_selected + 1))
		return true
	return false


func _apply(v: Variant) -> void:
	var g := game()
	if g == null:
		return
	var n := int(v)
	if n >= 0:
		g.ship_controller.release_ballast(n)
	else:
		g.ship_controller.fill_ballast(-n - 1)


func hud_text() -> String:
	var g := game()
	if g == null:
		return ""
	var bags := g.ship_controller.net_ballast
	var parts := PackedStringArray()
	for i: int in bags.size():
		var data := g.ship_controller.buoyancy_data
		var where := "fwd" if i < data.ballast_bag_z.size() and data.ballast_bag_z[i] < 0.0 else "aft"
		var t := "%d %s:%3d%%" % [i + 1, where, int(bags[i] / data.ballast_bag_mass * 100.0)]
		if i == g.ship_controller.net_fill_bag:
			t += " FILLING"
		parts.append("[%s]" % t if i == _selected else " %s " % t)
	return "Ballast  %s   [A/D choose, W release, S refill from the engines]\n%s" % ["".join(parts), g.ship_controller.buoyancy_text()]
