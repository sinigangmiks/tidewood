shader_type canvas_item;

// Mobile-safe shallow water submersion tint & soft waterline clip for wading heroes/pets.
// When submerge_ratio == 0.0, acts as a zero-overhead pass-through.

uniform float submerge_ratio : hint_range(0.0, 0.5) = 0.0;
uniform vec3 water_tint : source_color = vec3(0.32, 0.66, 0.74);
uniform vec3 meniscus_color : source_color = vec3(0.86, 0.96, 0.96);
uniform float wave_amp = 0.012;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.02) {
        discard;
    }
    vec3 col = tex.rgb * COLOR.rgb;
    float out_a = tex.a * COLOR.a;
    if (submerge_ratio > 0.01) {
        float wave = sin(UV.x * 16.0 + TIME * 5.2) * wave_amp;
        float line_y = 1.0 - submerge_ratio + wave;
        if (UV.y > line_y) {
            float depth_t = clamp((UV.y - line_y) / max(0.05, submerge_ratio), 0.0, 1.0);
            col = mix(col, water_tint, 0.42 + depth_t * 0.25);
            out_a *= mix(0.84, 0.28, depth_t);
            if (UV.y - line_y < 0.028) {
                col = mix(col, meniscus_color, 0.72);
                out_a = max(out_a, tex.a * 0.85);
            }
        }
    }
    COLOR = vec4(col, out_a);
}
