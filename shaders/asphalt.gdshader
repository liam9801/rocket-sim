shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;
// Road surface: asphalt / concrete / gravel with crisp lane markings, tyre
// wear, resurfacing patches, hairline cracks, tar seams, aggregate sparkle and
// wet sheen / puddles. UV.x runs across the road (0..1), UV.y is metres along
// it; vertex colour carries class, surface type and width.
// Noise is kept to a handful of single lookups per pixel (it was 16+ fbm
// octaves before), which matters a lot on mobile GPUs; Low skips the extra
// patch/crack/paint-wear lookups.

uniform vec3 asphalt_color : source_color = vec3(0.150, 0.154, 0.165);
uniform vec3 concrete_color : source_color = vec3(0.44, 0.44, 0.42);
uniform vec3 gravel_color : source_color = vec3(0.32, 0.28, 0.22);
uniform vec3 line_color : source_color = vec3(0.96, 0.965, 0.93);
uniform vec3 wet_tint : source_color = vec3(0.42, 0.52, 0.64);
uniform float wetness : hint_range(0.0, 1.0) = 0.35;
uniform float low_detail : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow : hint_range(0.0, 1.0) = 0.0;
uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;
varying vec2 road_uv;
varying float v_class;
varying float v_surface;
varying float v_width;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

// Tileable noise atlas (WorldTextures.noise_atlas). Sampling world metres as
// `p / 32.0` gives one texture tap with four scales at once: R is the finest
// (as fine as the old hash noise at the same input), B is half that scale, G a
// quarter and A about a sixth. Two taps on Low and four on High replace every
// field the old shader computed with up to nine hash-noise calls in the wet
// (eight when dry).
vec4 ntex(vec2 p) {
	return texture(noise_tex, p * (1.0 / 32.0));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	road_uv = UV;
	v_class = COLOR.r;
	v_surface = COLOR.g;
	v_width = COLOR.b;
}

// Expanding raindrop ring in a hashed cell (same field as the water).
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

void fragment() {
	float u = road_uv.x;
	float along = road_uv.y;
	// Vertex colour blue stores road width / 30 (0..1); recover metres.
	float width = v_width * 30.0;
	vec2 wp = world_pos.xz;

	// Fine grain tap and broad macro tap. Each blends two channels so even
	// Low gets two noise scales from the same two texture taps.
	vec4 n_fine = ntex(wp * 1.6);
	vec4 n_macro = ntex(wp * 0.075 + 11.0);
	float grain = n_fine.r * 0.55 + n_fine.b * 0.45;
	float macro = n_macro.r * 0.65 + n_macro.b * 0.35;

	vec3 base = asphalt_color * (0.78 + 0.42 * grain);
	// sun-bleached, lightly worn blotches
	base = mix(base, base * 1.28 + vec3(0.012, 0.012, 0.013), smoothstep(0.55, 0.90, macro) * 0.55);
	if (low_detail < 0.5) {
		// One extra tap: R carries the crack field at 0.46 /m and G its broad
		// mask at 0.115 /m. The patch field comes from the macro tap's A
		// channel (about 0.012 /m), so resurfaced stretches stay large.
		vec4 n_crack = ntex(wp * 0.46 + 7.0);
		float patch = smoothstep(0.70, 0.78, n_macro.a);
		vec3 patch_col = base * 0.80 + vec3(0.010, 0.011, 0.013);
		base = mix(base, patch_col, patch * 0.62);

		// Hairline cracks and dark tar repair seams share the crack field.
		float crack_n = n_crack.r;
		float crack_mask = n_crack.g;
		float crack = (1.0 - smoothstep(0.0, 0.026, abs(crack_n - 0.5))) * smoothstep(0.48, 0.68, crack_mask);
		base *= 1.0 - 0.32 * crack;
		float seam = (1.0 - smoothstep(0.0, 0.014, abs(crack_n - 0.83))) * smoothstep(0.54, 0.70, crack_mask);
		base *= 1.0 - 0.36 * seam;

		// Coarse aggregate sparkle (hash only, no extra noise lookup).
		float speck = hash21(floor(wp * 18.0));
		base += vec3(0.020, 0.021, 0.024) * step(0.86, speck);
		base *= 0.94 + 0.12 * grain;
	}

	// darker tyre tracks and a faint centre oil strip
	float track = smoothstep(0.10, 0.0, abs(u - 0.27)) + smoothstep(0.10, 0.0, abs(u - 0.73));
	base *= 1.0 - 0.18 * clamp(track, 0.0, 1.0);
	base *= 1.0 - 0.07 * smoothstep(0.10, 0.0, abs(u - 0.5)) * smoothstep(0.45, 0.80, macro);
	// Grime and rubber collect at the kerb edge of the carriageway; a cheap
	// dark band there gives the lane more depth (no extra noise lookups).
	float edge_grime = 1.0 - smoothstep(0.008, 0.038, min(u, 1.0 - u));
	base *= 1.0 - 0.16 * edge_grime;

	// surface variety
	if (v_surface > 0.25 && v_surface < 0.75) {
		base = mix(base, gravel_color * (0.72 + 0.55 * grain), 0.9);
	} else if (v_surface >= 0.75) {
		base = mix(base, concrete_color * (0.82 + 0.3 * grain), 0.6);
	}

	// ---- markings -------------------------------------------------------
	// Every real street gets solid white edge lines so the carriageway reads
	// clearly against the pale footpaths and the grass. Wider roads add dashed
	// lane dividers. Main roads (OSM class 1-3) carry a solid double centre
	// line; local streets carry a dashed centre line.
	float main_road = step(0.001, v_class) * step(v_class, 0.40);
	float line = 0.0;
	if (width > 2.5) {
		// Solid white edge lines sit just inside both sides of the carriageway.
		float edge = 0.075;
		float d_edge = min(abs(u - edge), abs(u - (1.0 - edge)));
		line = 1.0 - smoothstep(0.011, 0.023, d_edge);
		if (width > 4.6) {
			float dash = step(0.50, fract(along / 9.0));
			float lanes = clamp(floor(width / 3.4), 1.0, 6.0);
			for (int i = 1; i < 6; i++) {
				float lane_u = float(i) / lanes;
				float off_centre = step(0.02, abs(lane_u - 0.5));
				if (lane_u < 0.97 && (main_road < 0.5 || off_centre > 0.5)) {
					float d_lane = abs(u - lane_u);
					float lane_line = (1.0 - smoothstep(0.007, 0.016, d_lane)) * dash;
					line = max(line, lane_line);
				}
			}
			if (main_road > 0.5) {
				// Solid double centre line: two 11 cm lines with a 10 cm gap,
				// sized in real metres whatever the road width is.
				float u_m = 1.0 / max(width, 1.0);
				float d_mid = min(abs(u - (0.5 - 0.105 * u_m)), abs(u - (0.5 + 0.105 * u_m)));
				line = max(line, 1.0 - smoothstep(0.030 * u_m, 0.055 * u_m, d_mid));
			} else if (width < 9.5) {
				float d_mid = abs(u - 0.5);
				line = max(line, (1.0 - smoothstep(0.011, 0.023, d_mid)) * dash);
			}
		}
	}
	// worn paint: a little grain breaks the line up, but it stays bright
	float line_wear = 0.86 + 0.14 * grain;
	if (low_detail < 0.5) {
		line_wear *= 0.86 + 0.14 * smoothstep(0.24, 0.56, ntex(wp * 2.6 + 13.0).r);
	}
	line *= line_wear;

	// ---- wetness --------------------------------------------------------
	float wet = 0.0;
	float damp = 0.0;
	if (wetness > 0.01) {
		float puddle = 0.0;
		if (low_detail < 0.5) {
			puddle = smoothstep(0.60, 0.78, n_macro.g) * wetness;
		} else {
			// Low reuses the macro field for puddles: one less noise lookup on
			// full-screen road pixels.
			puddle = smoothstep(0.60, 0.78, macro) * wetness;
		}
		damp = smoothstep(0.35, 0.7, macro) * wetness * 0.5 + wetness * 0.20;
		wet = clamp(puddle + damp * 0.55, 0.0, 1.0);
	}

	vec3 col = mix(base, line_color * (0.93 + 0.09 * grain), line);
	// Wet asphalt darkens and picks up a cool sky sheen; puddles are darkest.
	col = mix(col, col * 0.56, clamp(wet + damp * 0.30, 0.0, 1.0));
	col = mix(col, wet_tint * 0.72, wet * 0.20);
	col = mix(col, line_color * 0.88, line * wet * 0.18);

	// Drifting cloud shadows: one slow, large-scale noise tap darkens
	// patches as cloud cover crosses the sun. Skipped on Low.
	if (cloud_shadow > 0.01 && low_detail < 0.5) {
		vec2 cp = wp * 0.016 + vec2(TIME * 0.006, TIME * 0.0025);
		float cshade = smoothstep(0.40, 0.78, ntex(cp).g);
		col *= 1.0 - 0.34 * cshade * cloud_shadow;
	}

	ALBEDO = col;
	float rough = mix(0.86 - 0.20 * grain, 0.075, wet);
	rough = mix(rough, 0.58, line * (1.0 - wet) * 0.55);
	ROUGHNESS = rough;
	// Rain stipples the wet road: ring rims turn locally glossy and
	// glint as they expand, like the harbour rings but on tarmac.
	if (rain_amount > 0.01 && low_detail < 0.5) {
		float rr: float = clamp(ring_height(wp * 1.35, TIME) * rain_amount, 0.0, 1.0);
		ROUGHNESS = mix(ROUGHNESS, 0.05, rr * 0.65);
		ALBEDO *= 1.0 - 0.10 * rr;
	}
	SPECULAR = mix(mix(0.42, 0.80, wet), 0.55, line * (1.0 - wet) * 0.5);
	METALLIC = 0.0;
}
