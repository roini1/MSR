shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float uv_scale : hint_range(0.02, 1.0) = 0.18;
uniform float wetness : hint_range(0.0, 1.0) = 0.58;
uniform vec3 tint_color : source_color = vec3(0.76, 0.78, 0.82);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 w_uv = world_pos.xz * uv_scale;
	vec3 base_col = texture(albedo_tex, w_uv).rgb * tint_color;

	// Mask genangan air (0 = kering/lembap, 1 = genangan air licin)
	float n = noise2(world_pos.xz * 0.055) * 0.65 + noise2(world_pos.xz * 0.16) * 0.35;
	float puddle = smoothstep(1.0 - wetness, 1.0 - wetness + 0.18, n);

	// Aspal basah terlihat lebih gelap dan mengilap
	ALBEDO = mix(base_col, base_col * 0.48, puddle);
	ROUGHNESS = mix(0.62, 0.07, puddle);
	METALLIC = mix(0.04, 0.28, puddle);
	SPECULAR = mix(0.45, 0.95, puddle);

	// Rata-kan normal di area genangan air agar pantulan terlihat mulus
	vec3 tex_n = texture(normal_tex, w_uv).rgb;
	NORMAL_MAP = mix(tex_n, vec3(0.5, 0.5, 1.0), puddle * 0.92);
	NORMAL_MAP_DEPTH = 1.0;
}
