@tool
class_name SkyLighting
extends RefCounted

## Turns the sky state (time of day, cloud cover, storm) into lighting: the sun or moon, the
## sky's colours, fog and exposure. Pure logic: no Node dependencies (IMPLEMENTATION.md §15).
## Directions are in world space: +Y up, the sun rising in +X (east) and setting in -X,
## passing through +Z at midday.

## Direction TO the light (sun by day, moon by night).
var light_dir: Vector3 = Vector3.UP
var light_color: Color = Color.WHITE
var light_energy: float = 0.0
## Direction to the sun even below the horizon (for the sky's glow and disc).
var sun_dir: Vector3 = Vector3.UP
## Sun height: sin(elevation), -1..1.
var sun_height: float = 0.0
## 0 at night, 1 in full day.
var daylight: float = 0.0
## 0..1, the warm low-sun light of sunrise and sunset.
var golden: float = 0.0
## 0..1, how much the sky is hidden by cloud (cloud cover and storm together).
var overcast: float = 0.0
var zenith: Color
var horizon: Color
var ground: Color
var glow_color: Color
var glow: float = 0.0
var sun_disc: float = 0.0
var stars: float = 0.0
var exposure: float = 1.0
var fog_color: Color
var fog_density: float = 0.0
## The fog floor's colour (the cloud sea below).
var fog_floor_color: Color
## Direction to the moon, and how bright its disc is (hidden by day).
var moon_dir: Vector3 = Vector3.UP
var moon_disc: float = 0.0
var moon_phase: float = 0.5
var milky_way: float = 0.0
## Cloud layer (world altitude), how much of the sky it covers, density, and how dark a storm
## makes it.
var cloud_base: float = 0.0
var cloud_top: float = 0.0
var cloud_coverage: float = 0.0
var cloud_density: float = 0.0
var cloud_darkness: float = 0.0
## Light the clouds get from the sky around them.
var cloud_ambient: Color
## Haze glowing round the sun (Environment.fog_sun_scatter).
var fog_sun_scatter: float = 0.0
## Softer shadows under cloud.
var shadow_blur: float = 1.0


static func evaluate(hour: float, cloud_cover: float, storm: float, data: SkyData = null) -> SkyLighting:
	if data == null:
		data = SkyData.new()
	var r := SkyLighting.new()
	cloud_cover = clampf(cloud_cover, 0.0, 1.0)
	storm = clampf(storm, 0.0, 1.0)
	hour = fposmod(hour, 24.0)

	# Sun path: up at sunrise in the east, highest at midday, down at sunset in the west.
	var day_len := data.sunset_hour - data.sunrise_hour
	var t := (hour - data.sunrise_hour) / day_len  # 0 at sunrise, 1 at sunset
	var elev := deg_to_rad(data.noon_elevation_deg) * sin(PI * t)
	if t < 0.0 or t > 1.0:
		# Below the horizon at night, deepest at midnight.
		var tn := fposmod(hour - data.sunset_hour, 24.0) / (24.0 - day_len)
		elev = -deg_to_rad(data.noon_elevation_deg) * sin(PI * tn)
	var az := PI * clampf(t, -0.25, 1.25)
	var flat := Vector3(cos(az), 0.0, sin(az))
	r.sun_dir = (flat * cos(elev) + Vector3.UP * sin(elev)).normalized()
	var s := sin(elev)
	r.sun_height = s

	r.daylight = smoothstep(-0.12, 0.22, s)
	r.golden = clampf(1.0 - absf(s - 0.03) / 0.2, 0.0, 1.0)
	r.golden = r.golden * r.golden * (3.0 - 2.0 * r.golden)
	r.overcast = clampf(pow(cloud_cover, 1.5) + storm, 0.0, 1.0)

	# Direct light: the sun, fading out at the horizon, then the moon.
	var dim := 1.0 - data.overcast_dimming * clampf(cloud_cover, 0.0, 1.0)
	dim *= 1.0 - data.storm_dimming * storm
	dim = maxf(dim, 0.02)
	var sun_e := data.sun_energy * smoothstep(-0.02, 0.12, s) * dim
	var moon_e := data.moon_energy * (1.0 - smoothstep(-0.12, -0.02, s)) * dim
	if sun_e >= moon_e:
		r.light_dir = r.sun_dir if s > 0.02 else (flat * cos(0.02) + Vector3.UP * sin(0.02)).normalized()
		r.light_color = data.low_sun_color.lerp(data.noon_sun_color, smoothstep(0.05, 0.45, s))
		r.light_energy = sun_e
	var me := deg_to_rad(data.moon_elevation_deg)
	r.moon_dir = Vector3(0.3 * cos(me), sin(me), -0.95 * cos(me)).normalized()
	if sun_e < moon_e:
		r.light_dir = r.moon_dir
		r.light_color = data.moon_color
		r.light_energy = moon_e

	# Sky colours: night to day, warmed near the horizon by a low sun, then greyed by cloud.
	var zen := data.night_zenith.lerp(data.day_zenith, r.daylight)
	var hor := data.night_horizon.lerp(data.day_horizon, r.daylight)
	zen = zen.lerp(data.golden_zenith, r.golden * 0.55)
	hor = hor.lerp(data.golden_horizon, r.golden * 0.75)
	var grey := data.overcast_night.lerp(data.overcast_day, r.daylight)
	grey = grey.lerp(data.storm_color * maxf(r.daylight, 0.12), storm)
	r.zenith = zen.lerp(grey * 0.85, r.overcast)
	r.horizon = hor.lerp(grey, r.overcast)
	r.ground = r.horizon * 0.82
	r.glow_color = data.golden_glow
	r.glow = r.golden * (1.0 - r.overcast)
	r.sun_disc = smoothstep(-0.03, 0.02, s) * (1.0 - r.overcast) * (1.0 - r.overcast)
	r.stars = (1.0 - smoothstep(-0.2, -0.04, s)) * (1.0 - r.overcast)

	r.exposure = lerpf(data.night_exposure, data.day_exposure, r.daylight)
	r.exposure = lerpf(r.exposure, maxf(r.exposure, data.storm_exposure), storm)
	r.fog_color = r.horizon.lerp(r.zenith, 0.35 * r.golden)
	r.fog_density = data.base_fog_density * lerpf(1.0, data.overcast_fog, cloud_cover) * lerpf(1.0, data.storm_fog, storm)
	# Never so thick that an island can't be seen from data.min_visibility away.
	r.fog_density = minf(r.fog_density, -log(data.visibility_floor) / data.min_visibility)

	r.moon_phase = data.moon_phase
	r.moon_disc = (1.0 - r.daylight * 0.85) * (1.0 - r.overcast)
	r.milky_way = data.milky_way * r.stars

	r.cloud_base = lerpf(data.cloud_base, data.overcast_cloud_base, cloud_cover * cloud_cover)
	r.cloud_base = lerpf(r.cloud_base, data.storm_cloud_base, storm)
	r.cloud_top = lerpf(data.cloud_top, data.storm_cloud_top, storm)
	r.cloud_coverage = lerpf(data.coverage_clear, data.coverage_overcast, maxf(cloud_cover, storm))
	r.cloud_density = data.cloud_density * lerpf(1.0, 2.5, storm)
	r.cloud_darkness = storm
	r.cloud_ambient = r.zenith.lerp(r.horizon, 0.5) * lerpf(1.0, 0.6, storm)
	r.fog_sun_scatter = r.golden * (1.0 - r.overcast) * 0.6

	r.shadow_blur = lerpf(1.5, 6.0, r.overcast)
	r.fog_floor_color = r.horizon.lerp(Color(0.86, 0.88, 0.91) * maxf(r.daylight, 0.05), 0.35 * (1.0 - storm))
	return r
