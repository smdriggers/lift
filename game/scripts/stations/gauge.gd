class_name Gauge
extends Node3D

## A round dial with a needle and a caption. The face points along local +Z.
## Call set_fraction(0..1) each frame; the needle sweeps 270°.

const SWEEP := deg_to_rad(270.0)

var radius: float = 0.09
var caption: String = ""
var _needle: Node3D


static func make(p_caption: String, p_radius: float = 0.09) -> Gauge:
	var g := Gauge.new()
	g.caption = p_caption
	g.radius = p_radius
	return g


func _ready() -> void:
	if StationArt.available():
		_build_model()
		return
	var brass := GreyboxBuilder.make_material(Color(0.78, 0.6, 0.3), 1.0, 0.35)
	var face := GreyboxBuilder.make_material(Color(0.93, 0.91, 0.84), 0.0, 0.6)
	var black := GreyboxBuilder.make_material(Color(0.08, 0.08, 0.08), 0.2, 0.5)
	var bezel := CylinderMesh.new()
	bezel.top_radius = radius
	bezel.bottom_radius = radius
	bezel.height = 0.03
	_add(bezel, Vector3.ZERO, brass)
	var dial := CylinderMesh.new()
	dial.top_radius = radius * 0.88
	dial.bottom_radius = radius * 0.88
	dial.height = 0.005
	_add(dial, Vector3(0.0, 0.0, 0.016), face)
	_needle = Node3D.new()
	_needle.position = Vector3(0.0, 0.0, 0.022)
	add_child(_needle)
	var n := BoxMesh.new()
	n.size = Vector3(radius * 0.08, radius * 0.8, 0.004)
	var nmi := MeshInstance3D.new()
	nmi.mesh = n
	nmi.position = Vector3(0.0, radius * 0.35, 0.0)
	nmi.material_override = black
	_needle.add_child(nmi)
	# TextMesh rather than Label3D so the caption can opt out of fog like the rest of the ship.
	var text := TextMesh.new()
	text.text = caption
	text.font_size = 28
	text.pixel_size = 0.0012
	text.depth = 0.0005
	var label := MeshInstance3D.new()
	label.mesh = text
	label.material_override = GreyboxBuilder.make_material(Color(0.15, 0.12, 0.08), 0.0, 0.9)
	label.position = Vector3(0.0, -radius * 0.45, 0.02)
	add_child(label)
	set_fraction(0.5)


## The modelled gauge (build_station_props.py, radius 0.09), scaled to this one's radius.
func _build_model() -> void:
	var k := radius / 0.09
	StationArt.add(self, "Gauge_body", Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
	_needle = Node3D.new()
	_needle.position = Vector3(0.0, 0.0, 0.022 * k)
	_needle.scale = Vector3.ONE * k
	add_child(_needle)
	StationArt.add(_needle, "Gauge_needle")
	var text := TextMesh.new()
	text.text = caption
	text.font_size = 16
	text.pixel_size = 0.0012 * k
	text.depth = 0.0004
	var label := MeshInstance3D.new()
	label.mesh = text
	label.material_override = GreyboxBuilder.make_material(Color(0.15, 0.12, 0.08), 0.0, 0.9)
	label.position = Vector3(0.0, -radius * 0.63, 0.0185 * k)
	add_child(label)
	set_fraction(0.5)


func _add(m: CylinderMesh, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	mi.material_override = mat
	add_child(mi)


func set_fraction(f: float) -> void:
	if _needle != null:
		_needle.rotation.z = SWEEP * 0.5 - clampf(f, 0.0, 1.0) * SWEEP
