shader_type canvas_item;

uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform float squash : hint_range(-0.35, 0.35) = 0.0;

void vertex() {
    float h = clamp(1.0 - UV.y, 0.0, 1.0);
    VERTEX.x *= (1.0 + squash * 0.85);
    VERTEX.y += h * squash * 10.0;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    if (tex.a < 0.01) {
        discard;
    }
    vec3 base_rgb = tex.rgb * COLOR.rgb;
    vec3 out_rgb = mix(base_rgb, flash_color.rgb, flash_amount);
    COLOR = vec4(out_rgb, tex.a * COLOR.a);
}
