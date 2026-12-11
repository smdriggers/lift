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
@onready var _lever: Node3D = $DoorLever
## The mode selector knob (modelled art only), turned to the chosen mode.
@onready var _selector: Node3D = get_node_or_null("Selector")
var _lamps: Array[MeshInstance3D] = []
var _lamp_on: Material
var _lamp_off: Material


func _init() -> void:
	sim = BombBaySim.new()
	net_loaded = sim.loaded.duplicate()


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["net_loaded", "net_doors_open"])


func _ready() -> void:
	# A lamp per bomb (Lamp_00 ..), lit while it hangs.
	_lamp_on = GreyboxBuilder.make_material(Color(0.95, 0.75, 0.25), 0.0, 0.4)
	(_lamp_on as StandardMaterial3D).emission_enabled = true
	(_lamp_on as StandardMaterial3D).emission = Color(1.0, 0.7, 0.2)
	_lamp_off = GreyboxBuilder.make_material(Color(0.12, 0.12, 0.12), 0.0, 0.6)
	for s: int in sim.data.capacity():
		_lamps.append(get_node("Lamp_%02d" % s) as MeshInstance3D)
	super()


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
