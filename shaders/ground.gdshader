shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Flat city ground plane: dry grass, dirt patches and gravel hardstanding,
// blended with a large-scale noise field so the surface never looks tiled.

uniform vec3 grass_color : source_color = vec3(0.24, 0.27, 0.16);
uniform vec3 dry_color : source_color = vec3(0.36, 0.32, 0.21);
uniform vec3 dirt_color : source_color = vec3(0.28, 0.24, 0.19);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D shoreline_sdf : filter_linear, repeat_disable;
uniform vec2 sdf_origin = vec2(-5544.7, -4641.0);
uniform vec2 sdf_size = vec2(9264.0, 8144.0);
uniform float sdf_range = 200.0;
uniform vec3 sand_color : source_color = vec3(0.72, 0.65, 0.49);
uniform vec3 wet_sand_color : source_color = vec3(0.38, 0.33, 0.25);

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = world_pos.xz;
	float large = fbm(wp * 0.012);
	float mid = fbm(wp * 0.16);
	float fine = fbm(wp * 1.9);

	vec3 col = mix(grass_color, dry_color, smoothstep(0.35, 0.75, large));
	col = mix(col, dirt_color, smoothstep(0.55, 0.95, fbm(wp * 0.045 + 17.0)) * 0.7);
	col *= 0.82 + 0.36 * mid;
	col *= 0.9 + 0.2 * fine;

	// scattered tarmac hardstanding patches (car parks, yards)
	float hard = smoothstep(0.68, 0.78, fbm(wp * 0.03 + 41.0));
	col = mix(col, vec3(0.10, 0.10, 0.105) * (0.9 + 0.2 * fine), hard);

	// Beach: a soft sand band follows the baked shoreline (0 = waterline,
	// negative = inland). Wet sand sits right at the water, dry sand behind it.
	vec2 sdf_uv = (wp - sdf_origin) / sdf_size;
	if (sdf_uv.x > 0.0 && sdf_uv.y > 0.0 && sdf_uv.x < 1.0 && sdf_uv.y < 1.0) {
		float sd = (texture(shoreline_sdf, sdf_uv).r - 0.5) * 2.0 * sdf_range;
		float wobble = (mid - 0.5) * 5.0;
		float sand = smoothstep(-17.0, -3.0, sd + wobble);
		float wet = smoothstep(-4.5, 0.8, sd + wobble * 0.4);
		vec3 sand_tone = sand_color * (0.86 + 0.22 * mid) * (0.94 + 0.12 * fine);
		col = mix(col, sand_tone, sand);
		col = mix(col, wet_sand_color * (0.88 + 0.2 * mid), wet);
		hard *= 1.0 - sand;
	}

	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.7, hard);
	SPECULAR = 0.25;
	METALLIC = 0.0;
}
