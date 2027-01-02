shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;

uniform bool use_albedo_tex = false;
uniform bool use_normal_tex = false;
uniform bool use_roughness_tex = false;
uniform vec2 uv_scale = vec2(2.0, 24.0);

uniform vec3 base_color : source_color = vec3(0.09, 0.10, 0.12);
uniform float wetness : hint_range(0.0, 1.0) = 0.78;
uniform float puddle_threshold : hint_range(0.2, 0.8) = 0.48;
uniform float puddle_scale : hint_range(0.01, 0.4) = 0.065;
uniform float base_roughness : hint_range(0.2, 1.0) = 0.82;
uniform float puddle_roughness : hint_range(0.01, 0.2) = 0.035;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

uniform bool enable_rain_ripples = true;
uniform float ripple_speed : hint_range(0.5, 4.0) = 2.0;
uniform float ripple_scale : hint_range(0.5, 8.0) = 3.2;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

float rain_ripple(vec2 uv, float t) {
	vec2 id = floor(uv);
	vec2 gv = fract(uv) - 0.5;
	float rnd = hash21(id);
	float phase = fract(t * 0.45 + rnd);
	float d = length(gv);
	float ring = sin((d - phase * 0.65) * 42.0) * exp(-d * 6.5) * (1.0 - phase);
	return ring * step(0.15, rnd);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 col = use_albedo_tex ? texture(albedo_tex, uv).rgb : base_color;

	// Mikro-kerikil aspal prosedural
	float grain = noise(world_pos.xz * 22.0) * 0.08 - 0.04;
	col += vec3(grain);

	// Retakan halus: garis gelap tipis dari punggungan noise berlapis,
	// memudar di area genangan agar tetap terbaca sebagai aspal basah.
	float crack_field = fbm(world_pos.xz * 1.15 + vec2(17.3, 4.1));
	float crack = smoothstep(0.022, 0.0, abs(crack_field - 0.5)) * 0.20;
	float crack_field2 = fbm(world_pos.xz * 2.6 + vec2(3.7, 29.2));
	crack += smoothstep(0.018, 0.0, abs(crack_field2 - 0.52)) * 0.13;
	col *= 1.0 - clamp(crack, 0.0, 0.30);

	// Mask genangan air (fBM berlapis)
	float n = fbm(world_pos.xz * puddle_scale);
	float puddle = smoothstep(puddle_threshold, puddle_threshold + 0.16, n) * wetness;
	float damp = smoothstep(puddle_threshold - 0.18, puddle_threshold + 0.05, n) * wetness;

	// Aspal lembap/basah lebih gelap & kaya kontras
	col *= mix(1.0, 0.46, max(damp * 0.7, puddle));

	// Roughness akhir
	float rough_in = use_roughness_tex ? texture(roughness_tex, uv).r : base_roughness;
	float rough = mix(rough_in, rough_in * 0.58, damp);
	rough = mix(rough, puddle_roughness, puddle);

	// Normal: permukaan aspal merata jadi kaca di area genangan + riak hujan
	vec3 n_map = use_normal_tex ? texture(normal_tex, uv).rgb : vec3(0.5, 0.5, 1.0);
	vec3 flat_n = vec3(0.5, 0.5, 1.0);
	vec3 final_n = mix(n_map, flat_n, puddle * 0.92);

	if (enable_rain_ripples && puddle > 0.08) {
		float r1 = rain_ripple(world_pos.xz * ripple_scale, TIME * ripple_speed);
		float r2 = rain_ripple(world_pos.xz * ripple_scale * 1.37 + 11.4, TIME * ripple_speed * 1.15);
		float rip = (r1 + r2) * puddle * 0.35;
		final_n.x += rip;
		final_n.y += rip;
	}

	ALBEDO = col;
	METALLIC = mix(0.03, 0.38, puddle);
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	SPECULAR = mix(0.45, 0.95, puddle);
	NORMAL_MAP = clamp(final_n, 0.0, 1.0);
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - puddle * 0.6);
	CLEARCOAT = puddle * 0.92;
	CLEARCOAT_ROUGHNESS = 0.04;
}
