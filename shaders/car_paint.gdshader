shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform vec3 base_color : source_color = vec3(0.10, 0.11, 0.14);
uniform vec3 edge_tint : source_color = vec3(0.28, 0.34, 0.45);
uniform vec3 flake_color : source_color = vec3(0.85, 0.90, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.88;
uniform float roughness : hint_range(0.05, 0.8) = 0.24;
uniform float clearcoat : hint_range(0.0, 1.0) = 1.0;
uniform float clearcoat_roughness : hint_range(0.01, 0.3) = 0.04;
uniform float flake_intensity : hint_range(0.0, 1.0) = 0.32;

varying vec3 local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	vec3 paint = mix(base_color, edge_tint, fresnel * 0.65);

	// Flake metalik halus di permukaan bodi
	float flake = step(0.86, hash31(floor(local_pos * 180.0))) * flake_intensity;
	paint += flake_color * flake * (1.0 - fresnel * 0.4);
	// Langit malam terpantul lebih kuat di tepi bodi (fresnel), seperti
	// clearcoat mobil asli di bawah lampu jalan.
	paint += edge_tint * fresnel * fresnel * 0.55;

	ALBEDO = paint;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	SPECULAR = 0.85;
	CLEARCOAT = clearcoat;
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
}
