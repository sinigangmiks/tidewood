shader_type canvas_item;

uniform vec2 wind_velocity = vec2(0.012, 0.005);
uniform float world_scale = 0.0018;
uniform float cloud_opacity : hint_range(0.0, 0.5) = 0.16;
uniform vec3 shadow_tint : source_color = vec3(0.11, 0.17, 0.28);

varying vec2 v_world_pos;

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    vec2 uv1 = v_world_pos * world_scale + TIME * wind_velocity;
    vec2 uv2 = v_world_pos * (world_scale * 0.62) + TIME * (wind_velocity * 0.65) + vec2(0.37, 0.61);
    float c1 = texture(TEXTURE, uv1).a;
    float c2 = texture(TEXTURE, uv2).a;
    float density = smoothstep(0.18, 0.85, c1 * 0.65 + c2 * 0.35);
    COLOR = vec4(shadow_tint, density * cloud_opacity);
}
