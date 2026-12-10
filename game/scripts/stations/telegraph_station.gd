class_name TelegraphStation
extends Station

## Engine telegraph on the bridge (DESIGN.md §6.1). One per side: it sets the ORDER for both
## engine gondolas on that side. The gondolas acknowledge (EngineSim); the dial shows both.
## W / S move the handle one notch.

var side: int = -1 # -1 port, 1 starboard
var order: int = EngineSim.DEFAULT_ORDER
var _handle: Node3D
var _ack_needle: Node3D


static func make(p_side: int) -> TelegraphStation:
	var s := TelegraphStation.new()
	s.side = p_side
	s.name = "Telegraph_%s" % ("Port" if p_side < 0 else "Starboard")
	s.display_name = "the %s telegraph" % ("port" if p_side < 0 else "starboard")
	return s


func _init() -> void:
	interact_offset = Vector3(0.0, 1.2, 0.0)
	interact_size = Vector3(0.5, 0.6, 0.4)
	stand_offset = Vector3(0.0, 0.0, 0.6)


func _build() -> void:
	if StationArt.available():
		# Modelled pedestal, dial, handle and answering pointer (build_station_props.py).
		StationArt.add(self, "Telegraph_body")
		_handle = Node3D.new()
		_handle.position = Vector3(0.0, 1.3, 0.07)
		add_child(_handle)
		StationArt.add(_handle, "Telegraph_handle")
		_ack_needle = Node3D.new()
		_ack_needle.position = Vector3(0.0, 1.3, 0.055)
		add_child(_ack_needle)
		StationArt.add(_ack_needle, "Telegraph_needle")
		return
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var face := GreyboxBuilder.make_material(Color(0.92, 0.9, 0.82), 0.0, 0.6)
	var black := GreyboxBuilder.make_material(Color(0.1, 0.1, 0.1), 0.3, 0.5)
	var pedestal := BoxMesh.new()
	pedestal.size = Vector3(0.25, 1.1, 0.25)
	_add_mesh(pedestal, Vector3(0.0, 0.55, 0.0), Vector3.ZERO, brass)
	var dial := CylinderMesh.new()
	dial.top_radius = 0.22
	dial.bottom_radius = 0.22
	dial.height = 0.08
	_add_mesh(dial, Vector3(0.0, 1.3, 0.0), Vector3(PI * 0.5, 0.0, 0.0), brass)
	var dial_face := CylinderMesh.new()
	dial_face.top_radius = 0.19
	dial_face.bottom_radius = 0.19
	dial_face.height = 0.01
	_add_mesh(dial_face, Vector3(0.0, 1.3, 0.045), Vector3(PI * 0.5, 0.0, 0.0), face)
	_handle = Node3D.new()
	_handle.position = Vector3(0.0, 1.3, 0.07)
	add_child(_handle)
	var handle := BoxMesh.new()
	handle.size = Vector3(0.03, 0.2, 0.03)
	var hmi := MeshInstance3D.new()
	hmi.mesh = handle
	hmi.position = Vector3(0.0, 0.1, 0.0)
	hmi.material_override = brass
	_handle.add_child(hmi)
	_ack_needle = Node3D.new()
	_ack_needle.position = Vector3(0.0, 1.3, 0.055)
	add_child(_ack_needle)
	var needle := BoxMesh.new()
	needle.size = Vector3(0.012, 0.15, 0.01)
	var nmi := MeshInstance3D.new()
	nmi.mesh = needle
	nmi.position = Vector3(0.0, 0.075, 0.0)
	nmi.material_override = black
	_ack_needle.add_child(nmi)


func _add_mesh(m: Mesh, pos: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	add_child(mi)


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
