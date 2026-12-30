shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 0.18;
uniform float wetness = 0.58;
uniform vec4 tint_color : source_color = vec4(0.42, 0.44, 0.48, 1.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 base = texture(albedo_tex, uv).rgb * tint_color.rgb;
	float puddle_mask = smoothstep(0.50, 0.72, noise(world_pos.xz * 0.08));
	ALBEDO = mix(base, base * 0.48, puddle_mask * wetness);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.12, puddle_mask * wetness);
	ROUGHNESS = mix(0.78, 0.24, puddle_mask * wetness);
	METALLIC = mix(0.0, 0.08, puddle_mask * wetness);
	SPECULAR = mix(0.42, 0.72, puddle_mask * wetness);
}
