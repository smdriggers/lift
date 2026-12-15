class_name Island
extends Node3D

## A floating island in a level (IMPLEMENTATION.md §15, levels). The node sits at the middle of
## the island's flat top; its children are its look (rock, grass, buildings, a BombTarget).
## Bombs land on the top: a disc of `radius` at this node's height.

## Radius of the flat top that bombs land on (m). Keep it matching the grass cap's.
@export var radius: float = 150.0
## Its name on the chart (DESIGN.md §6.6). Islands with no name aren't charted.
@export var display_name: String = ""

## Searchlights an island with a BombTarget throws up into the sky (searchlight.tscn); 0 for none.
@export_range(0, 6) var searchlights: int = 2

const SEARCHLIGHT := preload("res://scenes/levels/parts/searchlight.tscn")


func _ready() -> void:
	if searchlights <= 0 or find_children("*", "BombTarget", true, false).is_empty():
		return
	# On the rim of the flat top, evenly spaced, each at its own point in the sweep. Island scale
	# is undone so the lamps are the same size on every island.
	var turn := float(get_instance_id() % 628) * 0.01
	for i: int in searchlights:
		var a := turn + TAU * float(i) / float(searchlights)
		var s := SEARCHLIGHT.instantiate() as Searchlight
		s.name = "Searchlight_%d" % i
		s.phase = float(i) / float(searchlights) + fmod(turn, 1.0) * 0.5
		s.position = Vector3(cos(a), 0.0, sin(a)) * radius * 0.82
		s.scale = Vector3(1.0 / maxf(scale.x, 0.01), 1.0 / maxf(scale.y, 0.01), 1.0 / maxf(scale.z, 0.01))
		add_child(s)
