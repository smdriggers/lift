extends TestCase


func test_wounded_below_threshold_only() -> void:
	var d := PlayerData.new()
	check(not Wounds.is_wounded(d.max_health, d), "healthy")
	check(not Wounds.is_wounded(d.max_health * d.wounded_threshold + 1.0, d), "just above the threshold")
	check(Wounds.is_wounded(d.max_health * d.wounded_threshold - 1.0, d), "just below it")
	check(not Wounds.is_wounded(0.0, d), "dead isn't wounded")
	check_near(Wounds.speed_factor(10.0, d), d.wounded_speed_factor, 1e-6, "wounded crew are slowed")
	check_near(Wounds.speed_factor(90.0, d), 1.0, 1e-6, "healthy crew aren't")


func test_treatment_heals_in_steps_and_caps() -> void:
	var d := PlayerData.new()
	check_near(Wounds.treated(20.0, d), 20.0 + d.treat_amount, 1e-6, "one treatment")
	check_near(Wounds.treated(d.max_health - 1.0, d), d.max_health, 1e-6, "capped at full")
	check_near(Wounds.treated(0.0, d), 0.0, 1e-6, "no treating the dead")
