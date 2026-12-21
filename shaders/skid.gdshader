shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
// Tyre marks: flat dark quads laid on the road. Vertex colour carries the
// rubber tint and the strength in alpha (harder slides leave darker marks).

void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
