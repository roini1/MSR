shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec3 deep_color : source_color = vec3(0.01, 0.03, 0.07);
uniform vec3 shallow_color : source_color = vec3(0.03, 0.11, 0.20);
uniform vec3 sky_reflect_color : source_color = vec3(0.16, 0.26, 0.44);
uniform vec3 moon_dir = vec3(0.32, 0.55, -0.77);
uniform vec3 moon_color : source_color = vec3(0.75, 0.86, 1.0);

uniform float wave_speed : hint_range(0.1, 2.5) = 0.65;
uniform float wave_scale : hint_range(0.01, 0.3) = 0.07;
uniform float wave_height_amp : hint_range(0.02, 0.8) = 0.22;
uniform float roughness : hint_range(0.01, 0.4) = 0.06;

varying vec3 world_pos;

float calc_wave(vec2 p, float t) {
	float w = 0.0;
	w += sin(dot(p, vec2(1.0, 0.35)) * 1.15 + t * 1.35) * 0.42;
	w += sin(dot(p, vec2(-0.55, 0.85)) * 1.72 - t * 1.60) * 0.28;
	w += sin(dot(p, vec2(0.40, -0.92)) * 2.85 + t * 2.15) * 0.18;
	w += cos(dot(p, vec2(-0.88, -0.45)) * 4.10 - t * 2.70) * 0.12;
	return w * wave_height_amp;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += calc_wave(world_pos.xz * wave_scale, TIME * wave_speed);
}

void fragment() {
	vec2 p = world_pos.xz * wave_scale;
	float t = TIME * wave_speed;
	float eps = 0.12;

	float hL = calc_wave(p - vec2(eps, 0.0), t);
	float hR = calc_wave(p + vec2(eps, 0.0), t);
	float hD = calc_wave(p - vec2(0.0, eps), t);
	float hU = calc_wave(p + vec2(0.0, eps), t);

	vec3 n_world = normalize(vec3(hL - hR, 1.15, hD - hU));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Fresnel reflection
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.2);
	vec3 col = mix(deep_color, shallow_color, fresnel * 0.65);
	col = mix(col, sky_reflect_color, fresnel * 0.78);

	// Kilau bulan (moonlight sparkle) di permukaan ombak
	vec3 view_dir = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 half_vec = normalize(normalize(moon_dir) + view_dir);
	float spec = pow(max(dot(n_world, half_vec), 0.0), 180.0);
	col += moon_color * spec * 2.4;

	ALBEDO = col;
	METALLIC = 0.16;
	ROUGHNESS = roughness;
	SPECULAR = 0.90;
	CLEARCOAT = 0.65;
	CLEARCOAT_ROUGHNESS = 0.05;
}
