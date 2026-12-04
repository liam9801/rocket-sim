shader_type spatial;
// Procedural Earth: ocean, continents, deserts and polar caps, lit by the sun.

uniform vec3 ocean_color : source_color = vec3(0.045, 0.16, 0.36);
uniform vec3 shallow_color : source_color = vec3(0.09, 0.32, 0.52);
uniform vec3 land_color : source_color = vec3(0.20, 0.29, 0.15);
uniform vec3 desert_color : source_color = vec3(0.52, 0.45, 0.27);
uniform vec3 ice_color : source_color = vec3(0.85, 0.90, 0.95);

varying vec3 model_normal;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm(vec3 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 5; i++) {
		value += amplitude * value_noise(p);
		p *= 2.02;
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	model_normal = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(model_normal);
	float continents = fbm(n * 3.4 + vec3(17.0, 3.0, 8.0));
	float detail = fbm(n * 11.0);
	float land_mask = smoothstep(0.50, 0.56, continents + detail * 0.05);
	float ice = smoothstep(0.80, 0.93, abs(n.y));

	vec3 water = mix(ocean_color, shallow_color, smoothstep(0.34, 0.50, continents));
	vec3 ground = mix(land_color, desert_color, smoothstep(0.52, 0.72, detail));
	vec3 albedo = mix(water, ground, land_mask);
	albedo = mix(albedo, ice_color, ice * 0.9);

	ALBEDO = albedo;
	ROUGHNESS = mix(0.94, 0.78, land_mask);
	SPECULAR = 0.25;
}
