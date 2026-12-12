shader_type spatial;
// A beam of sunlight in through a bullet hole (BulletHoles, IMPLEMENTATION.md §15): light caught
// by the dust in the air, not a light. One MultiMesh instance per hole facing the sun: an open
// tube from the hole (y = 0) to where the beam stops (y = 1). INSTANCE_CUSTOM is (length m, width
// at the hole m, brightness, spread per m); COLOR the sun's colour. Brightest down its middle and
// fading with distance; never thinner than min_angle on screen, dimmed to make up.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform float min_angle = 0.0015;
uniform float fade_length = 8.0;

varying float v_along;
varying float v_len;
varying float v_gain;
varying vec3 v_color;

void vertex() {
	float len = INSTANCE_CUSTOM.x;
	float width = INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.w * VERTEX.y * len;
	vec3 axis = (MODELVIEW_MATRIX * vec4(0.0, VERTEX.y, 0.0, 1.0)).xyz;
	float k = max(1.0, length(axis) * min_angle / max(width, 1e-4));
	// The instance's x and z are unit: the tube's width is set here.
	VERTEX.xz *= 0.5 * width * k;
	v_gain = INSTANCE_CUSTOM.z * INSTANCE_CUSTOM.y / (width * k);
	v_along = VERTEX.y * len;
	v_len = len;
	v_color = COLOR.rgb;
}

void fragment() {
	// Brightest where the tube is seen face on (its middle), nothing at its edges.
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float fade = exp(-v_along / fade_length);
	fade *= smoothstep(0.0, 0.03, v_along) * (1.0 - smoothstep(v_len - 0.05, v_len, v_along));
	ALBEDO = v_color * v_gain * edge * edge * edge * fade;
}
