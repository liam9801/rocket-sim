shader_type sky;
// Procedural Melbourne sky: gradient, sun disk + halo, drifting fBm clouds,
// stars at night. Driven from SkyController (colors, night, cloud cover).

uniform vec3 zenith_color : source_color = vec3(0.09, 0.24, 0.55);
uniform vec3 horizon_color : source_color = vec3(0.66, 0.78, 0.92);
uniform vec3 ground_color : source_color = vec3(0.15, 0.16, 0.17);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_sharpness : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_speed = 0.0035;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += amp * vnoise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return sum;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, -1.0, 1.0);
	float h = pow(clamp(up, 0.0, 1.0), 0.48);
	vec3 col = mix(horizon_color, zenith_color, h);

	if (LIGHT0_ENABLED) {
		float mu = clamp(dot(dir, LIGHT0_DIRECTION), 0.0, 1.0);
		col += LIGHT0_COLOR * pow(mu, 10.0) * 0.30;
		col += LIGHT0_COLOR * pow(mu, 640.0) * 3.0 * (1.0 - night * 0.85);
	}

	if (up > 0.004) {
		vec2 uv = dir.xz / (up + 0.09) * 0.22 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);
		float n = fbm(uv * 1.9);
		float cov = smoothstep(0.52, 0.52 + 0.42 * cloud_sharpness + 0.08, n) * cloud_amount;
		cov *= smoothstep(0.0, 0.16, up);
		vec3 cloud_col = mix(horizon_color * 1.05, vec3(1.0), 0.55) * (1.0 - night * 0.82);
		col = mix(col, cloud_col, clamp(cov, 0.0, 1.0));
	}

	if (up > 0.02 && star_amount > 0.01) {
		vec2 sp = floor(dir.xz / (up + 0.25) * 260.0);
		float star = step(0.9965, hash21(sp)) * star_amount;
		float twinkle = 0.65 + 0.35 * sin(TIME * 2.0 + hash21(sp) * 30.0);
		col += vec3(star * twinkle) * 1.4;
	}

	if (up < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-up * 2.5, 0.0, 1.0));
	}
	COLOR = col;
}
