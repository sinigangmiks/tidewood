shader_type canvas_item;

// Mobile-safe HSV hue-range palette swapper for Tidewood's hooded survivor.
// Handles subtle color variance across M0-06 (walk), M0-13 (combat), and M3-00 (axe).

uniform vec4 cloak_target_color : source_color = vec4(0.17, 0.35, 0.40, 1.0);
uniform vec4 skin_target_color : source_color = vec4(0.92, 0.72, 0.56, 1.0);
uniform vec4 hair_target_color : source_color = vec4(0.36, 0.22, 0.14, 1.0);
uniform float cloak_blend : hint_range(0.0, 1.0) = 1.0;
uniform float skin_blend : hint_range(0.0, 1.0) = 1.0;
uniform float hair_blend : hint_range(0.0, 1.0) = 1.0;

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

vec3 recolor_preserve_value(vec3 src_hsv, vec3 target_rgb, float base_v) {
    vec3 tgt_hsv = rgb2hsv(target_rgb);
    float v_ratio = clamp(src_hsv.z / max(base_v, 0.05), 0.25, 1.35);
    return hsv2rgb(vec3(tgt_hsv.x, clamp(tgt_hsv.y * (0.75 + 0.25 * src_hsv.y), 0.0, 1.0), clamp(tgt_hsv.z * v_ratio, 0.0, 1.0)));
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.05) {
        discard;
    }
    vec3 hsv = rgb2hsv(tex.rgb);
    vec3 out_rgb = tex.rgb;

    // 1. Cloak teal band (Hue ~0.46 to 0.62, medium-high saturation, not dark ink outline)
    if (hsv.x >= 0.46 && hsv.x <= 0.62 && hsv.y >= 0.22 && hsv.z >= 0.20) {
        vec3 swapped = recolor_preserve_value(hsv, cloak_target_color.rgb, 0.40);
        out_rgb = mix(out_rgb, swapped, cloak_blend);
    }
    // 2. Skin peach band (Hue ~0.04 to 0.11, bright value, medium saturation)
    else if (hsv.x >= 0.04 && hsv.x <= 0.11 && hsv.y >= 0.18 && hsv.y <= 0.58 && hsv.z >= 0.68) {
        vec3 swapped = recolor_preserve_value(hsv, skin_target_color.rgb, 0.88);
        out_rgb = mix(out_rgb, swapped, skin_blend);
    }
    // 3. Hair warm brown band (Hue ~0.04 to 0.10, darker/richer than skin, above ink outline)
    else if (hsv.x >= 0.04 && hsv.x <= 0.10 && hsv.y >= 0.35 && hsv.z >= 0.22 && hsv.z < 0.48) {
        vec3 swapped = recolor_preserve_value(hsv, hair_target_color.rgb, 0.36);
        out_rgb = mix(out_rgb, swapped, hair_blend);
    }

    COLOR = vec4(out_rgb, tex.a) * COLOR;
}
