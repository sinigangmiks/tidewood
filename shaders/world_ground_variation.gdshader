shader_type canvas_item;

// Mobile-safe (gl_compatibility) zero-repetition ground variation shader.
// 1. Groups world coordinates into 2x2 tile blocks and hashes them so ~18% get subtle
//    worn/damp variation (breaking stamped grid patterns).
// 2. Multiplies by large-scale smooth world-space mottling noise for natural sunlit vs shaded patches.

uniform float tile_size_px = 16.0;
uniform float mottle_scale = 0.0065;
uniform float mottle_strength : hint_range(0.0, 0.35) = 0.14;
uniform float block_variant_chance : hint_range(0.0, 0.5) = 0.18;
uniform float block_variant_strength : hint_range(0.0, 0.25) = 0.08;
uniform vec3 warm_patch_tint : source_color = vec3(1.04, 1.02, 0.96);
uniform vec3 cool_patch_tint : source_color = vec3(0.88, 0.93, 0.97);

varying vec2 v_world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float value_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }

    // 2x2 tile block deterministic variation (~18% subtle weathered/damp patches)
    vec2 block_id = floor(v_world_pos / (tile_size_px * 2.0));
    float bh = hash21(block_id);
    float block_factor = 1.0;
    if (bh < block_variant_chance) {
        float sub = hash21(block_id + vec2(19.3, 7.1));
        block_factor = 1.0 - block_variant_strength * (0.4 + 0.6 * sub);
    }

    // Large-scale world-space mottling (2-octave smooth noise)
    float n1 = value_noise(v_world_pos * mottle_scale);
    float n2 = value_noise(v_world_pos * (mottle_scale * 2.3) + vec2(31.7, 14.2));
    float mottle = n1 * 0.68 + n2 * 0.32;

    vec3 patch_tint = mix(cool_patch_tint, warm_patch_tint, mottle);
    float shade = mix(1.0 - mottle_strength, 1.0 + mottle_strength * 0.45, mottle);

    vec3 out_rgb = tex.rgb * COLOR.rgb * patch_tint * shade * block_factor;
    COLOR = vec4(out_rgb, tex.a * COLOR.a);
}
