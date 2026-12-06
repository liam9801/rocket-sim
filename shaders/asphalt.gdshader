shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;
// Road surface: asphalt / concrete / gravel with lane markings, tyre wear,
// wet patches and puddles. UV.x runs across the road (0..1), UV.y is metres
// along it; vertex colour carries class, surface type and width.

uniform vec3 asphalt_color : source_color = vec3(0.075, 0.078, 0.084);
uniform vec3 concrete_color : source_color = vec3(0.44, 0.44, 0.42);
uniform vec3 gravel_color : source_color = vec3(0.32, 0.28, 0.22);
uniform vec3 line_color : source_color = vec3(0.88, 0.88, 0.83);
uniform float wetness : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_pos;
varying vec2 road_uv;
varying float v_class;
varying float v_surface;
varying float v_width;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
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
	for (int i = 0; i < 4; i++) {
		sum += amp * vnoise(p);
		p *= 2.05;
		amp *= 0.5;
	}
	return sum;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	v_class = COLOR.r;
	v_surface = COLOR.g;
	v_width = COLOR.b;
}

void fragment() {
	float u = road_uv.x;
	float along = road_uv.y;
	float width = v_width;
	vec2 wp = world_pos.xz;

	float grain = fbm(wp * 1.6);
	float macro = fbm(wp * 0.075 + 11.0);

	vec3 base = asphalt_color * (0.78 + 0.42 * grain);
	base = mix(base, base * 1.3, smoothstep(0.55, 0.9, macro) * 0.55);

	// darker tyre tracks
	float track = smoothstep(0.09, 0.0, abs(u - 0.27)) + smoothstep(0.09, 0.0, abs(u - 0.73));
	base *= 1.0 - 0.18 * clamp(track, 0.0, 1.0);

	// surface variety
	if (v_surface > 0.25 && v_surface < 0.75) {
		base = mix(base, gravel_color * (0.72 + 0.55 * grain), 0.9);
	} else if (v_surface >= 0.75) {
		base = mix(base, concrete_color * (0.82 + 0.3 * grain), 0.6);
	}

	// ---- markings -------------------------------------------------------
	float dash = step(0.52, fract(along / 9.0));
	float line = 0.0;
	if (width > 5.5) {
		float edge = 0.055;
		float d_edge = min(abs(u - edge), abs(u - (1.0 - edge)));
		line = 1.0 - smoothstep(0.010, 0.019, d_edge);
		float lanes = clamp(floor(width / 3.4), 1.0, 6.0);
		for (int i = 1; i < 6; i++) {
			float frac = float(i) / lanes;
			if (frac < 0.98) {
				float d_lane = abs(u - frac);
				float lane_line = (1.0 - smoothstep(0.006, 0.014, d_lane)) * dash;
				line = max(line, lane_line);
			}
		}
		if (width < 9.5) {
			float d_mid = abs(u - 0.5);
			line = max(line, (1.0 - smoothstep(0.010, 0.019, d_mid)) * dash);
		}
	}
	line *= 0.72 + 0.28 * grain;

	// ---- wetness --------------------------------------------------------
	float puddle = smoothstep(0.60, 0.80, fbm(wp * 0.085 + 3.0)) * wetness;
	float damp = smoothstep(0.35, 0.7, macro) * wetness * 0.5;
	float wet = clamp(puddle + damp, 0.0, 1.0);

	ALBEDO = mix(base, line_color * (0.9 + 0.12 * grain), line);
	ALBEDO = mix(ALBEDO, ALBEDO * 0.55, wet);
	ROUGHNESS = mix(0.84 - 0.2 * grain, 0.09, wet);
	SPECULAR = mix(0.42, 0.75, wet);
	METALLIC = 0.0;
}
