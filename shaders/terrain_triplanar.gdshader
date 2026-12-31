shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

// Phone friendly: five texture reads per pixel, no procedural noise per fragment.
uniform sampler2D terrain_control_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail_noise : filter_linear_mipmap, repeat_enable;
uniform float triplanar_scale = 0.16;
uniform float macro_scale = 0.012;
uniform float height_blend_sharpness = 3.0;
uniform vec3 grass_colour = vec3(0.17, 0.28, 0.08);
uniform vec3 meadow_colour = vec3(0.30, 0.38, 0.12);

varying vec3 world_position;
varying vec3 world_normal;

vec2 triplanar_grain(vec3 p, vec3 n) {
    vec3 w = n * n;
    w /= max(w.x + w.y + w.z, 0.0001);
    return texture(detail_noise, p.zy * triplanar_scale).rg * w.x
        + texture(detail_noise, p.xz * triplanar_scale).rg * w.y
        + texture(detail_noise, p.xy * triplanar_scale).rg * w.z;
}
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
    vec4 weights = texture(terrain_control_map, UV);
    vec2 grain = triplanar_grain(world_position, world_normal);
    float macro = texture(detail_noise, world_position.xz * macro_scale).r;

    float soil = clamp(weights.g + (grain.g - 0.5) * height_blend_sharpness * weights.g * (1.0 - weights.g), 0.0, 1.0);
    float rock = max(weights.b, smoothstep(0.16, 0.5, 1.0 - world_normal.y));
    float wet = weights.a;

    vec3 grass_col = mix(grass_colour, meadow_colour, macro);
    vec3 soil_col = vec3(0.34, 0.24, 0.14);
    vec3 rock_col = vec3(0.37, 0.36, 0.32);
    vec3 wet_col = vec3(0.20, 0.25, 0.16);
    vec3 albedo = mix(grass_col, soil_col, soil);
    albedo = mix(albedo, wet_col, wet);
    albedo = mix(albedo, rock_col, rock);
    albedo *= 0.72 + grain.r * 0.56;
    ALBEDO = albedo;
    ROUGHNESS = 0.95;
}
