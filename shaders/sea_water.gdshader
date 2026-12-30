shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.01, 0.04, 0.11);
uniform vec3 shallow_color : source_color = vec3(0.03, 0.14, 0.24);
uniform float wave_speed : hint_range(0.1, 3.0) = 0.65;
uniform float wave_scale : hint_range(0.01, 0.2) = 0.045;
uniform float wave_strength : hint_range(0.0, 0.5) = 0.16;
uniform float roughness_val : hint_range(0.02, 0.5) = 0.09;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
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
	float w = sin(world_pos.x * 0.06 + TIME * wave_speed) * 0.18
	        + cos(world_pos.z * 0.05 + TIME * wave_speed * 0.8) * 0.14;
	VERTEX.y += w;
}

void fragment() {
	vec2 uv1 = world_pos.xz * wave_scale + vec2(TIME * wave_speed * 0.04, TIME * wave_speed * 0.025);
	vec2 uv2 = world_pos.xz * (wave_scale * 1.9) - vec2(TIME * wave_speed * 0.03, -TIME * wave_speed * 0.035);

	float h1 = noise2(uv1);
	float h2 = noise2(uv2);
	float hx = noise2(uv1 + vec2(0.25, 0.0)) + noise2(uv2 + vec2(0.25, 0.0));
	float hz = noise2(uv1 + vec2(0.0, 0.25)) + noise2(uv2 + vec2(0.0, 0.25));

	vec3 n = normalize(vec3((h1 + h2 - hx) * wave_strength * 4.0, 1.0, (h1 + h2 - hz) * wave_strength * 4.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep_color, shallow_color, fresnel * 0.75 + (h1 * 0.2));
	METALLIC = 0.35;
	ROUGHNESS = mix(roughness_val, 0.28, fresnel * 0.35);
	SPECULAR = 0.85;
}
