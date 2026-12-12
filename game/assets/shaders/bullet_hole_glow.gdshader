shader_type spatial;
// Light through a bullet hole, seen from inside the hull (BulletHoles, IMPLEMENTATION.md §15).
// One instance per hole in a MultiMesh: a small soft disc that always faces the camera, at the
// hole just inside the cover. INSTANCE_CUSTOM is (outward normal, brightness); COLOR the light's
// colour. It's hidden from outside the hull (the cover is in front of it anyway, but a disc
// grown for distance could poke through), and never drawn smaller than min_angle on screen:
// a distant hole stays a steady point instead of sparkling, dimmed to make up.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, fog_disabled;

uniform float min_angle = 0.0015;

varying float v_gain;
varying vec3 v_color;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float s = max(size, length(centre) * min_angle);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(INSTANCE_CUSTOM.xyz, 0.0)).xyz);
	// The camera is on the outside of the cover here: hide it.
	float inside = step(dot(n, -centre), 0.0);
	v_gain = INSTANCE_CUSTOM.w * (size * size) / (s * s) * inside;
	v_color = COLOR.rgb;
	VERTEX = centre + vec3(VERTEX.xy * s * inside, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0) {
		discard;
	}
	float core = 1.0 - d;
	ALBEDO = v_color * v_gain * core * core * 3.0;
}
