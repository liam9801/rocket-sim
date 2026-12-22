shader_type sky;
// Procedural Melbourne sky: layered dome gradient with horizon haze, sun disc
// and warm halo, softly shaded cumulus clouds, thin high cirrus, a moon, stars
// and a faint city glow on the night horizon. Driven from SkyController
// (zenith/horizon colours, night, cloud cover, moon).
// low_detail = 1 keeps one 3-octave cloud layer and skips the moon, cirrus,
// cloud shading and star-band noise for slow mobile GPUs.

uniform vec3 zenith_color : source_color = vec3(0.07, 0.25, 0.60);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.78, 0.94);
uniform vec3 ground_color : source_color = vec3(0.13, 0.14, 0.15);
uniform vec3 city_glow_color : source_color = vec3(0.22, 0.13, 0.07);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float moon_amount : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.42;
uniform float cloud_sharpness : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_speed = 0.0035;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
uniform float rainbow : hint_range(0.0, 1.0) = 0.0;
uniform float shooting : hint_range(0.0, 1.0) = 0.0;
uniform float aurora : hint_range(0.0, 1.0) = 0.0;
uniform float low_detail : hint_range(0.0, 1.0) = 0.0;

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
	float sum = 0.5 * vnoise(p);
	p *= 2.03;
	sum += 0.25 * vnoise(p);
	p *= 2.03;
	sum += 0.125 * vnoise(p);
	if (low_detail < 0.5) {
		p *= 2.03;
		sum += 0.0625 * vnoise(p);
		p *= 2.03;
		sum += 0.03125 * vnoise(p);
	}
	return sum / 0.875;
}

float fbm_lite(vec2 p) {
	float sum = 0.5 * vnoise(p);
	p *= 2.03;
	sum += 0.25 * vnoise(p);
	p *= 2.03;
	sum += 0.125 * vnoise(p);
	return sum / 0.875;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, -1.0, 1.0);
	float up01 = clamp(up, 0.0, 1.0);
	float h = pow(up01, 0.42);

	// Three-stop dome: bright hazy horizon, rich mid sky, deep zenith.
	vec3 mid_sky = mix(horizon_color, zenith_color, 0.52);
	vec3 col = mix(horizon_color, mid_sky, smoothstep(0.0, 0.42, h));
	col = mix(col, zenith_color, smoothstep(0.34, 1.0, h));

	// Soft horizon haze band, thicker right at the horizon line.
	float haze = exp(-up01 * 7.5);
	col = mix(col, horizon_color * 1.10 + vec3(0.035, 0.03, 0.02) * (1.0 - night), haze * 0.40);

	// Warm city glow hugging the horizon after dark.
	float glow = night * exp(-up01 * 4.2) * (1.0 - cloud_amount * 0.5);
	col += city_glow_color * glow * 0.55;

	vec3 sun_dir = vec3(0.0, 1.0, 0.0);
	vec3 sun_col = vec3(1.0, 0.95, 0.86);
	if (LIGHT0_ENABLED) {
		sun_dir = normalize(LIGHT0_DIRECTION);
		float low = clamp(1.0 - sun_dir.y * 2.6, 0.0, 1.0);
		sun_col = mix(LIGHT0_COLOR, vec3(1.0, 0.55, 0.28), low * 0.55);
		float sd = dot(dir, sun_dir);
		float mu = clamp(sd, 0.0, 1.0);
		// Wide warm halo, tighter bloom and a bright core around the sun.
		col += sun_col * pow(mu, 6.0) * 0.15;
		col += sun_col * pow(mu, 48.0) * 0.32;
		col += sun_col * pow(mu, 420.0) * 0.85;
		// Sun disc: a little larger and softer on the horizon, hidden below it.
		float disc_r = mix(0.99930, 0.99962, smoothstep(0.0, 0.32, sun_dir.y));
		float disc = smoothstep(disc_r, disc_r + 0.00012, sd);
		float sun_up = smoothstep(-0.07, 0.02, sun_dir.y);
		col += mix(sun_col, vec3(1.0, 0.96, 0.90), 0.55) * disc * sun_up * 5.0;
	}

	// Moon opposite the sun (High only): soft disc with maria and a cool halo.
	if (low_detail < 0.5 && moon_amount > 0.01) {
		vec3 moon_dir = normalize(vec3(-sun_dir.x, 0.36, -sun_dir.z));
		float md = dot(dir, moon_dir);
		float disc = smoothstep(0.99925, 0.99955, md);
		vec2 muv = (dir.xz - moon_dir.xz) * 26.0;
		float maria = 0.80 + 0.20 * vnoise(muv + 3.0);
		float limb = clamp((md - 0.99920) / 0.00070, 0.0, 1.0);
		col += vec3(0.80, 0.86, 1.0) * disc * maria * (0.55 + 0.55 * limb) * moon_amount * 2.0;
		col += vec3(0.30, 0.40, 0.62) * pow(clamp(md, 0.0, 1.0), 220.0) * 0.42 * moon_amount;
	}

	// Rainbow opposite the sun once the rain clears: primary bow at
	// 42 degrees with the spectrum across it, faint secondary at 51
	// degrees with the colours reversed.
	if (rainbow > 0.01 && LIGHT0_ENABLED) {
		float ang = acos(clamp(dot(dir, -sun_dir), -1.0, 1.0));
		float horizon_fade = smoothstep(-0.02, 0.12, dir.y);
		vec3 spec = vec3(
			smoothstep(0.05, 0.0, abs(ang - 0.754)),
			smoothstep(0.05, 0.0, abs(ang - 0.733)),
			smoothstep(0.05, 0.0, abs(ang - 0.712)));
		float band_p = smoothstep(0.045, 0.0, abs(ang - 0.733));
		col += spec * band_p * rainbow * 0.20 * horizon_fade;
		vec3 spec_s = vec3(
			smoothstep(0.055, 0.0, abs(ang - 0.869)),
			smoothstep(0.055, 0.0, abs(ang - 0.890)),
			smoothstep(0.055, 0.0, abs(ang - 0.911)));
		float band_s = smoothstep(0.05, 0.0, abs(ang - 0.890));
		col += spec_s * band_s * rainbow * 0.06 * horizon_fade;
	}

	if (up > 0.003 && cloud_amount > 0.01) {
		vec2 base = dir.xz / (up + 0.10);
		vec2 uv = base * 0.22 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.35);
		float n = fbm(uv * 1.9);
		float lo = 0.52;
		float hi = 0.52 + 0.34 * cloud_sharpness + 0.08;
		float cov = smoothstep(lo, hi, n) * cloud_amount;
		cov *= smoothstep(0.004, 0.16, up);

		// Sunlit cloud tops: compare density with one sample toward the sun.
		float shade = 0.5 + (n - 0.5) * 1.5;
		if (low_detail < 0.5) {
			vec2 to_sun = normalize(sun_dir.xz + vec2(0.001, 0.001));
			float n2 = fbm_lite((uv + to_sun * 0.075) * 1.9);
			shade = clamp(0.5 + (n - n2) * 5.5, 0.0, 1.0);
			shade = clamp(shade * 0.72 + (n - 0.5) * 0.9 + 0.14, 0.0, 1.0);
		}
		vec3 cloud_shadow = mix(horizon_color * 0.72, zenith_color * 0.9, 0.35);
		vec3 cloud_lit = mix(vec3(0.97, 0.97, 0.98), sun_col, 0.30);
		vec3 cloud_col = mix(cloud_shadow, cloud_lit, clamp(shade, 0.0, 1.0));
		// At night clouds turn dark blue-grey with warm bellies near the city.
		vec3 night_cloud = mix(vec3(0.030, 0.040, 0.065), horizon_color * 1.25 + city_glow_color * 0.40, clamp(1.0 - up * 3.0, 0.0, 1.0) * 0.6);
		cloud_col = mix(cloud_col, night_cloud, night);
		// Thick cloud bases are darker (High only).
		if (low_detail < 0.5) {
			float thick = smoothstep(hi, hi + 0.24, n);
			cloud_col *= 1.0 - 0.24 * thick;
		}
		// Silver lining: cloud edges facing the sun catch fire at low sun.
		if (low_detail < 0.5 && LIGHT0_ENABLED) {
			float edge: float = smoothstep(0.40, 0.60, n) * (1.0 - smoothstep(0.60, 0.84, n));
			float sunface: float = pow(clamp(dot(dir, sun_dir), 0.0, 1.0), 3.0);
			float low_sun: float = clamp(1.0 - sun_dir.y * 2.2, 0.0, 1.0);
			cloud_col += sun_col * edge * sunface * low_sun * (1.0 - night) * 0.85;
		}

		// Thin, stretched high cirrus streaks (High only).
		if (low_detail < 0.5) {
			vec2 uv2 = base * 0.46 + vec2(-TIME * cloud_speed * 0.7, TIME * cloud_speed * 0.18);
			float wisp = vnoise(vec2(uv2.x * 1.4, uv2.y * 6.5));
			float wisp2 = vnoise(vec2(uv2.x * 3.1 + 4.0, uv2.y * 12.0));
			float cirrus = smoothstep(0.52, 0.86, wisp * 0.65 + wisp2 * 0.35);
			cirrus *= cloud_amount * smoothstep(0.05, 0.35, up) * (1.0 - cov) * 0.40;
			col = mix(col, mix(cloud_lit, night_cloud * 1.4, night), cirrus);
		}

		col = mix(col, cloud_col, clamp(cov, 0.0, 1.0));
	}

	if (up > 0.015 && star_amount > 0.01) {
		vec2 sp = dir.xz / (up + 0.24);
		vec2 g1 = floor(sp * 190.0);
		float h1 = hash21(g1);
		float s1 = step(0.9968, h1);
		vec2 g2 = floor(sp * 91.0 + vec2(7.3, 2.1));
		float h2 = hash21(g2 + vec2(1.7, 4.3));
		float s2 = step(0.9985, h2) * 1.7;
		float tw = 0.62 + 0.38 * sin(TIME * (1.2 + h1 * 2.2) + h1 * 41.0);
		vec3 star_col = mix(vec3(0.78, 0.86, 1.0), vec3(1.0, 0.90, 0.76), step(0.7, h2));
		col += star_col * (s1 * 0.85 + s2) * tw * star_amount * smoothstep(0.015, 0.22, up);
		// Faint dusty star band (High only).
		if (low_detail < 0.5) {
			float band = vnoise(vec2(dir.x * 1.9 + dir.y * 1.1, dir.z * 1.9 - dir.y * 0.7) * 2.3);
			col += vec3(0.20, 0.26, 0.42) * smoothstep(0.50, 0.88, band) * star_amount * 0.20 * smoothstep(0.05, 0.40, up);
		}
	}

	// Aurora curtains on clear dark nights: rippling rays along a band.
	if (aurora > 0.01 && low_detail < 0.5 && up > 0.02) {
		float az: float = atan(dir.x, dir.z);
		float band_c: float = 0.30 + 0.10 * sin(az * 3.0 + TIME * 0.05);
		float band: float = smoothstep(0.34, 0.05, abs(up - band_c));
		float rays: float = 0.55 + 0.45 * sin(az * 46.0 + TIME * 0.7 + sin(az * 7.0 - TIME * 0.23) * 2.2);
		float curtain: float = band * rays * aurora * smoothstep(0.02, 0.10, up) * (1.0 - smoothstep(0.42, 0.72, up));
		vec3 acol: vec3 = mix(vec3(0.16, 1.0, 0.55), vec3(0.55, 0.30, 1.0), smoothstep(0.16, 0.48, up));
		col += acol * curtain * 0.50;
	}

	// Occasional shooting star on clear nights: a bright head sweeps a
	// short streak across a hashed patch of sky every ~9 seconds.
	if (shooting > 0.01 && low_detail < 0.5 && up > 0.05) {
		float cycle = TIME / 9.0;
		float seg = floor(cycle);
		float frac = fract(cycle);
		float hseg = hash21(vec2(seg, 7.7));
		if (hseg > 0.45) {
			vec2 mdir = normalize(vec2(0.85, 0.4));
			vec2 sorigin = vec2(hseg * 9.0 - 4.5, fract(hseg * 7.31) * 5.0 - 2.5);
			vec2 sp = dir.xz / (up + 0.24);
			vec2 rel = sp - sorigin;
			float u: float = dot(rel, mdir);
			float lat: float = abs(dot(rel, vec2(-mdir.y, mdir.x)));
			float head: float = frac * 6.0;
			float streak: float = smoothstep(0.055, 0.0, lat) * smoothstep(0.5, 0.0, head - u) * step(0.0, u) * step(u, head);
			float fade: float = (1.0 - frac) * smoothstep(0.0, 0.06, frac);
			col += vec3(0.90, 0.95, 1.0) * streak * fade * shooting * 2.4;
		}
	}

	if (up < 0.0) {
		col = mix(horizon_color, ground_color, clamp(-up * 2.5, 0.0, 1.0));
	}
	COLOR = col;
}
