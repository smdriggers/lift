shader_type spatial;
// A bullet hole seen from outside the hull (BulletHoles, IMPLEMENTATION.md §15): a dark disc,
// lying on the cover just outside it, one MultiMesh instance per hole. Never drawn smaller than
// min_angle on screen, fading to make up, so distant holes don't sparkle.
render_mode blend_mix, unshaded, cull_back, depth_draw_never, fog_disabled;

uniform vec4 hole_color : source_color = vec4(0.03, 0.03, 0.03, 0.85);
uniform float min_angle = 0.0015;

varying float v_alpha;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float k = max(1.0, length(centre) * min_angle / max(size, 1e-4));
	VERTEX.xy *= k;
	v_alpha = 1.0 / (k * k);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0) {
		discard;
	}
	ALBEDO = hole_color.rgb;
	ALPHA = hole_color.a * v_alpha * smoothstep(1.0, 0.6, d);
}
