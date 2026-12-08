extends TestCase


func test_hits_reduce_authority_then_remove_it() -> void:
	var s := ControlSurfaceSim.new()
	check_near(s.authority(ControlSurfaceSim.RUDDER), 1.0, 1e-6, "full authority undamaged")
	s.hit(ControlSurfaceSim.RUDDER)
	var a := s.authority(ControlSurfaceSim.RUDDER)
	check(a < 1.0 and a > s.data.min_authority, "a hit costs some authority (%.2f)" % a)
	check_near(s.authority(ControlSurfaceSim.ELEVATOR), 1.0, 1e-6, "the other surface is untouched")
	for k: int in 100:
		s.hit(ControlSurfaceSim.RUDDER)
	check_near(s.authority(ControlSurfaceSim.RUDDER), 0.0, 1e-6, "shot away: no authority")


func test_repair_in_steps() -> void:
	var s := ControlSurfaceSim.new()
	s.health[ControlSurfaceSim.ELEVATOR] = 0.0
	check(s.repair(ControlSurfaceSim.ELEVATOR), "a step of repair")
	check(s.authority(ControlSurfaceSim.ELEVATOR) > 0.0, "works again after one step")
	for k: int in 10:
		s.repair(ControlSurfaceSim.ELEVATOR)
	check_near(s.health[ControlSurfaceSim.ELEVATOR], s.data.max_health, 1e-6, "capped at full")
	check(not s.repair(ControlSurfaceSim.ELEVATOR), "nothing to repair at full health")


func test_ship_turns_slower_with_a_damaged_rudder() -> void:
	var turned: Array[float] = []
	for auth: float in [1.0, 0.5]:
		var m := ShipMotion.new()
		m.throttle = 1.0
		for i: int in 3600:
			m.rudder = 1.0 * auth
			m.step(1.0 / 60.0)
		turned.append(absf(m.yaw))
	check(turned[1] < turned[0] * 0.75, "half authority turns much less (%.2f vs %.2f rad)" % [turned[1], turned[0]])
