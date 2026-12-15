shader_type spatial;
// A bullet hole torn through doped fabric (scripts/ship/control_surface_fx.gd): a ragged-edged
// quad, dark where you look through into the framework, with a lighter curled rim of torn cloth.
// The vertex colour's red is a per-hole seed so no two tears have the same outline.
render_mode cull_disabled, depth_prepass_alpha;

uniform vec3 inner_color : source_color = vec3(0.025, 0.025, 0.03);
uniform vec3 rim_color : source_color = vec3(0.5, 0.48, 0.42);
uniform vec3 scorch_color : source_color = vec3(0.09, 0.075, 0.06);

varying float seed;

void vertex() {
	seed = COLOR.r * 40.0;
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float a = atan(d.y, d.x);
	float edge = 0.62 + 0.13 * sin(a * 3.0 + seed) + 0.08 * sin(a * 7.0 + seed * 1.7) + 0.06 * sin(a * 13.0 + seed * 2.9);
	if (r > 1.0) {
		discard;
	}
	// Outside the tear: a scorched, dirty ring of fabric that fades out into the clean cover.
	float scorch = 1.0 - smoothstep(edge + 0.05, 1.0, r);
	if (r > edge + 0.12 && scorch < 0.15) {
		discard;
	}
	float ring = smoothstep(edge - 0.16, edge - 0.02, r);
	vec3 col = mix(inner_color, rim_color, ring);
	if (r > edge) {
		col = scorch_color;
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	ALPHA = r > edge ? scorch * 0.9 : 1.0;
}
