shader_type spatial;
// The inside face of the outer cover (IMPLEMENTATION.md §15, lighting). The doped fabric lets a
// little of the sun (or moon, or a lightning flash) through where it falls on the outside, so the
// cover glows faintly on the lit side of the hull and stays dark on the far side.
// The outside face is drawn by the envelope's ordinary material; this mesh is culled the other way.
render_mode cull_front, fog_disabled;

uniform vec3 albedo : source_color = vec3(0.62, 0.6, 0.56);
// Light let through the fabric from a directional light on its outside.
uniform vec3 transmission : source_color = vec3(0.26, 0.21, 0.14);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.2;
}

void light() {
	// NORMAL faces into the hull here (the back face, flipped).
	float ndl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += max(ndl, 0.0) * ATTENUATION * LIGHT_COLOR / PI;
	// Through the fabric from outside: the hull is convex, so wherever the outside faces a
	// directional light it's lit (the shadow map can't say so: this surface is its own occluder).
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += max(-ndl, 0.0) * LIGHT_COLOR / PI * transmission / max(albedo, vec3(0.01));
	}
}
