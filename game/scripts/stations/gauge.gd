class_name Gauge
extends Node3D

## A round dial with a needle and a caption, as nodes in its station's scene: the dial
## (Gauge_body), a `Needle` pivot holding the pointer, and a `Caption`. The face points along
## local +Z. Call set_fraction(0..1) each frame; the needle sweeps 270°.

const SWEEP := deg_to_rad(270.0)

@onready var _needle: Node3D = $Needle


func set_fraction(f: float) -> void:
	if _needle != null:
		_needle.rotation.z = SWEEP * 0.5 - clampf(f, 0.0, 1.0) * SWEEP
