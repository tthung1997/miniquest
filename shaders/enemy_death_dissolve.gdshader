shader_type canvas_item;

// Briarwood Ink & Brass ordered 4x4 Bayer-dither pixel dissolve for defeated
// enemies. Dissolves crisply on the sprite's native pixel grid with a warm
// antique-brass / ember edge band before pixels vanish.

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hot_color : source_color = vec4(0.922, 0.792, 0.459, 1.0);
uniform vec4 ember_color : source_color = vec4(0.969, 0.525, 0.173, 1.0);
uniform vec4 soot_color : source_color = vec4(0.094, 0.078, 0.145, 1.0);

const float BAYER[16] = float[16](
	0.0 / 16.0, 8.0 / 16.0, 2.0 / 16.0, 10.0 / 16.0,
	12.0 / 16.0, 4.0 / 16.0, 14.0 / 16.0, 6.0 / 16.0,
	3.0 / 16.0, 11.0 / 16.0, 1.0 / 16.0, 9.0 / 16.0,
	15.0 / 16.0, 7.0 / 16.0, 13.0 / 16.0, 5.0 / 16.0
);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a < 0.05) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = floor(UV / TEXTURE_PIXEL_SIZE);
		int bx = int(mod(px.x, 4.0));
		int by = int(mod(px.y, 4.0));
		float threshold = BAYER[by * 4 + bx];
		// Slight bottom-up bias so the creature crumbles upward into embers.
		float mask = mix(threshold, 1.0 - UV.y, 0.25);
		float cut = progress * 1.2;
		if (cut > mask + 0.04) {
			COLOR = vec4(0.0);
		} else {
			vec3 rgb = base.rgb * COLOR.rgb;
			float dist = (mask + 0.04) - cut;
			if (progress > 0.01 && dist < 0.16) {
				float edge_t = clamp(dist / 0.16, 0.0, 1.0);
				vec3 glow = mix(hot_color.rgb, ember_color.rgb, edge_t);
				rgb = mix(glow, soot_color.rgb, smoothstep(0.55, 1.0, edge_t) * 0.45);
			} else if (progress > 0.01) {
				rgb = mix(rgb, soot_color.rgb, progress * 0.35);
			}
			COLOR = vec4(rgb, base.a * COLOR.a);
		}
	}
}
