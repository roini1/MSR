shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.11, 0.24, 0.09);
uniform vec3 tip_color : source_color = vec3(0.28, 0.48, 0.16);
uniform float sway_speed : hint_range(0.2, 4.0) = 1.6;
uniform float sway_strength : hint_range(0.0, 0.5) = 0.16;

varying vec3 world_pos;
varying float height_factor;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// UV.y = 0 di atas quad, 1 di bawah (akar)
	height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float bend = height_factor * height_factor;

	float wave = sin(TIME * sway_speed + world_pos.x * 0.35 + world_pos.z * 0.28);
	VERTEX.x += wave * sway_strength * bend;
	VERTEX.z += cos(TIME * sway_speed * 0.7 + world_pos.x * 0.22) * (sway_strength * 0.55) * bend;
}

void fragment() {
	float var = sin(world_pos.x * 0.17) * cos(world_pos.z * 0.19) * 0.5 + 0.5;
	vec3 col = mix(base_color, tip_color, height_factor * (0.78 + var * 0.32));
	ALBEDO = col;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
