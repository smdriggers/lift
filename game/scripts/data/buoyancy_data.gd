class_name BuoyancyData
extends Resource

## Tunables for buoyancy, gas and ballast (DESIGN.md §6.2–6.4). Starting values.
## Gas is tracked as "standard volume": m³ the gas would fill at sea level. Its lift is
## then independent of altitude until the cells are full (pressure height).

## Lift of one standard m³ of lifting gas, kg (helium, with some impurity).
@export var lift_per_std_m3: float = 1.02

@export_group("Masses (kg)")
## Hull, frame, gondolas and engines.
@export var structure_mass: float = 48600.0
@export var crew_mass: float = 1600.0
@export var ammo_mass: float = 1400.0
@export var fuel_mass: float = 7000.0
@export var ordnance_mass: float = 0.0
## Water ballast bags along the keel.
@export var ballast_bag_count: int = 8
@export var ballast_bag_mass: float = 900.0
## How fast a released bag drains, kg/s.
## Slow enough to stop part-way (the user, 2026-12-13: drop ballast with more control): a full bag
## takes 9 s, so a tap of W on the panel lets out a fraction of one. Was 300.
@export var ballast_drain_rate: float = 100.0
## Where each ballast bag hangs along the keel, ship-space z (forward = negative). Four forward,
## four aft, so choosing which bag to drop also trims the ship.
@export var ballast_bag_z: PackedFloat32Array = PackedFloat32Array([-91.0, -81.0, -59.0, -48.0, 48.0, 59.0, 82.0, 93.0])

@export_group("Trim")
## Fore-and-aft imbalance needed for one degree of trim, kg·m. The ship is weighed off level;
## lift lost or weight dropped at one end then tilts it (DESIGN.md §6.3).
@export var trim_stiffness: float = 60000.0
@export var max_trim_deg: float = 12.0

@export_group("Consumption")
## Fuel burned per second with every engine at full throttle, kg/s.
@export var fuel_burn_at_full: float = 0.3
## Water the exhaust condensers recover with every engine at full throttle, kg/s, piped into
## whichever ballast bag the bridge has chosen to fill (DESIGN.md §6.2). Scales with throttle.
## 3 kg/s refills a 900 kg bag in five minutes at full power.
@export var water_recovery_at_full: float = 3.0

@export_group("Gas loss")
## Bridge gas valves fully open, standard m³/s across the whole ship.
@export var vent_rate: float = 45.0
## Leak through an open hole, standard m³/s per m² of hole (scaled by how full the cell is).
## Slow on purpose (the user's call, 2026-12-09): bullet holes in a cell lose gas only slowly, and
## historically weren't what brought most zeppelins down. Was 6.0.
@export var leak_rate_per_m2: float = 1.5
## Hole area added by one hit, m².
@export var hole_area_per_hit: float = 0.012
## A hit this close to an existing unpatched hole in the same cell enlarges that hole, m.
@export var hole_merge_radius: float = 4.0
@export var max_hole_area: float = 1.2

@export_group("Repair")
## Seconds of holding E to patch one hole.
@export var patch_time: float = 2.5
