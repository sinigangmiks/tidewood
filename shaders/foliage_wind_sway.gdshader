shader_type canvas_item;

uniform float wind_speed = 1.8;
uniform float wind_strength : hint_range(0.0, 4.0) = 1.1;
uniform float pixel_snap = 1.0;

varying vec2 v_world_pos;

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
    float bend = clamp(1.0 - UV.y, 0.0, 1.0);
    bend = bend * bend;
    float phase = v_world_pos.x * 0.045 + v_world_pos.y * 0.025;
    float sway = sin(TIME * wind_speed + phase) * 0.7 + sin(TIME * wind_speed * 2.13 + phase * 1.7) * 0.3;
    float dx = sway * wind_strength * bend;
    if (pixel_snap > 0.0) {
        dx = round(dx / pixel_snap) * pixel_snap;
    }
    VERTEX.x += dx;
}
