class_name BombReleaseStation
extends Station

## Bomb release panel on the keel catwalk at the forward end of the bomb bay (DESIGN.md §7.5).
## S works the door lever (open / shut). A/D choose single, stick or salvo. W releases.
## Bombs only leave with the doors fully open. The host owns the racks (BombBaySim) and
## replicates which bombs are still aboard; each released bomb's weight leaves the ship at once.

enum Mode { SINGLE, STICK, SALVO }
const MODE_NAMES := ["Single", "Stick", "Salvo"]

var bay: BombBay
var sim: BombBaySim
## Replicated: 1 where a bomb still hangs, and the door lever.
var net_loaded: PackedByteArray = PackedByteArray()
var net_doors_open: bool = false
var _mode: int = Mode.SINGLE
## Door travel shown on this peer: the host's sim, or a local follower on clients.
var _door_shown: float = 0.0
var _lever: Node3D
## The mode selector knob (modelled art only), turned to the chosen mode.
var _selector: Node3D
var _lamps: Array[MeshInstance3D] = []
var _lamp_on: Material
var _lamp_off: Material


static func make() -> BombReleaseStation:
	var s := BombReleaseStation.new()
	s.name = "BombRelease"
	s.display_name = "the bomb release"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.2, -0.05)
	interact_size = Vector3(0.8, 0.6, 0.3)
	stand_offset = Vector3(0.0, 0.0, 0.7)
	sim = BombBaySim.new()
	net_loaded = sim.loaded.duplicate()


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["net_loaded", "net_doors_open"])


func _build() -> void:
	var metal := GreyboxBuilder.make_material(Color(0.25, 0.27, 0.28), 0.8, 0.45)
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var red := GreyboxBuilder.make_material(Color(0.7, 0.1, 0.08), 0.2, 0.5)
	_lamp_on = GreyboxBuilder.make_material(Color(0.95, 0.75, 0.25), 0.0, 0.4)
	(_lamp_on as StandardMaterial3D).emission_enabled = true
	(_lamp_on as StandardMaterial3D).emission = Color(1.0, 0.7, 0.2)
	_lamp_off = GreyboxBuilder.make_material(Color(0.12, 0.12, 0.12), 0.0, 0.6)
	var art := StationArt.available() and StationArt.mesh("BombRelease_body") != null
	if art:
		# Modelled pedestal, panel, rack diagram, quadrant and release button (build_station_props.py).
		StationArt.add(self, "BombRelease_body")
		_selector = Node3D.new()
		_selector.position = Vector3(-0.21, 1.32, -0.09)
		add_child(_selector)
		StationArt.add(_selector, "BombRelease_selector")
	else:
		_build_greybox_panel(metal)
	# A lamp per bomb, laid out as the racks are seen from the panel: port racks on the left.
	for s: int in sim.data.capacity():
		var rack := BombBaySim.rack_of(s)
		var x := -0.33 + 0.1 * float(rack) + 0.03 * float(BombBaySim.col_of(s)) + (0.08 if rack >= 2 else 0.0)
		var y := 1.1 + 0.05 * float(BombBaySim.row_of(s))
		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.022, 0.03, 0.01)
		lamp.mesh = lm
		lamp.position = Vector3(x, y, -0.085)
		add_child(lamp)
		_lamps.append(lamp)
	# Door lever on the right, release button below it.
	_lever = Node3D.new()
	_lever.position = Vector3(0.28, 1.25, -0.08)
	add_child(_lever)
	if art and StationArt.add(_lever, "BombRelease_lever") != null:
		return
	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.03, 0.16, 0.03)
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.08, 0.0)
	handle.material_override = brass
	_lever.add_child(handle)
	if art:
		return
	var button := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.035
	bm.bottom_radius = 0.035
	bm.height = 0.03
	button.mesh = bm
	button.rotation.x = PI * 0.5
	button.position = Vector3(0.28, 1.06, -0.08)
	button.material_override = red
	add_child(button)


func _build_greybox_panel(metal: Material) -> void:
	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.8, 0.5, 0.06)
	panel.mesh = pm
	panel.position = Vector3(0.0, 1.2, -0.12)
	panel.material_override = metal
	add_child(panel)
	var post := MeshInstance3D.new()
	var postm := BoxMesh.new()
	postm.size = Vector3(0.12, 0.95, 0.1)
	post.mesh = postm
	post.position = Vector3(0.0, 0.475, -0.14)
	post.material_override = metal
	add_child(post)


## Door travel on this peer, 0 shut .. 1 open.
func door_position() -> float:
	return sim.door if is_multiplayer_authority() else _door_shown


func loaded_count() -> int:
	var n := 0
	for b: int in net_loaded:
		n += b
	return n


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	sim.set_doors(net_doors_open)
	for s: int in sim.step(delta):
		if bay != null:
			bay.drop(s)
		var g := game()
		if g != null:
			g.ship_controller.drop_ordnance(sim.data.bomb_mass)
	if net_loaded != sim.loaded:
		net_loaded = sim.loaded.duplicate()


func _process(delta: float) -> void:
	_door_shown = move_toward(_door_shown, 1.0 if net_doors_open else 0.0, delta / maxf(sim.data.door_time, 0.01))
	var d := door_position()
	_lever.rotation.x = lerpf(0.6, -0.6, d)
	if _selector != null:
		_selector.rotation.z = [0.6, 0.0, -0.6][_mode]
	for s: int in _lamps.size():
		_lamps[s].material_override = _lamp_on if s < net_loaded.size() and net_loaded[s] != 0 else _lamp_off


func _mode_count() -> int:
	match _mode:
		Mode.STICK:
			return sim.data.stick_size
		Mode.SALVO:
			return sim.data.capacity()
	return 1


func local_input(event: InputEvent) -> bool:
	if event.is_action_pressed("move_left"):
		_mode = (_mode + MODE_NAMES.size() - 1) % MODE_NAMES.size()
		return true
	if event.is_action_pressed("move_right"):
		_mode = (_mode + 1) % MODE_NAMES.size()
		return true
	if event.is_action_pressed("move_back"):
		submit(-1)
		return true
	if event.is_action_pressed("move_forward"):
		submit(_mode_count())
		return true
	return false


## Host: -1 works the door lever; n > 0 releases n bombs.
func _apply(v: Variant) -> void:
	var n := int(v)
	if n < 0:
		net_doors_open = not net_doors_open
	else:
		sim.release(n)


## Host (and autotests): open or shut the doors.
func set_doors(open: bool) -> void:
	if is_multiplayer_authority():
		net_doors_open = open


## Host (and autotests): release n bombs.
func release(n: int) -> void:
	if is_multiplayer_authority():
		sim.release(n)


func _doors_text() -> String:
	var d := door_position()
	if d >= 0.999:
		return "OPEN"
	if d <= 0.001:
		return "SHUT"
	return "%s %d%%" % ["opening" if net_doors_open else "closing", int(d * 100.0)]


func hud_text() -> String:
	var g := game()
	if g == null:
		return ""
	var modes := PackedStringArray()
	for m: int in MODE_NAMES.size():
		var t: String = MODE_NAMES[m]
		if m == Mode.STICK:
			t += " of %d" % sim.data.stick_size
		modes.append("[%s]" % t if m == _mode else " %s " % t)
	var warn := "" if door_position() >= 0.999 else "   doors must be open to release"
	return "Bomb release  doors %s   bombs %d/%d   %s   [S doors, A/D mode, W release]%s\n%s" % [
		_doors_text(), loaded_count(), sim.data.capacity(), "".join(modes), warn, g.ship_controller.buoyancy_text()]
