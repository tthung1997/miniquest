shader_type canvas_item;
render_mode unshaded;

// Draws a crisp 1-doll-pixel rarity rim around the outer silhouette of a
// CanvasGroup (hero body + armour + boots) without painting over interior
// layers or altering gear colours. Higher tiers add a subtle rising sheen,
// pulse, and a whisper-soft 2nd-pixel outer halo.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 outline_color : source_color = vec4(1.0);
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed = 3.0;
uniform float shimmer_strength : hint_range(0.0, 1.0) = 0.0;
uniform float halo_alpha : hint_range(0.0, 1.0) = 0.0;
// Screen pixels per 1 local doll pixel, updated by PaperDoll for 1x/2x/stretch.
uniform vec2 pixel_scale = vec2(1.0, 1.0);

void fragment() {
	vec4 base = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (base.a > 0.1) {
		// CanvasGroup stores premultiplied alpha; un-premultiply before output.
		base.rgb /= base.a;
		COLOR = vec4(base.rgb * COLOR.rgb, base.a * COLOR.a);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE * max(pixel_scale, vec2(0.5));
		float near_cardinal = 0.0;
		near_cardinal = max(
			near_cardinal, textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), 0.0).a
		);
		near_cardinal = max(
			near_cardinal, textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), 0.0).a
		);
		near_cardinal = max(
			near_cardinal, textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), 0.0).a
		);
		near_cardinal = max(
			near_cardinal, textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), 0.0).a
		);

		float pulse = 1.0 - pulse_depth * (0.5 + 0.5 * sin(TIME * pulse_speed));
		if (near_cardinal > 0.5) {
			float doll_y = floor(SCREEN_UV.y / px.y);
			float wave = 0.5 + 0.5 * sin(doll_y * 0.28 + mod(TIME * 2.6, 6.2831853));
			float sheen = smoothstep(0.62, 0.98, wave) * shimmer_strength;
			vec3 rim_rgb = mix(outline_color.rgb, vec3(1.0, 0.98, 0.92), sheen);
			COLOR = vec4(rim_rgb * COLOR.rgb, rim_alpha * pulse * COLOR.a);
		} else if (halo_alpha > 0.001) {
			float near_outer = 0.0;
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(px.x, px.y), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(-px.x, px.y), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(px.x, -px.y), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(-px.x, -px.y), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(2.0 * px.x, 0.0), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV - vec2(2.0 * px.x, 0.0), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV + vec2(0.0, 2.0 * px.y), 0.0).a
			);
			near_outer = max(
				near_outer, textureLod(screen_texture, SCREEN_UV - vec2(0.0, 2.0 * px.y), 0.0).a
			);
			if (near_outer > 0.5) {
				COLOR = vec4(outline_color.rgb * COLOR.rgb, halo_alpha * pulse * COLOR.a);
			} else {
				COLOR = vec4(0.0);
			}
		} else {
			COLOR = vec4(0.0);
		}
	}
}
