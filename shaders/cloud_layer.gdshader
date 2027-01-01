shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 cloud_tint : source_color = vec4(0.91, 0.94, 1.0, 0.52);
uniform float cloud_scale = 0.075;
uniform float cloud_speed = 0.012;
varying vec2 cloud_uv;
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
float noise2(vec2 p) {
    vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
    return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),
               mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex() { cloud_uv = UV; }
void fragment() {
    vec2 p = cloud_uv * 8.0 + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.31);
    float n = noise2(p) * 0.58 + noise2(p * 2.1) * 0.28 + noise2(p * 4.3) * 0.14;
    float density = smoothstep(0.48, 0.72, n);
    float edge = smoothstep(0.0, 0.12, UV.y) * smoothstep(0.0, 0.12, 1.0-UV.y);
    ALBEDO = cloud_tint.rgb;
    ALPHA = density * edge * cloud_tint.a;
}