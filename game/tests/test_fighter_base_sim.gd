extends TestCase


func test_scrambles_only_in_range() -> void:
	var b := FighterBaseSim.new(3, 2, 8000.0, 90.0)
	check(b.step(1.0, 9000.0, 0) == 0, "quiet while the ship is out of range")
	check(b.step(1.0, 7900.0, 0) == 3, "a squadron when she comes in range")
	check(b.launched == 1, "counted")


func test_rearms_after_a_squadron_is_down() -> void:
	var b := FighterBaseSim.new(3, 3, 8000.0, 90.0)
	b.step(1.0, 1000.0, 0)
	check(b.step(30.0, 1000.0, 3) == 0, "nothing more while the squadron flies")
	check(b.step(60.0, 1000.0, 0) == 0, "rearming after it's shot down")
	check(b.step(31.0, 1000.0, 0) == 3, "the next squadron after the rearm time")


func test_spent_or_bombed_sends_no_more() -> void:
	var b := FighterBaseSim.new(2, 1, 8000.0, 10.0)
	b.step(1.0, 0.0, 0)
	check(b.step(20.0, 0.0, 0) == 0 and not b.active(), "spent after its sorties")
	var c := FighterBaseSim.new(2, 5, 8000.0, 10.0)
	c.knocked_out = true
	check(c.step(1.0, 0.0, 0) == 0 and not c.active(), "a bombed airfield sends nothing")


func test_waits_for_the_ship_to_return_after_rearming() -> void:
	var b := FighterBaseSim.new(2, 3, 8000.0, 10.0)
	b.step(1.0, 0.0, 0)
	b.step(1.0, 0.0, 2)
	check(b.step(20.0, 12000.0, 0) == 0, "rearmed, but the ship has gone")
	check(b.step(1.0, 7000.0, 0) == 2, "scrambles as soon as she's back in range")
