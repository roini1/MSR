shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 base_color : source_color = vec4(0.11, 0.24, 0.08, 1.0);
uniform vec4 tip_color : source_color = vec4(0.18, 0.34, 0.11, 1.0);
uniform float sway_strength = 0.18;
uniform float sway_speed = 1.6;

void vertex() {
	float mask = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * sway_speed + MODEL_MATRIX[3].x * 0.2 + MODEL_MATRIX[3].z * 0.15) * sway_strength * mask;
}

void fragment() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	ALBEDO = mix(base_color.rgb, tip_color.rgb, h);
	ROUGHNESS = 0.92;
}
