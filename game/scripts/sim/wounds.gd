class_name Wounds
extends RefCounted

## Crew wounds (DESIGN.md §8 [Proposed]). Pure logic. There's no natural healing: a wounded
## crew member is slowed until treated at the medical locker.


static func is_wounded(health: float, data: PlayerData) -> bool:
	return health > 0.0 and health < data.max_health * data.wounded_threshold


## Movement speed multiplier at this health.
static func speed_factor(health: float, data: PlayerData) -> float:
	return data.wounded_speed_factor if is_wounded(health, data) else 1.0


## Health after one treatment at the medical locker.
static func treated(health: float, data: PlayerData) -> float:
	if health <= 0.0:
		return health
	return minf(health + data.treat_amount, data.max_health)
