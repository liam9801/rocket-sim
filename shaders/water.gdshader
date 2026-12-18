shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
// Hobsons Bay / Port Phillip water. The shoreline comes from a baked signed
// distance texture: > 0 is water. Foam collects along the zero isoline.

uniform sampler2D shoreline_sdf : filter_linear, repeat_disable;
uniform vec2 sdf_origin = vec2(-5544.7, -4641.0);
uniform vec2 sdf_size = vec2(9264.0, 8144.0);
uniform float sdf_range = 200.0;
uniform vec3 shallow_color : source_color = vec3(0.13, 0.33, 0.38);
uniform vec3 deep_color : source_color = vec3(0.03, 0.11, 0.17);
uniform float wave_strength = 0.45;
uniform float foam_amount = 0.55;

varying vec3 world_pos;

float wave(vec2 p, float t) {
	return sin(p.x * 0.09 + t * 1.1) * 0.5 + sin(p.y * 0.13 - t * 0.9) * 0.5
		+ sin((p.x + p.y) * 0.05 + t * 0.6) * 0.35;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 raw_uv = (world_pos.xz - sdf_origin) / sdf_size;
	vec2 uv = clamp(raw_uv, vec2(0.0005), vec2(0.9995));
	// 5-tap blur hides the 8 m grid of the baked distance texture so the
	// shoreline reads as a smooth, natural waterline instead of a hard line.
	vec2 texel = 1.0 / vec2(textureSize(shoreline_sdf, 0));
	float s0 = texture(shoreline_sdf, uv).r;
	float s1 = texture(shoreline_sdf, clamp(uv + vec2(texel.x, 0.0), vec2(0.0), vec2(1.0))).r;
	float s2 = texture(shoreline_sdf, clamp(uv - vec2(texel.x, 0.0), vec2(0.0), vec2(1.0))).r;
	float s3 = texture(shoreline_sdf, clamp(uv + vec2(0.0, texel.y), vec2(0.0), vec2(1.0))).r;
	float s4 = texture(shoreline_sdf, clamp(uv - vec2(0.0, texel.y), vec2(0.0), vec2(1.0))).r;
	float blur = (s0 * 2.0 + s1 + s2 + s3 + s4) / 6.0;
	float signed_distance = (blur - 0.5) * 2.0 * sdf_range;
	bool outside = raw_uv.x < 0.0 || raw_uv.y < 0.0 || raw_uv.x > 1.0 || raw_uv.y > 1.0;
	if (outside) {
		// Past the baked area: open sea continues to the horizon, land does not.
		if (signed_distance < 8.0) {
			discard;
		}
	} else {
		float alpha_edge = smoothstep(-2.6, 4.8, signed_distance);
		if (alpha_edge < 0.01) {
			discard;
		}
	}
	float alpha = outside ? 1.0 : smoothstep(-2.6, 4.8, signed_distance);

	float depth = clamp(signed_distance, 0.0, 60.0);

	// animated ripple normals
	float t = TIME;
	vec3 n = vec3(0.0, 1.0, 0.0);
	n.x += wave(world_pos.xz, t) * 0.04 * wave_strength;
	n.z += wave(world_pos.xz * 1.13 + 21.0, t * 0.9) * 0.04 * wave_strength;
	n = normalize(n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float foam_band = smoothstep(11.0, 0.0, signed_distance);
	float foam = foam_band * (0.55 + 0.45 * sin(world_pos.x * 0.55 + world_pos.z * 0.4 + t * 1.7));
	foam = clamp(foam, 0.0, 1.0) * foam_amount;

	ALBEDO = mix(shallow_color, deep_color, clamp(depth / 34.0, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.92, 0.94), foam);
	ROUGHNESS = mix(0.16, 0.035, clamp(depth / 20.0, 0.0, 1.0));
	SPECULAR = 0.75;
	METALLIC = 0.0;
	ALPHA = mix(alpha, 1.0, clamp(depth / 6.0, 0.0, 1.0));
	EMISSION = vec3(0.75, 0.85, 0.9) * foam * 0.35;
}
