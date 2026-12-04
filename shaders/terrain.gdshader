shader_type spatial;
// Curved local ground patch around the launch site. Uses local mesh coordinates
// so grid lines stay crisp regardless of the planet-scale world transform.
render_mode blend_mix, depth_prepass_alpha, cull_disabled;

uniform vec3 ground_color : source_color = vec3(0.13, 0.16, 0.13);
uniform vec3 grid_color : source_color = vec3(0.26, 0.34, 0.36);
uniform float fade_start_m = 150000.0;
uniform float fade_end_m = 330000.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 coord = local_position.xz * 0.002;
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / fwidth(coord);
	float line = 1.0 - min(min(grid.x, grid.y), 1.0);

	vec2 major_coord = local_position.xz * 0.0002;
	vec2 major_grid = abs(fract(major_coord - 0.5) - 0.5) / fwidth(major_coord);
	float major_line = 1.0 - min(min(major_grid.x, major_grid.y), 1.0);

	float distance_to_camera = length(VERTEX);
	float fade = 1.0 - smoothstep(fade_start_m, fade_end_m, distance_to_camera);

	vec3 color = mix(ground_color, grid_color, line * 0.22);
	color = mix(color, grid_color * 1.4, major_line * 0.35);
	ALBEDO = color;
	ROUGHNESS = 0.96;
	SPECULAR = 0.05;
	ALPHA = fade;
}
