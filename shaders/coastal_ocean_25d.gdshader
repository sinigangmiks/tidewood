shader_type canvas_item;

// Mobile-safe 2.5D Coastal Ocean, Wet Sand, Surf Foam, Caustics & Flowing River Shader.
// Driven by a tiny world-space RGBA8 depth texture (R = ocean depth, G = river mask).
// Guarantees pixel-exact agreement between shoreline visuals, islet curves, physics,
// spawn exclusions, and hero/pet water travel modes on Android gl_compatibility.

uniform sampler2D depth_tex : filter_linear, repeat_disable;
uniform sampler2D caustics_tex : filter_linear, repeat_enable;
uniform vec2 field_origin_world = vec2(-1024.0, -768.0);
uniform vec2 field_size_world = vec2(3072.0, 1536.0);
uniform float tide_offset = 0.0;
uniform vec3 dry_sand_col : source_color = vec3(0.908, 0.773, 0.528);
uniform vec3 wet_sand_col : source_color = vec3(0.639, 0.512, 0.337);
uniform vec3 shallow_col : source_color = vec3(0.35, 0.70, 0.76);
uniform vec3 mid_col : source_color = vec3(0.16, 0.46, 0.62);
uniform vec3 deep_col : source_color = vec3(0.08, 0.19, 0.33);
uniform vec3 foam_col : source_color = vec3(0.92, 0.96, 0.95);
uniform vec3 glint_col : source_color = vec3(1.0, 0.96, 0.82);
uniform float glint_strength : hint_range(0.0, 1.0) = 0.42;

varying vec2 v_world_pos;

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    // Snap to 1px world grid for crisp pixel-art shoreline aesthetics (zero blurry smudge)
    vec2 wp = floor(v_world_pos) + vec2(0.5);
    vec2 fuv = clamp((wp - field_origin_world) / field_size_world, vec2(0.0), vec2(1.0));
    vec2 field = texture(depth_tex, fuv).rg;

    float ocean_d = field.r + tide_offset;
    float river_m = field.g;

    // Subtle organic wave wobble along the shoreline
    float shore_wave = sin(wp.x * 0.045 + TIME * 1.4) * 0.012 + cos(wp.x * 0.09 - TIME * 1.05) * 0.008;
    float d = ocean_d + shore_wave;

    // 1. Recessed Flowing River Water (northern meandering creek)
    if (river_m > 0.35 && ocean_d < 0.42) {
        float edge = smoothstep(0.35, 0.62, river_m);
        vec3 rcol = mix(vec3(0.14, 0.40, 0.50), vec3(0.24, 0.58, 0.68), edge);
        // Animated horizontal current streaks + tiny crisp ripples
        float streak = sin(wp.x * 0.14 - TIME * 3.0 + sin(wp.y * 0.35) * 2.0) * 0.5 + 0.5;
        float streak2 = cos(wp.x * 0.09 - TIME * 2.1 + wp.y * 0.5) * 0.5 + 0.5;
        float foam_hit = step(0.86, streak * streak2);
        vec2 cuv = wp * 0.018 + vec2(-TIME * 0.045, 0.01);
        float c_val = texture(caustics_tex, cuv).a;
        rcol += vec3(0.18, 0.32, 0.34) * c_val * 0.35;
        rcol = mix(rcol, foam_col, foam_hit * 0.45);
        COLOR = vec4(rcol, 1.0);
    } else if (d < 0.33) {
        // 2. Dry Beach Sand (calm grain + soft ripple, zero diagonal banding!)
        float sn = (hash21(floor(wp / 2.0)) - 0.5) * 0.045;
        float sn2 = sin(wp.y * 0.22 + sin(wp.x * 0.04) * 1.5) * 0.012;
        vec3 col = dry_sand_col * (1.0 + sn + sn2);
        // Soft subtle grain flecks
        float speck = step(0.985, hash21(wp + vec2(17.3, 9.1)));
        col = mix(col, dry_sand_col * 0.88, speck * 0.5);
        COLOR = vec4(col, 1.0);
    } else if (d < 0.41) {
        // 3. Damp Wet Sand Edge (lapping moisture line where surf recedes)
        float t = smoothstep(0.33, 0.41, d);
        float sn = (hash21(floor(wp / 2.0)) - 0.5) * 0.04;
        vec3 col = mix(dry_sand_col, wet_sand_col, t * 0.92) * (1.0 + sn);
        // Crisp receding wet shimmer line
        float wet_rim = smoothstep(0.385, 0.405, d) * (1.0 - step(0.41, d));
        col = mix(col, mix(wet_sand_col, foam_col, 0.42), wet_rim * 0.55);
        COLOR = vec4(col, 1.0);
    } else {
        // 4. Translucent Shallow Turquoise -> Mid Coastal Teal -> Deep Sapphire Blue!
        float s_t = smoothstep(0.41, 0.62, d);
        float d_t = smoothstep(0.60, 0.90, d);
        vec3 col = mix(shallow_col, mid_col, s_t);
        col = mix(col, deep_col, d_t);

        // Animated scrolling caustics STRICTLY in shallow turquoise band (depth 0.41..0.68)!
        float shallow_mask = 1.0 - smoothstep(0.48, 0.72, d);
        if (shallow_mask > 0.02) {
            float ca = texture(caustics_tex, wp * 0.015 + vec2(TIME * 0.022, TIME * 0.014)).a;
            float cb = texture(caustics_tex, wp * 0.018 + vec2(-TIME * 0.016, TIME * 0.019)).a;
            float c_sh = clamp(ca * 0.55 + cb * 0.55 + ca * cb * 0.4, 0.0, 1.0);
            col += vec3(0.45, 0.72, 0.74) * c_sh * shallow_mask * 0.28;
        }

        // Animated lapping pixel surf foam ribbons (2 concentric wave crests rolling ashore!)
        float lap1 = sin(TIME * 2.1 - d * 28.0 + sin(wp.x * 0.05) * 1.4);
        float lap2 = sin(TIME * 1.6 - d * 19.0 + wp.x * 0.03 + 2.2);
        float band1 = smoothstep(0.41, 0.435, d) * (1.0 - smoothstep(0.435, 0.48, d));
        float band2 = smoothstep(0.47, 0.49, d) * (1.0 - smoothstep(0.49, 0.57, d));
        float foam_edge = step(0.41, d) * (1.0 - step(0.432, d));
        float foam_crest1 = step(0.55, lap1) * step(0.18, band1);
        float foam_crest2 = step(0.76, lap2) * step(0.18, band2);
        float foam_amt = clamp(foam_edge * 0.85 + foam_crest1 * 0.72 + foam_crest2 * 0.46, 0.0, 1.0);
        // Subtle foam breakup noise so surf isn't a flat ruler ribbon
        float fn = hash21(floor(wp / vec2(3.0, 2.0)) + floor(vec2(TIME * 1.2, 0.0)));
        foam_amt *= smoothstep(0.12, 0.42, fn + foam_edge * 0.55);
        col = mix(col, foam_col, foam_amt * 0.90);

        // Delicate twinkling sunlit / moonlit sea sparkles offshore (zero chunky rectangles!)
        float off_mask = smoothstep(0.56, 0.78, d);
        if (off_mask > 0.02) {
            vec2 gcell = floor(wp / vec2(4.0, 1.0));
            float gh = hash21(gcell + vec2(3.7, 11.3));
            float pulse = sin(TIME * 2.2 + gh * 24.0 + wp.x * 0.05) * 0.5 + 0.5;
            float glint = step(0.972, gh) * step(0.76, pulse);
            col = mix(col, glint_col, glint * off_mask * glint_strength * 0.62);
        }

        COLOR = vec4(col, 1.0);
    }
}
