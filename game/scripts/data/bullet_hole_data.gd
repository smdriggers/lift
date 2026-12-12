@tool
class_name BulletHoleData
extends Resource

## The look of bullet holes in the envelope (BulletHoles, IMPLEMENTATION.md §15, bullet holes):
## the holes, the glow through them, the beams of sunlight and the spotlights where those land.
## The ship's values are assets/data/bullet_holes.tres (PATH): edit it in the inspector and the
## holes follow (each setter emits `changed`).

const PATH := "res://assets/data/bullet_holes.tres"

@export_group("Holes")
## Holes beyond this many aren't added (a full mission leaves about 700).
@export_range(0, 8000) var max_holes: int = 4000:
	set(v):
		max_holes = v
		emit_changed()
## Diameter of a hole in the cover.
@export_range(0.01, 0.5, 0.005, "suffix:m") var hole_size: float = 0.06:
	set(v):
		hole_size = v
		emit_changed()
## A hole seen from outside: the dark inside of the hull (alpha is how dark).
@export var outside_color: Color = Color(0.03, 0.03, 0.03, 0.85):
	set(v):
		outside_color = v
		emit_changed()
## Holes and beams never draw smaller than this angle on screen (about 2 pixels at 1080p), and dim to make up, so distant ones don't sparkle.
@export_range(0.0, 0.01, 0.0001, "suffix:rad") var min_angle: float = 0.0015:
	set(v):
		min_angle = v
		emit_changed()
@export_group("Glow")
## How bright a hole facing the sun (or moon) glows from inside, per unit of its light energy.
@export_range(0.0, 50.0, 0.1) var sun_glow: float = 8.0:
	set(v):
		sun_glow = v
		emit_changed()
## How bright every hole glows with the sky's fill light nearest the way it faces, per unit of that light's energy.
@export_range(0.0, 50.0, 0.1) var sky_glow: float = 4.0:
	set(v):
		sky_glow = v
		emit_changed()
@export_group("Beams")
## Brightness of the beam of sunlight in through a hole facing the sun, per unit of the sun's energy.
@export_range(0.0, 10.0, 0.01) var beam_intensity: float = 0.5:
	set(v):
		beam_intensity = v
		emit_changed()
## Width of a beam where it comes in.
@export_range(0.005, 0.5, 0.005, "suffix:m") var beam_width: float = 0.05:
	set(v):
		beam_width = v
		emit_changed()
## How much wider a beam gets per metre (the sun's disc is about 0.009 rad across).
@export_range(0.0, 0.1, 0.001) var beam_spread: float = 0.009:
	set(v):
		beam_spread = v
		emit_changed()
## A beam fades to a third over this distance (dust thins out).
@export_range(0.1, 50.0, 0.1, "suffix:m") var beam_fade_length: float = 8.0:
	set(v):
		beam_fade_length = v
		emit_changed()
## Longest a beam can be.
@export_range(1.0, 80.0, 0.5, "suffix:m") var max_beam_length: float = 40.0:
	set(v):
		max_beam_length = v
		emit_changed()
## A hole gets a beam only if the sun is at least this far above its patch of cover (cosine).
@export_range(0.0, 1.0, 0.01) var min_facing: float = 0.05:
	set(v):
		min_facing = v
		emit_changed()
## Collision layers that stop a beam besides the gas cells (walkways, floors, ladders).
@export_flags_3d_physics var beam_collision_mask: int = 1:
	set(v):
		beam_collision_mask = v
		emit_changed()
@export_group("Spotlights")
## Energy of the spotlight where a beam lands, per unit of the sun's energy.
@export_range(0.0, 100.0, 0.1) var light_energy: float = 6.0:
	set(v):
		light_energy = v
		emit_changed()
## Half-angle of a hole's spotlight: the size of the patch it lights.
@export_range(0.5, 45.0, 0.5, "suffix:°") var spot_angle: float = 3.0:
	set(v):
		spot_angle = v
		emit_changed()
## A spotlight reaches this times its beam's length (plus 0.5 m), so the patch where it lands is well lit. Past the patch is the gas cell or the floor it stopped on.
@export_range(1.0, 3.0, 0.05) var light_range_scale: float = 1.4:
	set(v):
		light_range_scale = v
		emit_changed()
## Spotlights only on sun-facing holes whose patch is within this of the camera...
@export_range(0.0, 200.0, 0.5, "suffix:m") var light_distance: float = 25.0:
	set(v):
		light_distance = v
		emit_changed()
## ...fading out over the last this-many metres.
@export_range(0.1, 50.0, 0.1, "suffix:m") var light_fade: float = 6.0:
	set(v):
		light_fade = v
		emit_changed()
## At most this many spotlights at once, nearest first.
@export_range(0, 256) var max_lights: int = 64:
	set(v):
		max_lights = v
		emit_changed()
@export_group("Updates")
## Re-aim every beam once the sun has moved this far relative to the ship (it turns, or the day goes on).
@export_range(0.05, 10.0, 0.05, "suffix:°") var reaim_degrees: float = 0.5:
	set(v):
		reaim_degrees = v
		emit_changed()
## Holes re-aimed per physics frame while re-aiming (spreads the work).
@export_range(1, 2000) var holes_per_frame: int = 64:
	set(v):
		holes_per_frame = v
		emit_changed()
## How often new holes are sent to other players.
@export_range(0.0, 2.0, 0.05, "suffix:s") var sync_interval: float = 0.25:
	set(v):
		sync_interval = v
		emit_changed()
