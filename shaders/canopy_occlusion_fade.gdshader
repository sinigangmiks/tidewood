shader_type canvas_item;

// Mobile-safe (gl_compatibility) overhead canopy occlusion fade + gentle wind sway.
// Attach to Layer 3 separate tree canopy crowns & tall cabin roof overhangs so they
// smoothly fade semi-transparent whenever the player or pets walk behind them.

uniform vec2 player_world_pos = vec2(0.0, 0.0);
uniform float fade_radius_px = 42.0;
uniform float min_alpha : hint_range(0.15, 1.0) = 0.34;
uniform float wind_speed = 1.6;
uniform float wind_strength : hint_range(0.0, 3.0) = 0.8;

varying vec2 v_world_pos;

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
    float sway = sin(TIME * wind_speed + v_world_pos.x * 0.04 + v_world_pos.y * 0.02) * wind_strength;
    VERTEX.x += round(sway);
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }
    float dist = distance(v_world_pos, player_world_pos);
    float prox = smoothstep(fade_radius_px * 0.35, fade_radius_px, dist);
    float out_alpha = mix(min_alpha, 1.0, prox);
    COLOR = vec4(tex.rgb * COLOR.rgb, tex.a * COLOR.a * out_alpha);
}
