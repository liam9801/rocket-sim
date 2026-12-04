shader_type spatial;
// Blue atmospheric limb seen from altitude and from orbit.
render_mode blend_add, unshaded, cull_front, depth_draw_never;

uniform vec3 atmosphere_color : source_color = vec3(0.32, 0.56, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 1.1;

void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	rim = pow(clamp(rim, 0.0, 1.0), 4.0);
	ALBEDO = atmosphere_color;
	ALPHA = rim * intensity;
}
