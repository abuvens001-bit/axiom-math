shader_type sky;
uniform vec3 horizon_color : source_color = vec3(0.72, 0.80, 0.86);
uniform vec3 zenith_color : source_color = vec3(0.12, 0.29, 0.52);
uniform vec3 sun_color : source_color = vec3(1.0, 0.78, 0.48);
uniform vec3 sun_direction = vec3(0.2, 0.75, -0.5);
void sky() {
    float h = clamp(EYEDIR.y * 0.5 + 0.5, 0.0, 1.0);
    vec3 sky_col = mix(horizon_color, zenith_color, pow(h, 0.72));
    float sun = pow(max(dot(normalize(EYEDIR), normalize(sun_direction)), 0.0), 180.0);
    float glow = pow(max(dot(normalize(EYEDIR), normalize(sun_direction)), 0.0), 8.0);
    COLOR = sky_col + sun_color * (sun * 1.4 + glow * 0.11);
}