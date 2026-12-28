shader_type canvas_item;

uniform sampler2D mottle_tex : repeat_enable, filter_linear;
uniform float tile_size_px = 16.0;
uniform float mottle_scale = 0.0022;
uniform float mottle_strength : hint_range(0.0, 0.35) = 0.10;
uniform float block_variant_chance : hint_range(0.0, 0.5) = 0.14;
uniform float block_variant_strength : hint_range(0.0, 0.25) = 0.05;
uniform float saturation : hint_range(0.0, 1.5) = 0.78;
uniform float brightness_scale : hint_range(0.5, 1.2) = 0.90;
uniform vec3 warm_patch_tint : source_color = vec3(1.01, 0.99, 0.94);
uniform vec3 cool_patch_tint : source_color = vec3(0.89, 0.93, 0.92);

varying vec2 v_world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }
    vec2 block_id = floor(v_world_pos / (tile_size_px * 2.0));
    float bh = hash21(block_id);
    float block_factor = (bh < block_variant_chance)
        ? (1.0 - block_variant_strength * (0.45 + 0.55 * hash21(block_id + vec2(19.3, 7.1))))
        : 1.0;

    float mottle = texture(mottle_tex, v_world_pos * mottle_scale).r;
    vec3 patch_tint = mix(cool_patch_tint, warm_patch_tint, mottle);
    float shade = mix(1.0 - mottle_strength, 1.0 + mottle_strength * 0.35, mottle);

    // Calm Layer 0 stage: soften saturation (~22% down) and tile contrast so Layer 2B heroes pop
    vec3 col = tex.rgb * COLOR.rgb * patch_tint * shade * block_factor;
    float luma = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(vec3(luma), col, saturation) * brightness_scale;
    COLOR = vec4(col, tex.a * COLOR.a);
}
