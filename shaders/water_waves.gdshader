shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;
uniform vec4 water_color : source_color = vec4(0.10, 0.34, 0.43, 0.78);
uniform float wave_scale = 0.32;
uniform float wave_speed = 0.65;
varying vec3 world_position;
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float wave = sin(world_position.x * 0.42 + TIME * wave_speed) * 0.045
               + cos(world_position.z * 0.31 - TIME * wave_speed * 0.8) * 0.035;
    VERTEX.y += wave;
}
void fragment() {
    float a = sin(world_position.x * 0.7 + TIME) * 0.5 + 0.5;
    float b = cos(world_position.z * 0.55 - TIME * 0.8) * 0.5 + 0.5;
    float ripple = smoothstep(0.72, 0.96, a * b);
    ALBEDO = water_color.rgb + vec3(ripple * 0.12);
    ROUGHNESS = 0.19;
    METALLIC = 0.08;
    SPECULAR = 0.82;
    ALPHA = water_color.a;
}