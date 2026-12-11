class_name ShipLighting
extends Node3D

## The ship's own lights (IMPLEMENTATION.md §15, lighting): its lamps and the glow round each
## bulb. The sun lights the whole ship, inside and out; the hull's cover shades the interior with
## its shadow, and what light gets in comes through the fabric (cover_inner.gdshader), the
## windows and openings, and the lamps. The lamps (ShipLamp) are nodes in ship.tscn.

## Things the lamps leave alone (layer 4, on its own). A lamp's shadow map is cached until a
## shadow-casting object in its range moves, and Godot pairs objects with a light by its
## light_cull_mask (not its shadow_caster_mask), so anything moving every frame near a lamp
## would make it redraw every frame. The engine props spin beside the gondola lamps.
const NO_LAMP_LAYER := 1 << 3
## The world outside the ship: islands, fog floor, targets, fighters (layer 5, on its own,
## Game sets it). It moves every frame round the ship-fixed ship, and the island buildings are
## one MultiMesh kilometres across whose bounds take in the ship, so the lamps must not pair
## with it either.
const WORLD_LAYER := 1 << 4
## What's on the outside of the hull (the cover's outer face, the gondola rigging), on a layer of
## its own (ship_art_import.gd sets it), so lights and probes can treat the outside apart from
## the inside.
const EXTERIOR_LAYER := 1 << 5
## Art inside the hull's cover (keel, gas cells, frames, ladders, catwalks), on this layer alone
## (ship_art_import.gd sets it). It all sits in the cover's shadow, so its own shadows from the
## sun and the sky fill lights could never show: their shadow_caster_mask is SKY_CASTER_MASK,
## which leaves it out. It must be on no other layer: a mesh casts if any of its layers is in
## the mask. It was most of what those five lights drew into their shadow maps.
const HULL_INTERIOR_LAYER := 1 << 6
## Shadow caster mask for the sun and the sky fill lights: everything but the hull's interior.
const SKY_CASTER_MASK := 0xFFFFF & ~HULL_INTERIOR_LAYER
## Light cull mask for the ship's lamps: the ship only.
const LAMP_MASK := 0xFFFFF & ~(NO_LAMP_LAYER | WORLD_LAYER)

var data: LightingData
var lamps: Array[ShipLamp] = []


func _init() -> void:
	name = "Lighting"
	data = LightingData.ship()


## The lamps already here: ship.tscn holds them.
func _ready() -> void:
	for c: Node in get_children():
		if c is ShipLamp:
			lamps.append(c as ShipLamp)


## Put every visual under `node` on `layer` alone (NO_LAMP_LAYER, WORLD_LAYER).
static func set_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for c: Node in node.get_children():
		set_layer(c, layer)
