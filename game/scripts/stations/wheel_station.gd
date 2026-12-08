class_name WheelStation
extends Station

## A ship's wheel: the helm (rudder) or the elevator wheel (altitude).
## The wheel stays where you leave it. Hold C to centre it.

const TURN_RATE := 0.6       # wheel travel per second (full lock = 1.0)
const WHEEL_TURNS := 2.5     # visual rotation in radians at full lock

## -1 .. 1. Helm: + = starboard. Elevator: + = nose up.
var value: float = 0.0
var use_strafe_keys: bool = true
var value_label_neg: String = "PORT"
var value_label_pos: String = "STBD"
var _wheel: Node3D
var _local_value: float = 0.0


static func make_helm() -> WheelStation:
	var s := WheelStation.new()
	s.name = "Helm"
	s.display_name = "the helm"
	return s


static func make_elevator() -> WheelStation:
	var s := WheelStation.new()
	s.name = "Elevator"
	s.display_name = "the elevator wheel"
	s.use_strafe_keys = false
	s.value_label_neg = "DOWN"
	s.value_label_pos = "UP"
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.15, 0.0)
	interact_size = Vector3(1.0, 1.0, 0.4)
	stand_offset = Vector3(0.0, 0.0, 0.75)


func _build() -> void:
	_wheel = Node3D.new()
	_wheel.position = Vector3(0.0, 1.15, 0.0)
	add_child(_wheel)
	var wood := GreyboxBuilder.make_material(Color(0.45, 0.3, 0.18), 0.0, 0.7)
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.42
	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = rim
	rim_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	rim_mi.material_override = wood
	_wheel.add_child(rim_mi)
	for i: int in 4:
		var spoke := BoxMesh.new()
		spoke.size = Vector3(1.0, 0.04, 0.04)
		var smi := MeshInstance3D.new()
		smi.mesh = spoke
		smi.rotation = Vector3(0.0, 0.0, PI * 0.25 * float(i))
		smi.material_override = wood
		_wheel.add_child(smi)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.07
	hub.bottom_radius = 0.07
	hub.height = 0.12
	var hub_mi := MeshInstance3D.new()
	hub_mi.mesh = hub
	hub_mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	hub_mi.material_override = brass
	_wheel.add_child(hub_mi)


func _synced_properties() -> PackedStringArray:
	return PackedStringArray(["value"])


func _apply(v: Variant) -> void:
	value = clampf(float(v), -1.0, 1.0)


func _process(_delta: float) -> void:
	_wheel.rotation.z = -value * WHEEL_TURNS


func local_entered() -> void:
	_local_value = value


func local_physics(delta: float) -> void:
	var input := Input.get_axis("move_left", "move_right") if use_strafe_keys else Input.get_axis("move_back", "move_forward")
	var v := _local_value + input * TURN_RATE * delta
	if Input.is_action_pressed("station_center"):
		v = move_toward(v, 0.0, TURN_RATE * 2.0 * delta)
	v = clampf(v, -1.0, 1.0)
	if not is_equal_approx(v, _local_value):
		_local_value = v
		submit(v)


func hud_text() -> String:
	var keys := "A/D" if use_strafe_keys else "W/S"
	var side := value_label_pos if value > 0.02 else (value_label_neg if value < -0.02 else "CENTRE")
	return "%s   %d%% %s   [%s turn, C centre]" % [display_name.capitalize(), int(absf(value) * 100.0), side, keys]
