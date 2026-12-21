shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Warm light pools on the road under street lamps, and the small glowing lamp
// heads. Vertex colour carries the tint and the falloff (alpha 1 at the centre,
// 0 at the rim). `night` (0 in daylight, 1 at full night) fades the whole layer
// out by day, so one merged geometry buffer works at any time of day.
// Additive and unshaded: no real lights, no extra draw call per lamp.
// `wet_boost` brightens the pools on wet asphalt (lamps mirror in the road),
// and a few faulty lamps sputter: their hashed world cell flickers the buzz
// of a dying ballast, lens and pool together.

uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float wet_boost : hint_range(0.5, 2.0) = 1.0;
uniform float flicker_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fl = 1.0;
	if (flicker_amount > 0.01) {
		vec2 cell = floor(world_pos.xz / 26.0);
		float h = hash21(cell);
		if (h > 0.93) {
			float t = TIME * (6.0 + h * 17.0) + h * 91.0;
			float buzz = step(0.30, fract(t));
			float sputter = step(0.72, fract(t * 0.21 + h * 7.0));
			fl = mix(1.0, mix(0.45, 1.0, buzz * sputter), flicker_amount);
		}
	}
	ALBEDO = COLOR.rgb * wet_boost * fl;
	ALPHA = COLOR.a * night * clamp(wet_boost, 1.0, 1.3) * fl;
}
