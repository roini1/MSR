shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 asphalt_color : source_color = vec4(0.05, 0.055, 0.065, 1.0);
uniform float wetness : hint_range(0.0, 1.0) = 0.78;
uniform float line_width : hint_range(0.01, 0.1) = 0.025;
uniform float uv_scale = 20.0;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
    vec2 uv = UV * vec2(1.0, uv_scale);
    float puddle = smoothstep(0.35, 0.65, noise(uv * 0.45));
    float grain = noise(uv * 22.0) * 0.04;

    // Garis putus-putus tengah & garis bahu jalan
    float center_line = step(abs(UV.x - 0.5), line_width * 0.5) * step(0.45, fract(uv.y * 0.6));
    float edge_left = step(UV.x, line_width * 1.4);
    float edge_right = step(1.0 - line_width * 1.4, UV.x);
    float paint = clamp(center_line + edge_left + edge_right, 0.0, 1.0);

    vec3 base_col = asphalt_color.rgb + vec3(grain);
    ALBEDO = mix(base_col, vec3(0.85, 0.85, 0.8), paint);
    ROUGHNESS = mix(0.65, 0.08, puddle * wetness) * (1.0 - paint * 0.3);
    METALLIC = mix(0.05, 0.25, puddle * wetness);
    SPECULAR = mix(0.4, 0.9, puddle * wetness);
}
