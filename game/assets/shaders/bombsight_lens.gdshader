shader_type canvas_item;

// Bombsight eyepiece (BombsightStation): black outside a round lens, barrel distortion toward
// the rim like a real optic, a darkened rim, and etched graduated crosshairs in the middle.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
// Lens radius as a fraction of the screen height.
uniform float radius = 0.44;
// Barrel (fisheye) strength at the rim.
uniform float barrel = 0.45;
uniform vec4 line_color : source_color = vec4(0.03, 0.03, 0.03, 0.92);

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / res.y;
	// Height-normalised coordinates about the centre, then in lens radii.
	vec2 p = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	vec2 l = p / radius;
	float r = length(l);
	float px = SCREEN_PIXEL_SIZE.y / radius;

	// Fisheye: sample further out as we approach the rim, so the edge of the view bunches up.
	vec2 q = p * (1.0 + barrel * r * r);
	vec2 uv = q / vec2(aspect, 1.0) + 0.5;
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;
	col *= 1.0 - 0.65 * smoothstep(0.65, 1.0, r);

	// Crosshairs with a small open centre, and graduations every 0.1 lens radius
	// (longer every 0.5).
	float lw = 1.0 * px;
	float line = 0.0;
	if (r < 0.96) {
		float gap = 0.035;
		if (abs(l.x) < lw && abs(l.y) > gap) line = 1.0;
		if (abs(l.y) < lw && abs(l.x) > gap) line = 1.0;
		for (int axis = 0; axis < 2; axis++) {
			float along = axis == 0 ? l.x : l.y;
			float across = axis == 0 ? l.y : l.x;
			float step_ = 0.1;
			float d = abs(along - round(along / step_) * step_);
			float major = abs(fract(along / 0.5 + 0.5) - 0.5) * 0.5 < 0.5 * lw ? 1.0 : 0.0;
			float tick = mix(0.025, 0.06, major);
			if (d < lw * 0.9 && abs(across) < tick && abs(along) > gap) line = 1.0;
		}
	}
	col = mix(col, line_color.rgb, line * line_color.a);

	// Black outside the lens, with a soft edge.
	float inside = 1.0 - smoothstep(1.0 - 2.0 * px, 1.0, r);
	COLOR = vec4(col * inside, 1.0);
}
