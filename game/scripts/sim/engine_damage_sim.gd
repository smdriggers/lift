class_name EngineDamageSim
extends RefCounted

## Engine health, fire and repair per gondola (DESIGN.md §8 [Proposed]). Pure logic.
## A damaged engine loses power; at zero health it stops. Hits on a badly damaged engine may
## set it on fire; fire eats health until someone puts it out. Repairs restore health in steps
## and can't be done while it's burning.

var data: EngineDamageData
var health: PackedFloat32Array = PackedFloat32Array()
var burning: PackedByteArray = PackedByteArray()
var rng := RandomNumberGenerator.new()


func _init(count: int = 4, p_data: EngineDamageData = null) -> void:
	data = p_data if p_data != null else EngineDamageData.new()
	for i: int in count:
		health.append(data.max_health)
		burning.append(0)


func count() -> int:
	return health.size()


## A round hit gondola i. Returns true if this started a fire.
func hit(i: int) -> bool:
	health[i] = maxf(health[i] - data.damage_per_hit, 0.0)
	if burning[i] == 0 and health[i] > 0.0 and health[i] < data.max_health * data.fire_threshold:
		if rng.randf() < data.fire_chance_per_hit:
			burning[i] = 1
			return true
	return false


func ignite(i: int) -> void:
	if health[i] > 0.0:
		burning[i] = 1


func extinguish(i: int) -> void:
	burning[i] = 0


## One repair step. Does nothing while the engine is burning. Returns true if it repaired.
func repair(i: int) -> bool:
	if burning[i] != 0 or health[i] >= data.max_health:
		return false
	health[i] = minf(health[i] + data.repair_amount, data.max_health)
	return true


func is_out(i: int) -> bool:
	return health[i] <= 0.0


## Fraction of full power engine i can give.
func power(i: int) -> float:
	if health[i] <= 0.0:
		return 0.0
	return lerpf(data.min_power, 1.0, health[i] / data.max_health)


func step(dt: float) -> void:
	for i: int in count():
		if burning[i] != 0:
			health[i] = maxf(health[i] - data.fire_damage_rate * dt, 0.0)
			if health[i] <= 0.0:
				# Burnt out: nothing left to burn.
				burning[i] = 0
