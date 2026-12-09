shader_type sky;

// The game's sky, driven by SkyLighting (IMPLEMENTATION.md §15, lighting): a gradient from the
// horizon to the zenith, a warm glow round a low sun, the sun's disc, and at night stars, the
// Milky Way and the moon with its phase. Directions are in world (sky) space; the
// environment's sky_rotation keeps them there as the ship turns. Clouds are drawn over this
// by clouds.gdshader. No TIME here, so the sky's radiance only updates when it changes.

uniform vec3 zenith_color : source_color = vec3(0.22, 0.42, 0.76);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.80, 0.90);
uniform vec3 ground_color : source_color = vec3(0.60, 0.66, 0.72);
uniform vec3 glow_color : source_color = vec3(1.0, 0.42, 0.16);
uniform float glow = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color : source_color = vec3(1.0);
uniform float sun_disc = 1.0;
uniform float stars = 0.0;
uniform float milky_way = 0.0;
uniform vec3 moon_dir = vec3(0.3, 0.6, -0.7);
uniform float moon_disc = 0.0;
uniform float moon_phase = 0.6;
uniform float flash = 0.0;

const float MOON_RADIUS = 0.018;
const vec3 GALAXY_NORMAL = vec3(0.42, 0.55, 0.72);

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash33(i).x;
	float n100 = hash33(i + vec3(1, 0, 0)).x;
	float n010 = hash33(i + vec3(0, 1, 0)).x;
	float n110 = hash33(i + vec3(1, 1, 0)).x;
	float n001 = hash33(i + vec3(0, 0, 1)).x;
	float n101 = hash33(i + vec3(1, 0, 1)).x;
	float n011 = hash33(i + vec3(0, 1, 1)).x;
	float n111 = hash33(i + vec3(1, 1, 1)).x;
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y), mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += vnoise(p) * a;
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

// One layer of stars: one per cell at most, jittered inside it, with its own brightness and colour.
vec3 star_layer(vec3 d, float cells, float chance, float size) {
	vec3 g = d * cells;
	vec3 cell = floor(g);
	vec3 r = hash33(cell);
	if (r.x > chance) {
		return vec3(0.0);
	}
	vec3 centre = cell + 0.5 + (hash33(cell + 13.1) - 0.5) * 0.7;
	float dist = length(g - centre);
	float b = pow(r.y, 6.0) * 1.6 + 0.08;
	float core = smoothstep(size, 0.0, dist);
	vec3 tint = mix(vec3(1.0, 0.78, 0.6), vec3(0.72, 0.82, 1.0), r.z);
	return tint * core * b;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, zenith_color, pow(clamp(h, 0.0, 1.0), 0.45));
	} else {
		col = mix(horizon_color, ground_color, clamp(-h * 4.0, 0.0, 1.0));
	}
	vec3 sd = normalize(sun_dir);
	float c = dot(d, sd);
	// Sunrise and sunset: a glow on the sun's side, strongest along the horizon.
	float around = pow(max(c, 0.0), 3.0) * 0.8 + pow(max(c, 0.0), 24.0) * 0.8;
	col += glow_color * glow * around * exp(-abs(h) * 4.0) * 2.2;

	if (!AT_CUBEMAP_PASS) {
		// The sun's disc and halo.
		float disc = smoothstep(0.99955, 0.9998, c);
		col += sun_color * sun_disc * (disc * 40.0 + pow(max(c, 0.0), 600.0) * 2.0);

		float above = smoothstep(-0.02, 0.25, h);  // thicker air near the horizon dims the night sky
		if (milky_way > 0.0) {
			float band_d = dot(d, normalize(GALAXY_NORMAL));
			float band = exp(-band_d * band_d / 0.035);
			float clouds = fbm(d * 7.0) * 0.7 + fbm(d * 23.0) * 0.3;
			float lanes = smoothstep(0.45, 0.75, fbm(d * 14.0 + 3.0)) * exp(-band_d * band_d / 0.004);
			float glow_mw = band * smoothstep(0.3, 0.8, clouds) * (1.0 - 0.8 * lanes);
			col += vec3(0.55, 0.6, 0.78) * glow_mw * milky_way * 0.09 * above;
			// More faint stars where the band is.
			col += star_layer(d, 900.0, 0.25 * band, 0.35) * milky_way * 0.35 * above;
		}
		if (stars > 0.0) {
			vec3 s = star_layer(d, 260.0, 0.2, 0.22) + star_layer(d, 520.0, 0.08, 0.3) * 0.5;
			col += s * stars * above;
		}
		if (moon_disc > 0.0) {
			vec3 md = normalize(moon_dir);
			float cm = dot(d, md);
			float sin_r = sin(MOON_RADIUS);
			vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(right, md);
			vec2 q = vec2(dot(d, right), dot(d, up)) / sin_r;
			float r2 = dot(q, q);
			// Halo round the moon.
			col += vec3(0.6, 0.68, 0.85) * moon_disc * (pow(max(cm, 0.0), 2000.0) * 0.25 + pow(max(cm, 0.0), 200.0) * 0.04);
			if (cm > 0.0 && r2 < 1.0) {
				float z = sqrt(1.0 - r2);
				vec3 n = q.x * right + q.y * up - z * md;  // surface normal, facing us
				float ph = moon_phase * 6.2832;
				vec3 light = cos(ph) * md + sin(ph) * right;
				float lit = smoothstep(-0.05, 0.12, dot(n, light));
				float maria = 0.72 + 0.28 * smoothstep(0.35, 0.65, fbm(vec3(q * 2.2, 5.0)));
				float edge = smoothstep(1.0, 0.92, r2);
				vec3 moon = vec3(0.98, 0.96, 0.9) * maria * (lit * 1.6 + 0.025);
				col = mix(col, moon, edge * moon_disc);
			}
		}
	}
	// Lightning lights the whole sky for an instant.
	col += vec3(0.7, 0.75, 0.92) * flash * 0.15;
	COLOR = col;
}
