shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled, blend_premul_alpha, shadows_disabled;

// Volumetric cloud layer (IMPLEMENTATION.md §15, clouds): a full-screen pass that raymarches a
// slab of cloud between cloud_base and cloud_top (world altitude). It stops at the scene's
// depth, so the ship, islands and the fog floor hide the clouds behind them, and the glass
// (drawn after) shows them. Lit by the sun or moon, the sky, and lightning.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler3D shape_noise : filter_linear, repeat_enable;
uniform sampler3D detail_noise : filter_linear, repeat_enable;
uniform sampler2D weather_map : filter_linear, repeat_enable;
uniform mat4 scene_to_world;
uniform float cloud_base = 420.0;
uniform float cloud_top = 1500.0;
uniform float coverage = 0.3;
uniform float density = 0.035;
uniform float darkness = 0.0;
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 light_color : source_color = vec3(1.0);
uniform float light_energy = 1.0;
uniform vec3 ambient_color : source_color = vec3(0.6, 0.7, 0.8);
uniform vec3 horizon_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec2 wind_offset = vec2(0.0);
uniform vec3 flash_pos = vec3(0.0);
uniform float flash = 0.0;
uniform float max_distance = 18000.0;
uniform float haze_distance = 9000.0;
uniform float shape_scale = 3200.0;
uniform float detail_scale = 520.0;
uniform float weather_scale = 14000.0;
// The hull in scene (ship) space: no cloud inside the envelope. A superellipsoid round the hull
// axis: centre, (radius, half length). And none within near_clear of the eye (cars, gondolas).
uniform vec3 hull_centre = vec3(0.0, 14.5, 0.0);
uniform vec2 hull_size = vec2(15.25, 118.3);
uniform float near_clear = 3.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (12.566 * pow(1.0 + g2 - 2.0 * g * c, 1.5));
}

bool in_hull(vec3 p) {
	vec3 q = p - hull_centre;
	float r = length(q.xy) / hull_size.x;
	float z = abs(q.z) / hull_size.y;
	return r * r + z * z * z * z < 1.0;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float cloud_at(vec3 p, bool detail) {
	float h = (p.y - cloud_base) / (cloud_top - cloud_base);
	if (h < 0.0 || h > 1.0) {
		return 0.0;
	}
	vec2 q = p.xz + wind_offset;
	float w = texture(weather_map, q / weather_scale).r;
	// Flat bases, rounded tops; where the weather map is high the clouds tower.
	float profile = smoothstep(0.0, 0.07, h) * smoothstep(1.0, 0.25 + 0.55 * w, h);
	float shape = texture(shape_noise, vec3(q.x, p.y * 1.8, q.y) / shape_scale).r;
	float base = shape * profile * (0.45 + 0.75 * w);
	float d = clamp((base - (1.0 - coverage)) / max(coverage, 0.05), 0.0, 1.0);
	if (!detail || d <= 0.0) {
		return d;
	}
	float det = texture(detail_noise, vec3(q.x, p.y * 1.3, q.y) / detail_scale).r;
	return clamp(d - det * 0.3 * (1.0 - d), 0.0, 1.0);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).x;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 cam_s = INV_VIEW_MATRIX[3].xyz;
	vec3 pos_s = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	vec3 dir_s = normalize(pos_s - cam_s);
	float scene_d = depth <= 1e-7 ? 1e9 : length(pos_s - cam_s);
	vec3 ro = (scene_to_world * vec4(cam_s, 1.0)).xyz;
	vec3 rd = normalize(mat3(scene_to_world) * dir_s);

	float t0 = 0.0;
	float t1 = max_distance;
	if (abs(rd.y) > 1e-5) {
		float ta = (cloud_base - ro.y) / rd.y;
		float tb = (cloud_top - ro.y) / rd.y;
		t0 = max(min(ta, tb), 0.0);
		t1 = max(ta, tb);
	} else if (ro.y < cloud_base || ro.y > cloud_top) {
		discard;
	}
	t1 = min(t1, min(max_distance, scene_d));
	t0 = max(t0, near_clear);
	if (t1 <= t0 || coverage <= 0.0) {
		discard;
	}

	const int STEPS = 72;
	float len = t1 - t0;
	// Steps grow with distance: fine near the ship, coarse far off.
	float growth = 1.045;
	float dt = len * (growth - 1.0) / (pow(growth, float(STEPS)) - 1.0);
	dt = max(dt, 12.0);
	// Interleaved gradient noise breaks the steps into fine grain instead of bands.
	float ign = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	// Each step integrates the whole segment it covers (the last one cut at the scene), with the
	// sample jittered inside it: short rays in a room get a smooth sliver, not speckle.
	float ts = t0;
	float cos_l = dot(rd, light_dir);
	float phase = mix(hg(cos_l, 0.55), hg(cos_l, -0.2), 0.35) * 12.566;
	float T = 1.0;
	vec3 L = vec3(0.0);
	float t_hit = -1.0;
	for (int i = 0; i < STEPS; i++) {
		if (ts >= t1 || T < 0.015) {
			break;
		}
		float te = min(ts + dt, t1);
		float seg = te - ts;
		float t = ts + seg * ign;
		vec3 p = ro + rd * t;
		float d = in_hull(cam_s + dir_s * t) ? 0.0 : cloud_at(p, true);
		if (d > 0.001) {
			if (t_hit < 0.0) {
				t_hit = t;
			}
			float sigma = d * density;
			// Light reaching this point through the cloud above it.
			float od = 0.0;
			float ls = 45.0;
			vec3 lp = p;
			for (int j = 0; j < 5; j++) {
				lp += light_dir * ls;
				od += cloud_at(lp, false) * ls;
				ls *= 1.7;
			}
			float tl = exp(-od * density * 0.9) + 0.25 * exp(-od * density * 0.2);
			float powder = 1.0 - exp(-d * 6.0);
			float hgt = clamp((p.y - cloud_base) / (cloud_top - cloud_base), 0.0, 1.0);
			vec3 sun = light_color * light_energy * tl * phase * mix(0.5, 1.0, powder);
			vec3 amb = ambient_color * mix(0.35, 1.1, hgt);
			vec3 c = (sun + amb) * (1.0 - 0.75 * darkness);
			c += vec3(0.75, 0.8, 1.0) * flash * 6.0 * exp(-length(p - flash_pos) / 900.0);
			float a = exp(-sigma * seg);
			L += T * (1.0 - a) * c;
			T *= a;
		}
		ts = te;
		dt *= growth;
	}
	float alpha = 1.0 - T;
	if (alpha < 0.002) {
		discard;
	}
	// Distant cloud fades into the haze of the horizon.
	float haze = 1.0 - exp(-max(t_hit, 0.0) / haze_distance);
	L = mix(L, horizon_color * alpha, haze * 0.85);
	ALBEDO = L;
	ALPHA = alpha;
}
