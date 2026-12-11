@tool
class_name SkyApply
extends RefCounted

## Puts a SkyLighting state on the sun and the environment (IMPLEMENTATION.md §15, lighting).
## Shared by the game (TestWorld) and the editor's ship preview (ShipPreview), so both look the
## same. The sun, the sky's fill lights (SkyFill) and the environment are nodes in their scenes;
## the environment's fixed settings (SSAO, glow, ambient, tonemapping) are in
## assets/data/sky_environment.tres.


static func apply(l: SkyLighting, sun: DirectionalLight3D, env: Environment, fill: SkyFill = null) -> void:
	if fill != null:
		fill.apply(l)
	ShipLamp.set_daylight(l.daylight)
	if sun != null:
		var travel := -l.light_dir
		var up := Vector3.UP if absf(travel.y) < 0.99 else Vector3.FORWARD
		sun.basis = Basis.looking_at(travel, up)
		sun.light_color = l.light_color
		sun.light_energy = l.light_energy
		sun.shadow_blur = l.shadow_blur
		sun.visible = l.light_energy > 0.001
	if env == null:
		return
	var mat := env.sky.sky_material as ShaderMaterial if env.sky != null else null
	if mat != null:
		mat.set_shader_parameter("zenith_color", l.zenith)
		mat.set_shader_parameter("horizon_color", l.horizon)
		mat.set_shader_parameter("ground_color", l.ground)
		mat.set_shader_parameter("glow_color", l.glow_color)
		mat.set_shader_parameter("glow", l.glow)
		mat.set_shader_parameter("sun_dir", l.sun_dir)
		mat.set_shader_parameter("sun_color", l.light_color if l.sun_height > 0.0 else Color(1.0, 0.5, 0.2))
		mat.set_shader_parameter("sun_disc", l.sun_disc)
		mat.set_shader_parameter("stars", l.stars)
		mat.set_shader_parameter("milky_way", l.milky_way)
		mat.set_shader_parameter("moon_dir", l.moon_dir)
		mat.set_shader_parameter("moon_disc", l.moon_disc)
		mat.set_shader_parameter("moon_phase", l.moon_phase)
	env.tonemap_exposure = l.exposure
	env.fog_light_color = l.fog_color
	env.fog_density = l.fog_density
	env.fog_sun_scatter = l.fog_sun_scatter
