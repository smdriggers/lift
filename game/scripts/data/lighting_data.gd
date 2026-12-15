@tool
class_name LightingData
extends Resource

## The ship's own lighting: its lamps, the glow round each bulb, and the dim daylight inside the
## hull (IMPLEMENTATION.md §15, lighting). The ship's values are assets/data/lighting.tres (PATH),
## read by every ShipLamp and by ShipLighting: edit it in the inspector and the lamps follow
## (each setter emits `changed`). Tuned by eye against the user's reference (a U-boat control
## room: caged warm-white bulbs with a soft halo, small pools of light falling off fast, dark but
## readable shadows).

## The ship's tuned values.
const PATH := "res://assets/data/lighting.tres"

@export_group("Lamps")
## Warm white, like a bare incandescent bulb (not orange).
@export var lamp_color: Color = Color(1.0, 0.84, 0.64):
	set(v):
		lamp_color = v
		emit_changed()
## OmniLight3D.omni_attenuation: above 1 the pool falls off faster than inverse-square.
@export var lamp_attenuation: float = 1.4:
	set(v):
		lamp_attenuation = v
		emit_changed()
## Lamps cast shadows only within this distance of the camera (and fade them out over the next
## few metres), so only the few nearest pay for a shadow map.
@export var shadow_distance: float = 16.0:
	set(v):
		shadow_distance = v
		emit_changed()
@export var shadow_fade: float = 4.0:
	set(v):
		shadow_fade = v
		emit_changed()
## Past this the whole light fades out (it's too far to light anything you can see well).
@export var lamp_fade_distance: float = 70.0:
	set(v):
		lamp_fade_distance = v
		emit_changed()
## Size of the bulb for soft shadow edges (m). 0: hard shadows (and no sampling grain).
@export var bulb_size: float = 0.0:
	set(v):
		bulb_size = v
		emit_changed()
## The caged lamps' bulb hangs this far below the point the layout gives (the conduit or arm
## it hangs from), so the light sits in the bulb and the lamp's cap shades the ceiling.
@export var caged_bulb_drop: float = 0.1:
	set(v):
		caged_bulb_drop = v
		emit_changed()

@export_group("Lamp kinds")
## Each kind: Vector3(energy, range m, casts shadows 0/1).
@export var keel_lamp: Vector3 = Vector3(2.2, 9.0, 1.0):
	set(v):
		keel_lamp = v
		emit_changed()
@export var dorsal_lamp: Vector3 = Vector3(1.6, 7.0, 1.0):
	set(v):
		dorsal_lamp = v
		emit_changed()
@export var side_catwalk_lamp: Vector3 = Vector3(1.4, 6.5, 1.0):
	set(v):
		side_catwalk_lamp = v
		emit_changed()
@export var gondola_lamp: Vector3 = Vector3(1.1, 5.0, 1.0):
	set(v):
		gondola_lamp = v
		emit_changed()
@export var bridge_lamp: Vector3 = Vector3(0.9, 5.0, 0.0):
	set(v):
		bridge_lamp = v
		emit_changed()
@export var navcomms_lamp: Vector3 = Vector3(1.3, 5.0, 1.0):
	set(v):
		navcomms_lamp = v
		emit_changed()
@export var shaft_lamp: Vector3 = Vector3(0.7, 4.0, 0.0):
	set(v):
		shaft_lamp = v
		emit_changed()
## The caged lamps on arms over the nose and tail gun platforms.
@export var platform_lamp: Vector3 = Vector3(1.6, 7.0, 1.0):
	set(v):
		platform_lamp = v
		emit_changed()

@export_group("Bulb halo")
## The soft glow and haze round each bulb, a camera-facing sprite (m across).
@export var halo_size: float = 1.1:
	set(v):
		halo_size = v
		emit_changed()
@export var halo_energy: float = 0.8:
	set(v):
		halo_energy = v
		emit_changed()
## The halo fades out when you're this close to the bulb (m), so it never fills the view.
@export var halo_near_fade: float = 0.6:
	set(v):
		halo_near_fade = v
		emit_changed()

@export_group("Daylight")
## The lamps in rooms with windows (gondolas, bridge, nav/comms) in full daylight, against their
## energy at night (0..1): by day the sky through the windows outshines them. Their halos dim
## with them. They follow the sky's daylight, so they come up through dusk.
@export_range(0.0, 1.0, 0.01) var day_dim: float = 0.15:
	set(v):
		day_dim = v
		emit_changed()

## True for the caged bulbs hung under a cap (keel, catwalks, gondolas), whose light sits
## caged_bulb_drop below the mount point.
func caged(kind: StringName) -> bool:
	return kind in [&"keel", &"dorsal", &"side", &"gondola", &"platform"]


## True for the lamps in rooms with windows, which dim by day (day_dim).
func windowed(kind: StringName) -> bool:
	return kind in [&"gondola", &"bridge", &"navcomms"]


## (energy, range, shadows) for a lamp kind.
func lamp(kind: StringName) -> Vector3:
	match kind:
		&"keel":
			return keel_lamp
		&"dorsal":
			return dorsal_lamp
		&"side":
			return side_catwalk_lamp
		&"gondola":
			return gondola_lamp
		&"bridge":
			return bridge_lamp
		&"navcomms":
			return navcomms_lamp
		&"shaft":
			return shaft_lamp
		&"platform":
			return platform_lamp
	push_warning("LightingData: unknown lamp kind %s" % kind)
	return keel_lamp


## The ship's lighting values (PATH), or the defaults if that file is missing.
static func ship() -> LightingData:
	if ResourceLoader.exists(PATH):
		return load(PATH) as LightingData
	return LightingData.new()
