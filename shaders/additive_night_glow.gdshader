shader_type canvas_item;
render_mode unshaded, blend_add;

// Mobile-safe unshaded additive night glow with organic candle flicker or mystic rune pulse.
// Attach to _emit masks for Hearth, Lanterns, Rune Walls, Waystones, Lighthouse, and Beast Eyes.

uniform vec4 glow_color : source_color = vec4(1.0, 0.85, 0.55, 1.0);
uniform float glow_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float night_ramp : hint_range(0.0, 1.0) = 1.0;
// 0 = warm fire/candle flicker, 1 = calm breathing rune/wisp pulse, 2 = steady
uniform int pulse_mode = 0;
uniform float pulse_speed = 4.2;
uniform float pulse_amplitude : hint_range(0.0, 0.45) = 0.12;
uniform float phase_offset = 0.0;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }

    float t = TIME * pulse_speed + phase_offset;
    float wave = 1.0;
    if (pulse_mode == 0) {
        // Multi-frequency organic candle flicker
        float flick = sin(t) * 0.55 + sin(t * 2.37 + 1.1) * 0.30 + sin(t * 5.13 + 2.4) * 0.15;
        wave = 1.0 + flick * pulse_amplitude;
    } else if (pulse_mode == 1) {
        // Smooth mystical rune breathing
        wave = 1.0 + sin(t * 0.55) * pulse_amplitude;
    }

    float strength = max(0.0, glow_intensity * night_ramp * wave);
    COLOR = vec4(tex.rgb * glow_color.rgb * strength, tex.a * clamp(night_ramp, 0.0, 1.0));
}
