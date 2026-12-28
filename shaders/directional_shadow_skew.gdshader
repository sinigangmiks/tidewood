shader_type canvas_item;

// Mobile-safe 2D directional ground-shadow skew shader (gl_compatibility).
// Attach to a duplicate shadow Sprite2D anchored at the bottom-center (feet/trunk base) of
// trees, walls, stations, and characters. Skews top vertices away from the Sun (Day) or
// nearest Hearth/Lantern (Night, capped to 2 closest lights for 60 FPS on mobile).

uniform vec2 shadow_skew = vec2(0.55, -0.45);
uniform vec4 shadow_color : source_color = vec4(0.08, 0.11, 0.18, 0.34);
uniform float shadow_strength : hint_range(0.0, 1.0) = 1.0;
uniform float soft_tip_fade : hint_range(0.0, 1.0) = 0.45;

void vertex() {
    // UV.y == 1.0 at bottom (anchored to ground), UV.y == 0.0 at top (moves with shadow direction)
    float height_factor = clamp(1.0 - UV.y, 0.0, 1.0);
    // Flatten vertically and skew horizontally away from light source
    VERTEX.x += height_factor * shadow_skew.x * 28.0;
    VERTEX.y += height_factor * (1.0 - abs(shadow_skew.y)) * 14.0;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.08) {
        discard;
    }
    float tip_alpha = mix(1.0, 1.0 - soft_tip_fade, clamp(1.0 - UV.y, 0.0, 1.0));
    COLOR = vec4(shadow_color.rgb, shadow_color.a * shadow_strength * tip_alpha * tex.a);
}
