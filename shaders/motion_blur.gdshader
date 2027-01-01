shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 blur_direction = vec2(0.0, 0.0);
uniform float blur_amount : hint_range(0.0, 0.02) = 0.0;
void fragment() {
    vec2 d = blur_direction * blur_amount;
    vec4 c = texture(screen_texture, SCREEN_UV) * 0.40;
    c += texture(screen_texture, SCREEN_UV - d) * 0.24;
    c += texture(screen_texture, SCREEN_UV + d) * 0.24;
    c += texture(screen_texture, SCREEN_UV - d * 2.0) * 0.06;
    c += texture(screen_texture, SCREEN_UV + d * 2.0) * 0.06;
    COLOR = c;
}