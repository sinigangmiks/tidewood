shader_type canvas_item;
render_mode blend_add;

uniform vec2 scroll_a = vec2(0.022, 0.014);
uniform vec2 scroll_b = vec2(-0.016, 0.019);
uniform float world_scale = 0.009;
uniform float intensity : hint_range(0.0, 0.8) = 0.22;
uniform vec4 caustic_color : source_color = vec4(0.55, 0.94, 0.98, 1.0);

varying vec2 v_world_pos;

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    vec2 uv_a = v_world_pos * world_scale + TIME * scroll_a;
    vec2 uv_b = v_world_pos * (world_scale * 1.18) + TIME * scroll_b;
    float a = texture(TEXTURE, uv_a).a;
    float b = texture(TEXTURE, uv_b).a;
    float shimmer = clamp(a * 0.6 + b * 0.6 + a * b * 0.5, 0.0, 1.0);
    COLOR = vec4(caustic_color.rgb * intensity, shimmer * caustic_color.a * intensity);
}
