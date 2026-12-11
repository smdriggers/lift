extends TestCase

const DT := 1.0 / 60.0


func _run(e: EngineSim, seconds: float) -> void:
	for i: int in int(seconds / DT):
		e.step(DT)


func test_defaults_to_half_and_spools_up() -> void:
	var e := EngineSim.new(4)
	_run(e, 10.0)
	check_near(e.total_throttle(), 0.55, 0.001, "settles at HALF")


func test_crewed_gondola_acknowledges_after_delay() -> void:
	var e := EngineSim.new(1)
	e.set_order(0, 5)
	_run(e, e.ack_delay * 0.5)
	check(e.acks[0] == EngineSim.DEFAULT_ORDER, "not yet acknowledged")
	_run(e, e.ack_delay)
	check(e.acks[0] == 5, "acknowledged FLANK")
	_run(e, 10.0)
	check_near(e.throttles[0], 1.0, 0.001, "throttle follows to FLANK")


func test_uncrewed_gondola_holds_last_throttle() -> void:
	var e := EngineSim.new(1)
	_run(e, 10.0)
	e.set_crew(0, EngineSim.CREW_NONE)
	e.set_order(0, 1)
	_run(e, 20.0)
	check(e.acks[0] == EngineSim.DEFAULT_ORDER, "no acknowledgement without crew")
	check_near(e.throttles[0], 0.55, 0.001, "holds HALF")


func test_total_is_mean_of_gondolas() -> void:
	var e := EngineSim.new(2)
	e.set_order(0, 5)
	e.set_order(1, 1)
	_run(e, 20.0)
	check_near(e.total_throttle(), 0.5, 0.001, "(1.0 + 0.0) / 2")


func test_order_is_clamped() -> void:
	var e := EngineSim.new(1)
	e.set_order(0, 99)
	check(e.orders[0] == EngineSim.SETTING_NAMES.size() - 1, "clamped to FLANK")
	e.set_order(0, -3)
	check(e.orders[0] == 0, "clamped to ASTERN")


func test_manual_crew_acknowledges_only_when_reply_is_set() -> void:
	var e := EngineSim.new(1)
	_run(e, 10.0)
	e.set_crew(0, EngineSim.CREW_MANUAL)
	e.set_order(0, 5)
	_run(e, e.ack_delay * 3.0)
	check(e.acks[0] == EngineSim.DEFAULT_ORDER, "a player gondola doesn't answer by itself")
	check_near(e.throttles[0], 0.55, 0.001, "throttle stays at the last acknowledged setting")
	e.set_reply(0, 5)
	check(e.acks[0] == 5, "reply handle acknowledges")
	_run(e, 10.0)
	check_near(e.throttles[0], 1.0, 0.001, "throttle follows the reply")


func test_reply_ignored_without_manual_crew() -> void:
	var e := EngineSim.new(1)
	e.set_reply(0, 0)
	check(e.acks[0] == EngineSim.DEFAULT_ORDER, "stand-in gondola ignores stray replies")


func test_present_crew_spools_to_the_acknowledged_setting_but_waits_on_new_orders() -> void:
	var e := EngineSim.new(1)
	e.set_order(0, 5)
	_run(e, e.ack_delay + 0.1)
	check(e.acks[0] == 5, "answered FLANK at the handle")
	# Then walked off to the gun before the engines had spooled up.
	e.set_crew(0, EngineSim.CREW_PRESENT)
	e.set_order(0, 1)
	_run(e, 10.0)
	check(e.acks[0] == 5, "a new order waits for someone at the handle")
	check_near(e.throttles[0], 1.0, 0.001, "still runs up to the acknowledged FLANK")
