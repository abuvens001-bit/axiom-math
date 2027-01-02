shader_type spatial;
// Ground of the swamp, crystal and dark biomes: two blended layers plus pools of
// water or glowing cracks. COLOR.rgb is the region colour, UV.x how much of the
// biome is here, so borders fade to plain ground.
render_mode cull_back;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D second_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D feature_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 world_shift = vec2(0.0);
uniform float pool_from = 0.6; // higher means fewer pools
uniform float glow = 0.0; // how strongly the pools light up
uniform float pool_roughness = 0.9;
varying vec2 ground_pos;
varying float slope;

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_shift;
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	float fine = texture(grain, ground_pos * 0.09).r;
	float wide = texture(grain, ground_pos * 0.011).r;
	float patches = texture(grain, ground_pos * 0.027 + 0.37).r;
	vec3 plain = COLOR.rgb * (0.4 + fine * 0.55 + wide * 0.4);

	vec3 ground = texture(ground_tex, ground_pos * 0.13).rgb;
	ground = mix(ground, texture(second_tex, ground_pos * 0.11).rgb, smoothstep(0.46, 0.62, patches));
	ground *= 0.7 + fine * 0.6;

	float low = texture(grain, ground_pos * 0.019 + 0.71).r + (fine - 0.5) * 0.12;
	float pool = smoothstep(pool_from, pool_from + 0.05, low) * (1.0 - smoothstep(0.03, 0.1, slope)) * UV.x;
	vec2 drift = vec2(sin(TIME * 0.21), cos(TIME * 0.17)) * 0.012;
	vec3 feature = texture(feature_tex, ground_pos * 0.08 + drift).rgb;

	vec3 base = mix(plain, ground, UV.x);
	base = mix(base, base * 0.55, smoothstep(0.08, 0.3, slope));
	ALBEDO = mix(base, feature, pool);
	EMISSION = feature * feature * pool * glow;
	ROUGHNESS = mix(0.93, pool_roughness, pool);
}
