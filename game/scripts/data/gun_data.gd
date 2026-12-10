class_name GunData
extends Resource

## Tunables for one gun type (IMPLEMENTATION.md §4.3, DESIGN.md §7.2-7.3).
## Defaults are the ship's turret gun: M2-sized, tuned so lead and drop matter at 100-800 m.

@export var muzzle_velocity: float = 520.0  # m/s
@export var drag: float = 0.00006           # quadratic drag coefficient, 1/m
@export var rate_of_fire: float = 9.0       # rounds per second
@export var dispersion_deg: float = 0.25    # cone half-angle
@export var tracer_interval: int = 3        # every Nth round is a tracer
@export var damage: float = 12.0
@export var lifetime: float = 4.0           # seconds before a round is discarded
@export var ammo_per_box: int = 100
@export var reload_time: float = 4.0
@export var heat_per_shot: float = 0.012    # fraction of the overheat limit
@export var cooling_per_second: float = 0.15
@export var overheat_recover: float = 0.4   # can fire again once heat falls below this
## Jams (DESIGN.md §8): chance per shot when cold, rising to jam_chance_hot at full heat.
@export var jam_chance_cold: float = 0.0005
@export var jam_chance_hot: float = 0.006
## Seconds of holding R (working the charging handle) to clear a jam.
@export var jam_clear_time: float = 1.5
## Mount damage (DESIGN.md §8): enemy rounds that hit within mount_hit_radius of the gun damage
## it; at zero it's disabled until repaired at the mount (hold E, repair_amount per step).
@export var max_health: float = 100.0
@export var damage_per_hit: float = 10.0
@export var mount_hit_radius: float = 0.35
@export var repair_time: float = 3.0
@export var repair_amount: float = 34.0
@export var slew_rate_deg: float = 110.0    # how fast the mount follows your aim
@export var yaw_limit_deg: float = 160.0
@export var pitch_min_deg: float = -70.0
@export var pitch_max_deg: float = 15.0


## The engine-gondola gun: fires out of a side window, so it only covers that side.
static func window_gun() -> GunData:
	var g := GunData.new()
	g.yaw_limit_deg = 75.0
	g.pitch_min_deg = -60.0
	g.pitch_max_deg = 35.0
	return g


## The nose and tail guns: the glazed dome faces fore or aft, so the gun covers that hemisphere
## and can't swing back into the ship (where its sight would leave the dome).
static func dome_gun() -> GunData:
	var g := GunData.new()
	g.yaw_limit_deg = 85.0
	g.pitch_min_deg = -60.0
	g.pitch_max_deg = 60.0
	return g


static func enemy_fighter_gun() -> GunData:
	var g := GunData.new()
	g.muzzle_velocity = 600.0
	g.rate_of_fire = 12.0
	g.dispersion_deg = 0.9
	g.tracer_interval = 2
	g.damage = 8.0
	g.lifetime = 2.5
	return g
