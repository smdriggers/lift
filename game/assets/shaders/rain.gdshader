shader_type spatial;
// Rain streaks (scripts/world/rain_fx.gd): thousands of thin quads in a box round the camera,
// moved entirely here. Each streak's place is a fixed random point in the box plus `drift` (how
// far the air has carried the rain past the ship), wrapped round the camera so there's always
// rain about you. A streak lies along `fall_dir` (the rain's motion past the ship), so a fast
// ship drags it nearly flat. Streaks inside the envelope or one of the cabins are hidden, so it
// only rains outside: on the windows' view, the dorsal gun, the gondolas' side windows.
render_mode blend_mix, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.75, 0.82, 0.9, 0.3);
uniform float box = 70.0;
uniform vec3 drift = vec3(0.0);
uniform vec3 fall_dir = vec3(0.0, -1.0, 0.0);
uniform float streak_length = 1.0;
uniform float streak_width = 0.018;
// 0..1: the share of streaks that show.
uniform float amount = 1.0;
// The hull's envelope (see clouds.gdshader) and the cabins' boxes, in ship space.
uniform vec3 hull_centre = vec3(0.0, 14.5, 0.0);
uniform vec2 hull_size = vec2(15.25, 118.3);
uniform vec3 cabin_centre[5];
uniform vec3 cabin_half[5];

varying float fade;

bool in_hull(vec3 p) {
	vec3 q = p - hull_centre;
	float r = length(q.xy) / hull_size.x;
	float z = abs(q.z) / hull_size.y;
	return r * r + z * z * z * z < 1.0;
}

bool in_cabin(vec3 p) {
	for (int i = 0; i < 5; i++) {
		vec3 d = abs(p - cabin_centre[i]) - cabin_half[i];
		if (max(d.x, max(d.y, d.z)) < 0.0) {
			return true;
		}
	}
	return false;
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 rel = mod(base + drift - cam + vec3(box * 0.5), vec3(box)) - vec3(box * 0.5);
	vec3 wp = cam + rel;
	float h = INSTANCE_CUSTOM.x;
	fade = (1.0 - smoothstep(0.32, 0.5, length(rel) / box)) * (0.5 + 0.5 * INSTANCE_CUSTOM.y);
	if (h > amount || in_hull(wp) || in_cabin(wp)) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec3 dir = normalize(fall_dir);
		vec3 to_cam = normalize(cam - wp);
		vec3 side = cross(dir, to_cam);
		side = length(side) > 0.0001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
		float dist = length(cam - wp);
		float w = max(streak_width, dist * 0.0012);
		float len = streak_length * (0.7 + 0.6 * INSTANCE_CUSTOM.y);
		vec3 v = wp + side * VERTEX.x * w + dir * VERTEX.y * len;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
	}
}

void fragment() {
	// Thin in the middle, soft at the long edges.
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = color.rgb;
	ALPHA = color.a * fade * across * smoothstep(0.0, 0.5, along);
}
