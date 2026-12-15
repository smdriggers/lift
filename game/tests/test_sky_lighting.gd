extends TestCase


func test_midday_sun_is_high_white_and_strong() -> void:
	var l := SkyLighting.evaluate(12.0, 0.0, 0.0)
	check(l.sun_height > 0.8, "sun high at noon (%.2f)" % l.sun_height)
	check_near(l.light_dir.length(), 1.0, 0.001, "unit direction")
	check(l.light_energy > 1.4, "strong sun")
	check(l.light_color.b > 0.8, "near white")
	check(l.daylight > 0.99 and l.stars < 0.01, "full day, no stars")


func test_sunset_is_low_warm_and_glowing() -> void:
	var l := SkyLighting.evaluate(17.8, 0.0, 0.0)
	check(l.sun_height > 0.0 and l.sun_height < 0.15, "sun low (%.2f)" % l.sun_height)
	check(l.light_dir.x < 0.0, "setting in the west")
	check(l.light_color.r > l.light_color.b + 0.4, "warm light")
	check(l.glow > 0.5, "sunset glow (%.2f)" % l.glow)
	check(l.horizon.r > l.horizon.b, "warm horizon")


func test_sunrise_is_in_the_east() -> void:
	var l := SkyLighting.evaluate(6.3, 0.0, 0.0)
	check(l.light_dir.x > 0.5, "rising in the east")


func test_night_is_moonlit_dark_and_starry() -> void:
	var l := SkyLighting.evaluate(0.0, 0.0, 0.0)
	check(l.sun_height < -0.5, "sun well below")
	check(l.light_dir.y > 0.3, "moon above the horizon")
	check(l.light_energy < 0.3 and l.light_energy > 0.05, "dim moonlight")
	check(l.light_color.b > l.light_color.r, "cool moonlight")
	check(l.stars > 0.9, "stars out")
	check(l.zenith.get_luminance() < 0.05, "dark sky")
	check(l.exposure > 1.5, "eyes adjusted")


func test_overcast_dims_the_sun_and_greys_the_sky() -> void:
	var clear := SkyLighting.evaluate(12.0, 0.0, 0.0)
	var grey := SkyLighting.evaluate(12.0, 1.0, 0.0)
	check(grey.light_energy < clear.light_energy * 0.3, "sun dimmed")
	check(absf(grey.zenith.r - grey.zenith.b) < 0.1, "grey zenith")
	check(grey.cloud_coverage > 0.85, "sky full of cloud")
	check(clear.cloud_coverage < 0.25, "a few clouds when clear")
	check(grey.shadow_blur > clear.shadow_blur, "softer shadows")
	check(grey.sun_disc < 0.2, "no sun disc")


func test_storm_is_dark_and_foggy() -> void:
	var grey := SkyLighting.evaluate(12.0, 1.0, 0.0)
	var storm := SkyLighting.evaluate(12.0, 1.0, 1.0)
	check(storm.zenith.get_luminance() < grey.zenith.get_luminance() * 0.6, "darker sky")
	check(storm.fog_density > grey.fog_density * 1.5, "thicker fog")
	check(storm.light_energy < 0.1, "hardly any direct light")


func test_an_island_can_be_seen_from_a_kilometre_in_any_weather() -> void:
	var data := SkyData.new()
	for storm: float in [0.0, 0.5, 1.0]:
		for cover: float in [0.0, 0.5, 1.0]:
			var l := SkyLighting.evaluate(12.0, cover, storm)
			var seen := exp(-l.fog_density * data.min_visibility)
			check(seen >= data.visibility_floor - 0.001, "1 km visibility with storm %.1f, cloud %.1f (%.2f)" % [storm, cover, seen])


func test_hours_wrap() -> void:
	var a := SkyLighting.evaluate(25.0, 0.0, 0.0)
	var b := SkyLighting.evaluate(1.0, 0.0, 0.0)
	check_near(a.sun_height, b.sun_height, 0.0001, "25 h is 1 h")


func test_no_stars_at_sunset_and_dark_fog_floor_at_night() -> void:
	check(SkyLighting.evaluate(17.8, 0.0, 0.0).stars < 0.01, "no stars at sunset")
	check(SkyLighting.evaluate(0.0, 0.0, 0.0).fog_floor_color.get_luminance() < 0.1, "dark cloud sea at night")


func test_moon_and_milky_way_only_at_night() -> void:
	var night := SkyLighting.evaluate(1.0, 0.0, 0.0)
	var day := SkyLighting.evaluate(12.0, 0.0, 0.0)
	check(night.moon_disc > 0.9 and night.milky_way > 0.3, "night sky")
	check(day.milky_way < 0.01, "no milky way by day")
	check(night.moon_dir.y > 0.3, "moon up")


func test_clouds_follow_the_weather() -> void:
	var clear := SkyLighting.evaluate(12.0, 0.0, 0.0)
	var grey := SkyLighting.evaluate(12.0, 1.0, 0.0)
	var storm := SkyLighting.evaluate(12.0, 1.0, 1.0)
	check(grey.cloud_coverage > clear.cloud_coverage + 0.5, "more cover")
	check(storm.cloud_top > grey.cloud_top, "storm clouds tower")
	check(grey.cloud_base > 800.0 and storm.cloud_base > 800.0, "a ceiling above the ship, not a fog round it")
	check(storm.cloud_density > grey.cloud_density, "denser")
	check(SkyLighting.evaluate(17.8, 0.0, 0.0).fog_sun_scatter > 0.3, "sunset haze glows")
