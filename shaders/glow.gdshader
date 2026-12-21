shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Warm light pools on the road under street lamps, and the small glowing lamp
// heads. Vertex colour carries the tint and the falloff (alpha 1 at the centre,
// 0 at the rim). `night` (0 in daylight, 1 at full night) fades the whole layer
// out by day, so one merged geometry buffer works at any time of day.
// Additive and unshaded: no real lights, no extra draw call per lamp.

uniform float night : hint_range(0.0, 1.0) = 0.0;
// Wet roads mirror the lamps: the pool and lens brighten as the
// surface wetness rises (driven by WorldMaterials.set_wetness).
uniform float wet_boost : hint_range(0.5, 2.0) = 1.0;

void fragment() {
	ALBEDO = COLOR.rgb * wet_boost;
	ALPHA = COLOR.a * night * clamp(wet_boost, 1.0, 1.3);
}
