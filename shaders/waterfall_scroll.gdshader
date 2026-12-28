shader_type canvas_item;

// Mobile-safe UV-scrolling layer for Tidewood v1.3.0 4-layer recessed waterfall.
// Soft painted horizontal edge mask + top lip fade + subtle pixel wave wobble.

uniform float scroll_speed_y = 0.65;
uniform float wobble_amp = 0.014;
uniform float wobble_freq = 16.0;
uniform float edge_soft = 0.16;
uniform float top_fade = 0.10;
uniform float bottom_fade = 0.12;
uniform float alpha_mul : hint_range(0.0, 1.0) = 1.0;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
    float wave = sin(UV.y * wobble_freq - TIME * 4.8) * wobble_amp;
    vec2 suv = vec2(fract(UV.x + wave), fract(UV.y - TIME * scroll_speed_y));
    vec4 tex = texture(TEXTURE, suv);

    float h_mask = smoothstep(0.0, edge_soft, UV.x) * smoothstep(1.0, 1.0 - edge_soft, UV.x);
    float v_mask = smoothstep(0.0, top_fade, UV.y) * smoothstep(1.0, 1.0 - bottom_fade, UV.y);
    float out_a = tex.a * tint_color.a * alpha_mul * h_mask * v_mask;
    COLOR = vec4(tex.rgb * tint_color.rgb, out_a);
}
