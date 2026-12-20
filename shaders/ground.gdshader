shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Flat city ground plane: rich mixed grass, lush clover patches, sun-dried
// straw, worn dirt and gravel hardstanding, blended from several world-space
// noise fields so the surface never looks tiled. The sand beach band follows
// the baked shoreline distance texture.
// Kept cheap on purpose (no fbm stacks): this plane is shaded across most of
// the screen on mobile GPUs. Low uses exactly two noise lookups (large, mid)
// and skips fine grain, dirt, hardstanding, clover, flowers and sand ripples.

uniform vec3 grass_color : source_color = vec3(0.20, 0.29, 0.13);
uniform vec3 grass_dark : source_color = vec3(0.09, 0.17, 0.075);
uniform vec3 dry_color : source_color = vec3(0.40, 0.35, 0.21);
uniform vec3 dirt_color : source_color = vec3(0.27, 0.23, 0.18);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D shoreline_sdf : filter_linear, repeat_disable;
uniform vec2 sdf_origin = vec2(-5544.7, -4641.0);
uniform vec2 sdf_size = vec2(9264.0, 8144.0);
uniform float sdf_range = 200.0;
uniform vec3 sand_color : source_color = vec3(0.73, 0.66, 0.50);
uniform vec3 wet_sand_color : source_color = vec3(0.38, 0.33, 0.25);
uniform float low_detail : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float fine = 0.5;
	float large = 0.5;
	float mid = 0.5;
	float dirt = 0.5;
	float hard_n = 0.5;
	float clump = 0.5;
	float leaf = 0.5;
	if (low_detail > 0.5) {
		// Cheap Low path: this plane covers most of the screen on iPad, so it
		// uses just two low-frequency noise lookups and drops dirt, fine grain
		// and wear patches completely.
		large = vnoise(wp * 0.02 + 3.0);
		mid = vnoise(wp * 0.09 + 7.0);
	} else {
		// Two octaves per field with unrelated offsets, so no tile repeats.
		large = vnoise(wp * 0.013 + vec2(1.7, 4.1)) * 0.65 + vnoise(wp * 0.036 + 5.0) * 0.35;
		mid = vnoise(wp * 0.075 + 7.0) * 0.60 + vnoise(wp * 0.165 + 1.0) * 0.40;
		fine = vnoise(wp * 1.9);
		leaf = vnoise(wp * 4.3 + 11.0);
		dirt = vnoise(wp * 0.045 + 17.0);
		hard_n = vnoise(wp * 0.03 + 41.0);
		clump = vnoise(wp * 0.42 + 19.0);
	}

	// Base pasture: green to straw by the large-scale field.
	vec3 col = mix(grass_color, dry_color, smoothstep(0.34, 0.76, large));
	if (low_detail < 0.5) {
		// Rich grass: dark lush clumps, fresh yellow-green sweeps, sun-dried
		// straw and bare worn dirt.
		float lush = smoothstep(0.40, 0.74, mid * 0.55 + clump * 0.45);
		col = mix(col, grass_dark, lush * 0.58);
		float fresh = smoothstep(0.62, 0.90, large * 0.6 + mid * 0.4);
		col = mix(col, grass_color * 1.30 + vec3(0.02, 0.03, 0.0), fresh * 0.32);
		col = mix(col, dry_color * 1.06, smoothstep(0.60, 0.86, clump) * (0.30 + 0.40 * dirt));
		col = mix(col, dirt_color * (0.85 + 0.30 * fine), smoothstep(0.62, 0.92, dirt) * 0.50);
		// Low creeping clover: darker, slightly blue-green patches.
		float clover = smoothstep(0.58, 0.82, clump) * (1.0 - smoothstep(0.55, 0.82, dirt));
		col = mix(col, grass_dark * vec3(0.80, 1.06, 0.86), clover * 0.28);
	}

	col *= 0.80 + 0.40 * mid;
	if (low_detail < 0.5) {
		col *= 0.76 + 0.46 * fine;
		col *= 0.84 + 0.32 * clump;
		col *= 0.92 + 0.16 * leaf;
		// Tiny daisies, buttercups and pink wildflowers as cheap specks.
		vec2 cell = floor(wp * 5.6);
		float speck = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float mask = step(0.5, clump) * step(0.952, speck);
		vec3 flower = mix(vec3(0.92, 0.90, 0.80), vec3(0.90, 0.77, 0.26), step(0.980, speck));
		flower = mix(flower, vec3(0.86, 0.52, 0.52), step(0.994, speck));
		col = mix(col, flower, mask * 0.62);
	}

	// Sparse gravelly worn patches, not black tarmac blobs across parks.
	float hard = 0.0;
	if (low_detail < 0.5) {
		hard = smoothstep(0.78, 0.88, hard_n) * 0.55;
		col = mix(col, vec3(0.26, 0.24, 0.20) * (0.85 + 0.30 * fine), hard);
	}

	// Beach: a soft sand band follows the baked shoreline (0 = waterline,
	// negative = inland). Wet sand sits right at the water, dry sand behind it.
	vec2 sdf_uv = (wp - sdf_origin) / sdf_size;
	if (sdf_uv.x > 0.0 && sdf_uv.y > 0.0 && sdf_uv.x < 1.0 && sdf_uv.y < 1.0) {
		float sd = (texture(shoreline_sdf, sdf_uv).r - 0.5) * 2.0 * sdf_range;
		float wobble = (mid - 0.5) * 5.0;
		float sand = smoothstep(-17.0, -3.0, sd + wobble);
		float wet = smoothstep(-4.5, 0.8, sd + wobble * 0.4);
		vec3 sand_tone = sand_color * (0.86 + 0.22 * mid) * (0.93 + 0.14 * fine);
		if (low_detail < 0.5) {
			// Faint tide ripples and shell grit in the dry sand.
			sand_tone *= 0.94 + 0.10 * sin(sd * 1.5 + mid * 9.0);
			sand_tone += vec3(0.06, 0.055, 0.04) * step(0.93, leaf);
		}
		col = mix(col, sand_tone, sand);
		col = mix(col, wet_sand_color * (0.88 + 0.20 * mid), wet);
		hard *= 1.0 - sand;
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.80, hard);
	SPECULAR = 0.22;
	METALLIC = 0.0;
}
