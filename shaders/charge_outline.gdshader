shader_type canvas_item;

// Draws a crisp pulsing glowing ember-orange silhouette outline around a
// charging boss (Elder Bear) with a subtle warm inner edge highlight.
// Requires >= 2px transparent margin inside each animation frame.

uniform vec4 outer_color : source_color = vec4(1.0, 0.416, 0.102, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.667, 0.133, 1.0);
uniform float pulse_speed = 9.0;
uniform float glow_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	vec2 px = TEXTURE_PIXEL_SIZE;
	float near1 = 0.0;
	float near2 = 0.0;
	float inner_open = 0.0;
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			if (dx == 0 && dy == 0) {
				continue;
			}
			float a = texture(TEXTURE, UV + vec2(float(dx), float(dy)) * px).a;
			near1 = max(near1, a);
			inner_open = max(inner_open, 1.0 - a);
		}
	}
	for (int dy = -2; dy <= 2; dy += 2) {
		for (int dx = -2; dx <= 2; dx += 2) {
			near2 = max(near2, texture(TEXTURE, UV + vec2(float(dx), float(dy)) * px).a);
		}
	}
	float pulse = 0.84 + 0.16 * sin(TIME * pulse_speed);
	if (base.a < 0.1) {
		if (near1 > 0.5) {
			vec3 rim = mix(outer_color.rgb, inner_color.rgb, 0.35 * pulse);
			COLOR = vec4(rim, pulse * glow_strength);
		} else if (near2 > 0.5) {
			COLOR = vec4(outer_color.rgb, 0.35 * pulse * glow_strength);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		// Subtle warm ember rim on silhouette edge pixels without washing out interior details.
		float rim_mask = step(0.5, inner_open) * 0.24 * pulse * glow_strength;
		COLOR = vec4(mix(base.rgb, inner_color.rgb, rim_mask), base.a);
	}
}
