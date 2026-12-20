shader_type canvas_item;
// Full-screen look pass (desktop High only): speed-reactive radial blur and
// chromatic aberration, a gentle filmic grade (soft S-curve, cool shadows,
// warm highlights, a little extra saturation), fine grain and a soft vignette.
// Everything is kept subtle so night scenes do not crush to black.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.30;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.028;
uniform float grade_strength : hint_range(0.0, 1.0) = 0.65;
uniform float saturation : hint_range(0.0, 2.0) = 1.07;

float hash21(vec2 p) {
	p = fract(p * vec2(233.34, 851.73));
	p += dot(p, p + 23.45);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float d = length(dir);

	vec3 col = texture(screen_tex, uv).rgb;
	float blur = speed * speed * 0.045;
	if (blur > 0.0015) {
		col = col * 0.4;
		for (int i = 1; i < 6; i++) {
			float t = float(i) / 5.0;
			col += texture(screen_tex, uv - dir * blur * t).rgb * (0.6 / 5.0);
		}
	}

	float ca = 0.0022 * speed * d;
	if (ca > 0.0001) {
		col.r = mix(col.r, texture(screen_tex, uv - dir * ca).r, 0.65);
		col.b = mix(col.b, texture(screen_tex, uv + dir * ca).b, 0.65);
	}

	// ---- filmic grade -----------------------------------------------------
	vec3 g = clamp(col, 0.0, 1.0);
	// Soft S-curve: deepens mid tones a touch, keeps blacks and whites open.
	vec3 sc = g * g * (3.0 - 2.0 * g);
	g = mix(g, sc, 0.26 * grade_strength);
	// Split toning: cool the shadows, warm the highlights very slightly.
	float luma = dot(g, vec3(0.2126, 0.7152, 0.0722));
	vec3 shadow_tint = vec3(0.965, 0.99, 1.035);
	vec3 high_tint = vec3(1.035, 1.005, 0.965);
	g *= mix(vec3(1.0), mix(shadow_tint, high_tint, smoothstep(0.06, 0.72, luma)), grade_strength);
	// Saturation.
	float luma2 = dot(g, vec3(0.2126, 0.7152, 0.0722));
	g = mix(vec3(luma2), g, mix(1.0, saturation, grade_strength));
	col = clamp(mix(col, g, 0.9), 0.0, 1.0);

	// Vignette + fine animated grain.
	float vig = smoothstep(0.28, 0.95, d);
	col *= 1.0 - vignette * vig;
	col *= 1.0 - 0.06 * speed * vig;
	col += (hash21(uv * vec2(1920.0, 1080.0) + vec2(TIME * 60.0)) - 0.5) * grain_amount;
	COLOR = vec4(col, 1.0);
}
