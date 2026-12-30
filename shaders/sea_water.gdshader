shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.012, 0.035, 0.09, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.02, 0.09, 0.18, 1.0);
uniform float wave_speed = 0.6;
uniform float wave_height = 0.35;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(world_pos.x * 0.06 + TIME * wave_speed) * cos(world_pos.z * 0.05 + TIME * wave_speed * 0.8);
	VERTEX.y += w * wave_height;
}

void fragment() {
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	ALBEDO = mix(deep_color.rgb, shallow_color.rgb, fresnel * 0.65);
	ROUGHNESS = 0.14;
	METALLIC = 0.55;
	SPECULAR = 0.85;
}
