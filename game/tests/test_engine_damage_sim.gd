extends TestCase

const DT := 1.0 / 60.0


func _run(e: EngineDamageSim, seconds: float) -> void:
	for i: int in int(round(seconds / DT)):
		e.step(DT)


func test_hits_reduce_power_and_stop_the_engine() -> void:
	var e := EngineDamageSim.new(1)
	e.data.fire_chance_per_hit = 0.0
	check_near(e.power(0), 1.0, 0.0001, "full power undamaged")
	for k: int in 10:
		e.hit(0)
	check(e.power(0) < 1.0 and e.power(0) > e.data.min_power, "damaged engine loses some power (%.2f)" % e.power(0))
	for k: int in 100:
		e.hit(0)
	check(e.is_out(0), "enough hits stop it")
	check_near(e.power(0), 0.0, 0.0001, "no power when out")


func test_fire_only_below_threshold() -> void:
	var e := EngineDamageSim.new(1)
	e.data.fire_chance_per_hit = 1.0
	check(not e.hit(0), "a healthy engine doesn't catch fire")
	e.health[0] = e.data.max_health * e.data.fire_threshold - 1.0
	check(e.hit(0), "a badly damaged one does")


func test_fire_burns_until_extinguished() -> void:
	var e := EngineDamageSim.new(1)
	e.ignite(0)
	_run(e, 5.0)
	check_near(e.health[0], e.data.max_health - 5.0 * e.data.fire_damage_rate, 0.1, "fire eats health")
	e.extinguish(0)
	var h := e.health[0]
	_run(e, 5.0)
	check_near(e.health[0], h, 0.0001, "out means out")


func test_unchecked_fire_burns_the_engine_out() -> void:
	var e := EngineDamageSim.new(1)
	e.ignite(0)
	_run(e, e.data.max_health / e.data.fire_damage_rate + 1.0)
	check(e.is_out(0), "burnt out")
	check(e.burning[0] == 0, "and the fire is out")


func test_repair_restores_but_not_while_burning() -> void:
	var e := EngineDamageSim.new(1)
	e.health[0] = 10.0
	e.ignite(0)
	check(not e.repair(0), "can't repair a burning engine")
	e.extinguish(0)
	check(e.repair(0), "repair works once it's out")
	check_near(e.health[0], 10.0 + e.data.repair_amount, 0.0001, "one step of health back")
	e.health[0] = 0.0
	check(e.repair(0) and not e.is_out(0), "a stopped engine can be brought back")


func test_engine_sim_thrust_scales_with_power() -> void:
	var s := EngineSim.new(2)
	for i: int in 600:
		s.step(DT)
	var full := s.total_throttle()
	s.power[1] = 0.0
	check_near(s.total_throttle(), full * 0.5, 0.0001, "one dead gondola of two halves the thrust")
