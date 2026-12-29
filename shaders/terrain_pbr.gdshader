shader_type spatial;
render_mode cull_disabled;
varying vec3 world_position;
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0,0.0)), f.x),
               mix(hash21(i + vec2(0.0,1.0)), hash21(i + vec2(1.0,1.0)), f.x), f.y);
}
void fragment() {
    vec3 base = COLOR.rgb;
    float detail = noise2(world_position.xz * 1.8) * 0.10 + noise2(world_position.xz * 7.0) * 0.035;
    ALBEDO = clamp(base * (0.88 + detail), vec3(0.035), vec3(1.0));
    ROUGHNESS = 0.91 - detail * 0.25;
    METALLIC = 0.015;
    SPECULAR = 0.22;
}