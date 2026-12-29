shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D terrain_control_map : filter_linear_mipmap, repeat_disable;
uniform float triplanar_scale = 0.42;
uniform float macro_scale = 0.035;
uniform float micro_strength = 0.10;
uniform float height_blend_sharpness = 5.0;

varying vec3 world_position;
varying vec3 world_normal;
varying vec4 biome_color;

float hash31(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n000 = hash31(i + vec3(0,0,0));
    float n100 = hash31(i + vec3(1,0,0));
    float n010 = hash31(i + vec3(0,1,0));
    float n110 = hash31(i + vec3(1,1,0));
    float n001 = hash31(i + vec3(0,0,1));
    float n101 = hash31(i + vec3(1,0,1));
    float n011 = hash31(i + vec3(0,1,1));
    float n111 = hash31(i + vec3(1,1,1));
    return mix(mix(mix(n000,n100,f.x),mix(n010,n110,f.x),f.y),
               mix(mix(n001,n101,f.x),mix(n011,n111,f.x),f.y),f.z);
}
vec3 triplanar_grain(vec3 p, vec3 n) {
    vec3 w = pow(abs(n), vec3(4.0));
    w /= max(w.x + w.y + w.z, 0.0001);
    float x = noise3(p.yzx * triplanar_scale);
    float y = noise3(p.xzy * triplanar_scale);
    float z = noise3(p.xyz * triplanar_scale);
    float macro = noise3(p * macro_scale);
    float grain = (x*w.x + y*w.y + z*w.z - 0.5) * 0.22;
    float breakup = (macro - 0.5) * 0.24;
    return vec3(grain + breakup);
}
void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    biome_color = COLOR;
}
void fragment() {
    vec4 weights = texture(terrain_control_map, UV);
    float grass_w = weights.r;
    float soil_w = weights.g;
    float rock_w = weights.b;
    float wet_w = weights.a;

    // Height-aware material competition: higher soil detail wins only where
    // its procedural height rises above the neighboring layer.
    float soil_height = noise3(world_position * 0.31);
    float grass_height = noise3((world_position + vec3(17.0, 3.0, 9.0)) * 0.27);
    float rock_height = noise3((world_position - vec3(8.0, 2.0, 21.0)) * 0.19);
    float soil_mask = smoothstep(-0.12, 0.22,
        (soil_height - grass_height) * height_blend_sharpness + soil_w - grass_w);
    float rock_mask = smoothstep(0.18, 0.68, 1.0 - world_normal.y);
    float grass = grass_w * (1.0 - soil_mask) * (1.0 - rock_mask);
    float soil = max(soil_w * soil_mask, 0.0) * (1.0 - rock_mask);
    float rock = max(rock_w, rock_mask * 0.92);
    float wet = wet_w * (1.0 - rock_mask);

    vec3 grass_col = mix(vec3(0.16,0.25,0.105), vec3(0.30,0.39,0.16), biome_color.g);
    vec3 soil_col = vec3(0.29,0.20,0.12);
    vec3 rock_col = vec3(0.34,0.34,0.31);
    vec3 wet_col = vec3(0.18,0.27,0.20);
    vec3 weights_sum = vec3(grass + soil + rock + wet);
    float total = max(grass + soil + rock + wet, 0.001);
    vec3 albedo = (grass_col*grass + soil_col*soil + rock_col*rock + wet_col*wet) / total;
    float slope = 1.0 - clamp(world_normal.y, 0.0, 1.0);
    float macro = noise3(world_position * macro_scale);
    vec3 grain = triplanar_grain(world_position, world_normal);
    albedo *= 0.88 + macro * 0.24 + grain.x * micro_strength;
    ALBEDO = albedo;
    ROUGHNESS = mix(0.94, 0.78, rock / total);
    METALLIC = 0.0;
}
