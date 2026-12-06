shader_type canvas_item;
// Full-screen look pass: speed-reactive radial blur and chromatic aberration,
// film grain and a soft vignette.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float speed : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.035;

float hash21(vec2 p) {
	p = fract(p * vec2(233.34, 851.73));
	p += dot(p, p + 23.45);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - vec2(0.5);
	float d = length(dir);

	vec3 col;
	float blur = speed * speed * 0.045;
	if (blur > 0.0015) {
		col = texture(screen_tex, uv).rgb * 0.4;
		for (int i = 1; i < 6; i++) {
			float t = float(i) / 5.0;
			col += texture(screen_tex, uv - dir * blur * t).rgb * (0.6 / 5.0);
		}
	} else {
		col = texture(screen_tex, uv).rgb;
	}

	float ca = 0.0022 * speed * d;
	if (ca > 0.0001) {
		col.r = mix(col.r, texture(screen_tex, uv - dir * ca).r, 0.65);
		col.b = mix(col.b, texture(screen_tex, uv + dir * ca).b, 0.65);
	}

	col *= 1.0 - vignette * smoothstep(0.28, 0.92, d);
	col += (hash21(uv * vec2(1920.0, 1080.0) + vec2(TIME * 60.0)) - 0.5) * grain_amount;
	COLOR = vec4(col, 1.0);
}
