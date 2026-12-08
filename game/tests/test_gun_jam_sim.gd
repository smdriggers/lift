extends TestCase

const DT := 1.0 / 60.0


func test_hot_guns_jam_more() -> void:
	var j := GunJamSim.new()
	check_near(j.jam_chance(0.0), j.data.jam_chance_cold, 1e-6, "cold chance")
	check_near(j.jam_chance(1.0), j.data.jam_chance_hot, 1e-6, "hot chance")
	check(j.jam_chance(0.5) < j.jam_chance(0.9), "rises with heat")


func test_a_shot_jams_on_a_low_roll() -> void:
	var j := GunJamSim.new()
	check(not j.after_shot(0.0, 0.5), "a high roll doesn't jam")
	check(j.after_shot(0.0, 0.0), "a zero roll does")
	check(j.jammed, "and it stays jammed")


func test_clearing_needs_a_steady_hold() -> void:
	var j := GunJamSim.new()
	j.after_shot(1.0, 0.0)
	var half := int(j.data.jam_clear_time * 0.5 / DT)
	for i: int in half:
		j.work(DT, true)
	j.work(DT, false)
	check(j.jammed and j.clear_progress == 0.0, "letting go starts over")
	var cleared := false
	for i: int in int(j.data.jam_clear_time / DT) + 2:
		cleared = j.work(DT, true) or cleared
	check(cleared and not j.jammed, "a full hold clears it")


func test_jam_rate_over_sustained_fire() -> void:
	# Sanity check on the defaults: firing box after box at mid heat should jam now and then,
	# not every box and not never.
	var j := GunJamSim.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var jams := 0
	for shot: int in 5000:
		if j.after_shot(0.5, rng.randf()):
			jams += 1
			j.jammed = false
	check(jams >= 3 and jams <= 25, "a few jams in 50 boxes (%d)" % jams)
