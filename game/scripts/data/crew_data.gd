class_name CrewData
extends Resource

## AI crew tunables (DESIGN.md §8, IMPLEMENTATION.md §4.6). Starting values; bots move like
## players do (PlayerData) so neither out-runs the other on the same errand.

## Movement, m/s. Bots walk when idle and run (players' sprint is 6) when sent somewhere.
@export var walk_speed: float = 2.0
@export var run_speed: float = 4.5
@export var climb_speed: float = 1.6
## A hop over a gap (the keel hatches): seconds in the air and the arc's height, m.
@export var jump_time: float = 0.45
@export var jump_height: float = 0.35
@export var max_health: float = 100.0
## Seconds a killed bot's body stays before it's removed.
@export var body_time: float = 8.0
@export var hit_radius: float = 0.32

## AI gunners (DESIGN.md §4.4): engage fighters inside this range, m; aim at a point off the
## true lead by a random error (std dev, degrees) re-rolled every `gunner_retarget_time` s;
## fire while the mount is within the cone of that point.
@export var gunner_range: float = 900.0
@export var gunner_aim_error_deg: float = 0.8
@export var gunner_retarget_time: float = 2.0
@export var gunner_fire_cone_deg: float = 2.0

## The solo crew (DESIGN.md §4.2) and where each starts: station names, "@gondola_N" for
## engine gondola N's crew, or "" for a rigger on damage control. [Proposed]
@export var default_posts: PackedStringArray = PackedStringArray([
	"@gondola_0", "@gondola_1", "@gondola_2", "@gondola_3", "ChinTurret", "TopTurret", "", "",
	"Helm", "Elevator", "Bombsight", ""])

## Gondola crew (DESIGN.md §4.4): they leave the gun to repair their engine once its health
## falls below this fraction (and then repair it to full unless a fighter comes into the gun's
## arc), and they check what needs doing this often, s.
@export var gondola_repair_below: float = 0.6
@export var gondola_check_interval: float = 0.25

## AI helmsman (HelmsmanSim): rudder per degree off course, and per deg/s of turn (damping).
@export var helm_gain: float = 0.06
@export var helm_damping: float = 0.5
## AI elevator man: elevator per metre off the ordered altitude, and per m/s of climb.
@export var elevator_gain: float = 0.02
@export var elevator_damping: float = 0.25
