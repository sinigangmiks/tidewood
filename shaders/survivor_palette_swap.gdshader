shader_type canvas_item;

// Mobile-safe HSV hue-range palette swapper for Tidewood's hooded survivor.
// Handles subtle color variance across M0-06 (walk), M0-13 (combat), and M3-00 (axe).
// Note: In Godot 4.x canvas_item fragment(), COLOR already includes texture(TEXTURE, UV).
// Capture vertex COLOR in a varying so we multiply ONLY by node modulate/self_modulate.

uniform vec4 cloak_target_color : source_color = vec4(0.24, 0.56, 0.62, 1.0);
uniform vec4 skin_target_color : source_color = vec4(0.95, 0.78, 0.62, 1.0);
uniform vec4 hair_target_color : source_color = vec4(0.36, 0.22, 0.14, 1.0);
uniform float cloak_blend : hint_range(0.0, 1.0) = 1.0;
uniform float skin_blend : hint_range(0.0, 1.0) = 1.0;
uniform float hair_blend : hint_range(0.0, 1.0) = 1.0;
uniform float submerge_ratio : hint_range(0.0, 0.5) = 0.0;
uniform vec3 water_tint : source_color = vec3(0.32, 0.66, 0.74);
uniform vec3 meniscus_color : source_color = vec3(0.86, 0.96, 0.96);

varying vec4 v_modulate;

void vertex() {
    v_modulate = COLOR;
}

vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

vec3 recolor_preserve_value(vec3 src_hsv, vec3 target_rgb, float base_v, float min_ratio, float max_ratio, float gamma_lift) {
    vec3 tgt_hsv = rgb2hsv(target_rgb);
    float v_ratio = clamp(pow(max(src_hsv.z, 0.01) / max(base_v, 0.05), gamma_lift), min_ratio, max_ratio);
    float sat = clamp(tgt_hsv.y * (0.80 + 0.20 * src_hsv.y), 0.0, 1.0);
    return hsv2rgb(vec3(tgt_hsv.x, sat, clamp(tgt_hsv.z * v_ratio, 0.0, 1.0)));
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.05) {
        discard;
    }
    vec3 hsv = rgb2hsv(tex.rgb);
    vec3 out_rgb = tex.rgb;

    // 1. Cloak teal band (covers full hood + cloak folds H 0.43..0.66, V >= 0.14 while sparing ink outlines).
    if (hsv.x >= 0.43 && hsv.x <= 0.66 && hsv.y >= 0.18 && hsv.z >= 0.14) {
        vec3 swapped = recolor_preserve_value(hsv, cloak_target_color.rgb, 0.36, 0.48, 1.32, 0.78);
        out_rgb = mix(out_rgb, swapped, cloak_blend);
    }
    // 2. Tightened skin peach band (natural face tones under dusk/night tinting).
    else if (hsv.x >= 0.035 && hsv.x <= 0.105 && hsv.y >= 0.22 && hsv.y <= 0.62 && hsv.z >= 0.58) {
        vec3 swapped = recolor_preserve_value(hsv, skin_target_color.rgb, 0.84, 0.74, 1.12, 0.80);
        out_rgb = mix(out_rgb, swapped, skin_blend);
    }
    // 3. Hair warm brown band (richer/darker than skin, above ink outline).
    else if (hsv.x >= 0.03 && hsv.x <= 0.10 && hsv.y >= 0.32 && hsv.z >= 0.20 && hsv.z < 0.48) {
        vec3 swapped = recolor_preserve_value(hsv, hair_target_color.rgb, 0.35, 0.50, 1.25, 0.80);
        out_rgb = mix(out_rgb, swapped, hair_blend);
    }

    float out_a = tex.a;
    if (submerge_ratio > 0.01) {
        float wave = sin(UV.x * 16.0 + TIME * 5.2) * 0.012;
        float line_y = 1.0 - submerge_ratio + wave;
        if (UV.y > line_y) {
            float depth_t = clamp((UV.y - line_y) / max(0.05, submerge_ratio), 0.0, 1.0);
            out_rgb = mix(out_rgb, water_tint, 0.42 + depth_t * 0.25);
            out_a *= mix(0.84, 0.28, depth_t);
            if (UV.y - line_y < 0.028) {
                out_rgb = mix(out_rgb, meniscus_color, 0.72);
                out_a = max(out_a, tex.a * 0.85);
            }
        }
    }
    COLOR = vec4(out_rgb, out_a) * v_modulate;
}
