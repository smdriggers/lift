shader_type spatial;
// The visible shaft of an island's searchlight (scripts/world/searchlight.gd): a long cone,
// added over the scene. It fades to nothing at its edges (so it reads as soft light in haze, not
// a solid tube) and along its length, and is dimmed by day.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.85, 0.92, 1.0);
// Overall brightness: the script dims it by day.
uniform float intensity = 1.0;
// How much of the far end is faded out (0..1).
uniform float far_fade = 0.75;

varying float along;
varying vec3 vnormal;
varying vec3 vview;

void vertex() {
	// 0 at the lamp, 1 at the far end (the cone is built about its own centre, height 1 unit).
	along = clamp(VERTEX.y + 0.5, 0.0, 1.0);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(facing, 2.2);
	float length_fade = (1.0 - along * far_fade) * smoothstep(0.0, 0.04, along);
	ALBEDO = color * intensity * edge * length_fade * 0.22;
}
