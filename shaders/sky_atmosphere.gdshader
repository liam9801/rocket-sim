shader_type sky;
// Day-to-space atmospheric gradient with a procedural starfield and sun disc.
// The starfield lives in the sky, which is inherently camera-anchored, so it can
// never jitter however far the vessel flies.

uniform vec3 zenith_color : source_color = vec3(0.10, 0.30, 0.66);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.78, 0.95);
uniform vec3 ground_color : source_color = vec3(0.24, 0.27, 0.30);
uniform vec3 space_color : source_color = vec3(0.008, 0.010, 0.020);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.86);
uniform vec3 sun_direction = vec3(0.35, 0.55, 0.75);
// 1.0 at sea level, 0.0 in space.
uniform float atmosphere_amount : hint_range(0.0, 1.0) = 1.0;
uniform float star_brightness : hint_range(0.0, 2.0) = 0.0;
uniform float sun_disc_size : hint_range(0.9, 1.0) = 0.9992;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);

	vec3 local_sky = mix(horizon_color, zenith_color, pow(up, 0.42));
	if (dir.y < 0.0) {
		local_sky = mix(horizon_color, ground_color, clamp(-dir.y * 4.0, 0.0, 1.0));
	}

	// The horizon keeps its haze longer than the zenith as the sky thins out.
	float thin = pow(clamp(atmosphere_amount, 0.0, 1.0), mix(1.0, 0.3, up));
	vec3 color = mix(space_color, local_sky, clamp(thin, 0.0, 1.0));

	// Sun disc and inner glow.
	vec3 sun_dir = normalize(sun_direction);
	float alignment = dot(dir, sun_dir);
	float disc = smoothstep(sun_disc_size, sun_disc_size + 0.0004, alignment);
	color += sun_color * disc * 7.0;
	color += sun_color * pow(max(alignment, 0.0), 240.0) * (0.25 + thin * 0.5);

	// Procedural stars, fading in as the atmosphere disappears.
	if (star_brightness > 0.001) {
		vec3 cell = floor(dir * 280.0);
		float rnd = hash13(cell);
		float sparkle = step(0.9980, rnd);
		float twinkle = 0.7 + 0.3 * sin(TIME * 2.0 + rnd * 140.0);
		float magnitude = 0.55 + 0.45 * hash13(cell + 7.3);
		color += vec3(0.82, 0.90, 1.0) * sparkle * twinkle * magnitude * star_brightness;
	}

	COLOR = color;
}
