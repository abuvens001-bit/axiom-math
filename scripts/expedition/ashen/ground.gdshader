shader_type spatial;
// Layers from the art sheet: ash, ruined ground, boss land, molten rock, lava.
// COLOR.rgb is the region colour, 1.0 - COLOR.a the amount of lava, UV.x how
// much of the Ashen Lands is here.
render_mode cull_back;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D ash_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruined_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D land_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D molten_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lava_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 world_shift = vec2(0.0);
uniform bool rich = true; // extra ground layers; off on phones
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

	vec3 ground = texture(ash_tex, ground_pos * 0.16).rgb;
	if (rich) {
		ground = mix(ground, texture(ruined_tex, ground_pos * 0.13).rgb, smoothstep(0.42, 0.6, patches));
		ground = mix(ground, texture(land_tex, ground_pos * 0.11).rgb, smoothstep(0.68, 0.82, wide));
	}
	ground *= 0.36 + fine * 0.34;

	float lava = 1.0 - COLOR.a;
	vec3 molten = texture(molten_tex, ground_pos * 0.14).rgb;
	// Cracked, glowing banks around every river.
	float bank = smoothstep(0.02, 0.3, lava + (fine - 0.5) * 0.2);
	ground = mix(ground, molten, bank);
	float glow = bank * smoothstep(0.25, 0.75, molten.r - molten.b);

	vec2 drift = vec2(texture(grain, ground_pos * 0.05 + vec2(TIME * 0.012, 0.0)).r,
		texture(grain, ground_pos * 0.05 - vec2(0.0, TIME * 0.015)).r) * 0.45;
	vec3 flow = texture(lava_tex, ground_pos * 0.09 + drift + vec2(TIME * 0.008, TIME * 0.004)).rgb;
	float river = smoothstep(0.45, 0.6, lava + (fine - 0.5) * 0.22);

	vec3 base = mix(plain, ground, UV.x);
	base = mix(base, base * 0.55, smoothstep(0.08, 0.3, slope));
	ALBEDO = mix(base, vec3(0.03), river);
	EMISSION = flow * river * 1.35 + molten * glow * (1.0 - river) * 0.9;
	ROUGHNESS = 0.93;
}
