shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Buildings: walls get a procedurally generated window grid (floor height and
// window pitch in metres), roofs get gravel/corrugated metal, ground floors get
// shopfront glazing. Lit windows glow after dark.

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float floor_height = 3.4;
uniform float window_pitch = 3.6;
uniform vec3 glass_color : source_color = vec3(0.10, 0.14, 0.18);
uniform vec3 roof_color : source_color = vec3(0.26, 0.26, 0.25);

varying vec3 world_pos;
varying vec3 wall_uv;      // x: metres along the facade, y: metres above ground
varying vec3 world_normal;
varying vec3 tint;
varying float kind;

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
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wall_uv = vec3(UV.x, UV.y, 0.0);
	tint = COLOR.rgb;
	kind = COLOR.a * 5.0;
}

void fragment() {
	float grain = vnoise(world_pos.xz * 2.7) * 0.5 + vnoise(world_pos.xz * 9.0) * 0.5;
	float up = abs(world_normal.y);

	// ---- roof -------------------------------------------------------------
	vec3 roof_albedo = roof_color * (0.85 + 0.3 * grain);
	float seams = step(0.5, fract(world_pos.x * 0.45 + world_pos.z * 0.45));
	roof_albedo *= mix(1.0, 0.9, seams * 0.4);

	// ---- facade -----------------------------------------------------------
	float pitch = window_pitch;
	float floor_h = floor_height;
	if (kind > 1.5 && kind < 2.5) {
		pitch = 6.4;
		floor_h = 5.0;
	} else if (kind > 4.5) {
		pitch = 8.0;
		floor_h = 4.0;
	}

	vec2 cell = vec2(wall_uv.x / pitch, wall_uv.y / floor_h);
	vec2 f = fract(cell);
	vec2 cell_id = floor(cell);

	float fade = 1.0 - smoothstep(0.22, 0.6, fwidth(cell.x) + fwidth(cell.y));
	float win = step(0.18, f.x) * step(f.x, 0.82) * step(0.26, f.y) * step(f.y, 0.82);
	win *= fade;

	float ground_floor = 1.0 - step(4.2, wall_uv.y);
	float shop = ground_floor * step(0.06, f.x) * step(f.x, 0.96) * step(0.42, f.y) * fade;
	win = max(win, shop * 0.9);

	vec3 wall = tint * (0.86 + 0.26 * grain);
	wall *= 1.0 - 0.07 * fade * (1.0 - step(0.14, f.y));
	wall = mix(wall, wall * 0.82, (1.0 - step(2.5, wall_uv.y)) * 0.25 * grain);

	float lit = 0.0;
	if (night > 0.01) {
		float r = hash21(cell_id + vec2(wall_uv.x * 0.13, 3.7));
		lit = step(0.62, r) * win * night;
	}

	vec3 glass = glass_color;
	glass += vec3(0.10, 0.13, 0.17) * pow(1.0 - clamp(world_normal.y, 0.0, 1.0), 3.0);
	float sky = clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0);
	glass = mix(glass, vec3(0.44, 0.55, 0.68), sky * 0.45);

	vec3 wall_albedo = mix(wall, glass, win);
	float facade_roughness = mix(0.88, 0.12, win);
	float facade_specular = mix(0.3, 0.7, win);
	float facade_metallic = (kind > 1.5 && kind < 2.5) ? 0.25 : 0.0;
	vec3 facade_emission = vec3(1.0, 0.82, 0.55) * lit * 1.7 + glass * win * 0.02;

	// ---- combine ----------------------------------------------------------
	float roof_mask = smoothstep(0.55, 0.85, up);
	ALBEDO = mix(wall_albedo, roof_albedo, roof_mask);
	ROUGHNESS = mix(facade_roughness, 0.92, roof_mask);
	SPECULAR = mix(facade_specular, 0.25, roof_mask);
	METALLIC = mix(facade_metallic, (kind > 1.5 && kind < 2.5) ? 0.35 : 0.0, roof_mask);
	EMISSION = facade_emission * (1.0 - roof_mask);
}
