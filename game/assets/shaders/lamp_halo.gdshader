shader_type spatial;
// The glow and haze round a bare bulb (IMPLEMENTATION.md §15, lighting): a camera-facing sprite
// at the bulb, added over the scene. It's drawn without the depth test and hides itself per pixel
// wherever the scene is in front of the bulb, so it wraps over the ceiling behind a lamp but not
// through a wall in front of one.
render_mode blend_add, unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.84, 0.64);
uniform float energy = 0.55;
// Fades out this close to the bulb (m), so the halo never fills the view.
uniform float near_fade = 0.6;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

void vertex() {
	// Face the camera, keeping the node's position and scale.
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r2 = dot(d, d);
	if (r2 >= 1.0) {
		discard;
	}
	// A tight glow round the bulb and a wide, faint haze.
	float glow = exp(-r2 * 30.0) * 1.4 + exp(-r2 * 5.0) * 0.32;
	glow *= 1.0 - r2;

	float bulb_z = -NODE_POSITION_VIEW.z;
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_z = -view.z / view.w;
	// Hidden where something stands in front of the bulb (with a little give for its own cage).
	float visible = clamp((scene_z - (bulb_z - 0.25)) / 0.2, 0.0, 1.0);
	float near = smoothstep(near_fade * 0.5, near_fade * 1.5, bulb_z);
	ALBEDO = color * energy * glow * visible * near;
}
