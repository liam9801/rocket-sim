shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hobsons Bay / Port Phillip water. The shoreline comes from a baked signed
// distance texture: > 0 is water. Foam collects along the zero isoline.
// The plane covers the whole screen, so land pixels early-out after one cheap
// texture tap. On Low the shoreline blur, ripple normals, fresnel and foam
// breakup are skipped; on High the water gets analytic wave normals, a fresnel
// sky-reflection tint, sandy shallows and rolling foam lines.

uniform sampler2D shoreline_sdf : filter_linear, repeat_disable;
uniform vec2 sdf_origin = vec2(-5544.7, -4641.0);
uniform vec2 sdf_size = vec2(9264.0, 8144.0);
uniform float sdf_range = 200.0;
uniform vec3 shallow_color : source_color = vec3(0.11, 0.35, 0.38);
uniform vec3 deep_color : source_color = vec3(0.025, 0.10, 0.17);
uniform vec3 sand_floor_color : source_color = vec3(0.56, 0.50, 0.37);
uniform vec3 reflection_tint : source_color = vec3(0.55, 0.68, 0.82);
uniform float wave_strength = 0.45;
uniform float foam_amount = 0.55;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float low_detail : hint_range(0.0, 1.0) = 0.0;
uniform float rain_rings : hint_range(0.0, 1.0) = 0.0;
uniform float sun_glitter : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

// Small analytic wave gradient: returns (dh/dx, dh/dz) for a few swells.
vec2 wave_grad(vec2 p, float t) {
	vec2 g = vec2(0.0);
	g += vec2(cos(p.x * 0.16 + t * 1.25), 0.0) * 0.45;
	g += vec2(0.0, cos(p.y * 0.21 - t * 1.05)) * 0.50;
	g += vec2(cos((p.x + p.y * 0.7) * 0.34 + t * 1.9)) * vec2(1.0, 0.7) * 0.28;
	g += vec2(cos((p.x * 0.8 - p.y) * 0.57 - t * 2.4)) * vec2(0.8, -1.0) * 0.16;
	return g;
}

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// One expanding raindrop ring in a hashed cell (~0.7 m at the call site):
// a raised rim that grows and fades over its life. Sampled three times for
// a cheap gradient that dents the wave normal, so rings catch the sun and
// the fresnel like real ripples.
float ring_height(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float h = hash21(cell);
	if (h < 0.45) {
		return 0.0;
	}
	float life = fract(t * (0.55 + h * 0.5) + h * 17.0);
	vec2 c = vec2(hash21(cell + 19.19), hash21(cell + 7.31)) * 0.6 + 0.2;
	float d = length(f - c);
	float ring = 1.0 - smoothstep(0.0, 0.10 + life * 0.12, abs(d - life * 0.48));
	return ring * (1.0 - life) * smoothstep(0.45, 0.8, h);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 raw_uv = (world_pos.xz - sdf_origin) / sdf_size;
	vec2 uv = clamp(raw_uv, vec2(0.0005), vec2(0.9995));
	bool outside = raw_uv.x < 0.0 || raw_uv.y < 0.0 || raw_uv.x > 1.0 || raw_uv.y > 1.0;

	// One tap first: deep inland pixels are discarded straight away.
	float s0 = texture(shoreline_sdf, uv).r;
	if (s0 < 0.46) {
		discard;
	}
	float blur = s0;
	if (!outside) {
		// 5-tap blur hides the 8 m grid of the baked distance texture so the
		// shoreline reads as a smooth, natural waterline instead of a hard line.
		vec2 texel = 1.0 / vec2(textureSize(shoreline_sdf, 0));
		float s1 = texture(shoreline_sdf, clamp(uv + vec2(texel.x, 0.0), vec2(0.0), vec2(1.0))).r;
		float s2 = texture(shoreline_sdf, clamp(uv - vec2(texel.x, 0.0), vec2(0.0), vec2(1.0))).r;
		float s3 = texture(shoreline_sdf, clamp(uv + vec2(0.0, texel.y), vec2(0.0), vec2(1.0))).r;
		float s4 = texture(shoreline_sdf, clamp(uv - vec2(0.0, texel.y), vec2(0.0), vec2(1.0))).r;
		blur = (s0 * 2.0 + s1 + s2 + s3 + s4) / 6.0;
	}
	float signed_distance = (blur - 0.5) * 2.0 * sdf_range;
	float alpha = 1.0;
	if (outside) {
		// Past the baked area: open sea continues to the horizon, land does not.
		if (signed_distance < 8.0) {
			discard;
		}
	} else {
		float alpha_edge = smoothstep(-2.6, 4.8, signed_distance);
		if (alpha_edge < 0.01) {
			discard;
		}
		alpha = alpha_edge;
	}

	float depth = clamp(signed_distance, 0.0, 60.0);
	float t = TIME;

	// ---- waves, fresnel ------------------------------------------------
	vec3 n = vec3(0.0, 1.0, 0.0);
	if (low_detail < 0.5) {
		vec2 wg = wave_grad(world_pos.xz, t) + wave_grad(world_pos.xz * 2.7 + vec2(17.0, 5.0), t * 1.6) * 0.35;
		float amp = 0.065 * wave_strength;
		n = normalize(vec3(-wg.x * amp, 1.0, -wg.y * amp));
	}
	// Raindrop rings dent the normal and glint where the rim catches light.
	// Only while it actually rains (rain_rings driven by SkyController).
	float ring_glint = 0.0;
	if (rain_rings > 0.01 && low_detail < 0.5) {
		vec2 rp = world_pos.xz * 1.35;
		float e = 0.12;
		float h0 = ring_height(rp, t);
		float hx = ring_height(rp + vec2(e, 0.0), t);
		float hz = ring_height(rp + vec2(0.0, e), t);
		vec2 rg = vec2(hx - h0, hz - h0) / e;
		n = normalize(n + vec3(-rg.x, 0.0, -rg.y) * 0.55 * rain_rings);
		ring_glint = clamp(h0, 0.0, 1.0) * rain_rings;
	}
	// Sun glitter: micro-wave sparkle scatters the sun's specular into
	// a dancing path when the sun is up and the sky is clear.
	if (sun_glitter > 0.01 && low_detail < 0.5) {
		vec2 sp: vec2 = world_pos.xz * 2.3 + vec2(t * 1.9, -t * 1.4);
		vec3 spark: vec3 = vec3(cos(sp.x) * sin(sp.y), 0.0, sin(sp.x) * cos(sp.y));
		n = normalize(n + spark * 0.42 * sun_glitter);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float ndv = clamp(dot(NORMAL, normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);

	// ---- foam ----------------------------------------------------------
	float lap = sin(signed_distance * 0.9 - t * 1.8);
	float foam_band = smoothstep(9.5, 0.0, signed_distance);
	float foam = foam_band * (0.60 + 0.25 * lap);
	if (low_detail < 0.5) {
		float fine = sin(world_pos.x * 0.9 + world_pos.z * 0.7 + t * 2.3) * sin(world_pos.x * 0.37 - world_pos.z * 0.51 - t * 1.3);
		foam = foam_band * (0.55 + 0.28 * lap + 0.30 * fine);
		// A thin second breaker line rolls in further out.
		float outer = smoothstep(1.8, 0.0, abs(signed_distance - 13.0 - 2.2 * sin(t * 0.4 + world_pos.x * 0.05)));
		foam = max(foam, outer * 0.30 * smoothstep(30.0, 8.0, signed_distance));
	}
	foam = clamp(foam, 0.0, 1.0) * foam_amount;

	// ---- colour --------------------------------------------------------
	vec3 refl = mix(reflection_tint, reflection_tint * 0.22, night);
	vec3 body = mix(shallow_color, deep_color, clamp(depth / 36.0, 0.0, 1.0));
	// Shallow water over sand: the bottom shows through near the beach.
	float see_through = smoothstep(5.5, 0.2, signed_distance);
	vec3 sand_bottom = mix(sand_floor_color * 0.72, sand_floor_color, clamp(n.x * 2.0 + 0.5, 0.0, 1.0));
	body = mix(body, sand_bottom, see_through * 0.42);
	body = mix(body, refl, fresnel * mix(0.35, 0.62, 1.0 - low_detail));

	ALBEDO = mix(body, vec3(0.88, 0.93, 0.95) * mix(1.0, 0.55, night), foam);
	ALBEDO += vec3(0.06, 0.07, 0.08) * ring_glint * (1.0 - foam);
	float rough = mix(0.20, 0.045, clamp(depth / 24.0, 0.0, 1.0));
	if (low_detail < 0.5) {
		rough = mix(rough, rough * 0.55, fresnel);
		rough = mix(rough, 0.58, foam * 0.7);
	}
	ROUGHNESS = rough;
	SPECULAR = 0.80;
	METALLIC = 0.0;
	ALPHA = mix(alpha, 1.0, clamp(depth / 6.0, 0.0, 1.0));
	EMISSION = vec3(0.75, 0.85, 0.9) * foam * mix(0.30, 0.12, night) + vec3(0.45, 0.55, 0.60) * ring_glint * 0.10 * (1.0 - night * 0.4);
}
