class_name BallastStation
extends Station

## Bridge ballast panel (DESIGN.md §6.3): one toggle per water-ballast bag along the keel.
## Dropping a bag lightens the ship for good. A/D choose a bag, W releases it.

var _selected: int = 0
var _toggles: Array[Node3D] = []
var _levels: Array[MeshInstance3D] = []
var _select_mark: MeshInstance3D


static func make() -> BallastStation:
	var s := BallastStation.new()
	s.name = "Ballast"
	s.display_name = "the ballast panel"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.2, -0.05)
	interact_size = Vector3(0.9, 0.6, 0.3)
	stand_offset = Vector3(0.0, 0.0, 0.75)


func _bag_count() -> int:
	var g := game()
	if g != null and g.ship_controller != null:
		return g.ship_controller.net_ballast.size()
	return BuoyancyData.new().ballast_bag_count


func _build() -> void:
	var metal := GreyboxBuilder.make_material(Color(0.25, 0.27, 0.28), 0.8, 0.45)
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var water := GreyboxBuilder.make_material(Color(0.2, 0.45, 0.75), 0.0, 0.3)
	var art := StationArt.available()
	if art:
		# Modelled pedestal, panel, sight glasses and toggles (build_station_props.py).
		StationArt.add(self, "Ballast_body")
	else:
		_build_greybox_panel(metal)
	var n := BuoyancyData.new().ballast_bag_count
	for i: int in n:
		var x := -0.36 + 0.72 * float(i) / float(maxi(n - 1, 1))
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 1.1, -0.08)
		add_child(pivot)
		if not art or StationArt.add(pivot, "Ballast_toggle") == null:
			var handle := BoxMesh.new()
			handle.size = Vector3(0.03, 0.12, 0.03)
			var hmi := MeshInstance3D.new()
			hmi.mesh = handle
			hmi.position = Vector3(0.0, 0.06, 0.0)
			hmi.material_override = brass
			pivot.add_child(hmi)
		_toggles.append(pivot)
		var level := BoxMesh.new()
		level.size = Vector3(0.05, 0.18, 0.01)
		var lmi := MeshInstance3D.new()
		lmi.mesh = level
		lmi.position = Vector3(x, 1.32, -0.085)
		lmi.material_override = water
		add_child(lmi)
		_levels.append(lmi)
	var mark := BoxMesh.new()
	mark.size = Vector3(0.07, 0.015, 0.01)
	_select_mark = MeshInstance3D.new()
	_select_mark.mesh = mark
	_select_mark.material_override = GreyboxBuilder.make_material(Color(1.0, 0.8, 0.2), 0.0, 0.5)
	_select_mark.visible = false
	add_child(_select_mark)


func _build_greybox_panel(metal: Material) -> void:
	var panel := BoxMesh.new()
	panel.size = Vector3(0.9, 0.5, 0.06)
	var pmi := MeshInstance3D.new()
	pmi.mesh = panel
	pmi.position = Vector3(0.0, 1.2, -0.12)
	pmi.material_override = metal
	add_child(pmi)
	var post := BoxMesh.new()
	post.size = Vector3(0.14, 0.950, 0.1)
	var post_mi := MeshInstance3D.new()
	post_mi.mesh = post
	post_mi.position = Vector3(0.0, 0.475, -0.14)
	post_mi.material_override = metal
	add_child(post_mi)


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
	return false


func _apply(v: Variant) -> void:
	var g := game()
	if g != null:
		g.ship_controller.release_ballast(int(v))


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
		parts.append("[%s]" % t if i == _selected else " %s " % t)
	return "Ballast  %s   [A/D choose, W release]\n%s" % ["".join(parts), g.ship_controller.buoyancy_text()]
