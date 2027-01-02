shader_type spatial;
// Ashen ground: grain, dark rock on slopes, cooling cracks and flowing lava.
// COLOR.rgb is the base colour, 1.0 - COLOR.a is the amount of lava.
render_mode cull_back;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec2 world_shift = vec2(0.0);
varying vec2 ground_pos;
varying float slope;

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + world_shift;
	slope = 1.0 - NORMAL.y;
}

void fragment() {
	float fine = texture(grain, ground_pos * 0.09).r;
	float wide = texture(grain, ground_pos * 0.013).r;
	vec3 base = COLOR.rgb * (0.62 + fine * 0.55 + wide * 0.3);
	base = mix(base, base * 0.5, smoothstep(0.08, 0.3, slope));
	float lava = 1.0 - COLOR.a;
	// Thin bright cracks spread out from the rivers.
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(texture(grain, ground_pos * 0.045).r - 0.5));
	float near_river = smoothstep(0.02, 0.35, lava);
	float flow_a = texture(grain, ground_pos * 0.06 + vec2(TIME * 0.018, TIME * 0.006)).r;
	float flow_b = texture(grain, ground_pos * 0.11 - vec2(TIME * 0.011, TIME * 0.02)).r;
	float molten = smoothstep(0.45, 0.62, lava + (fine - 0.5) * 0.25);
	vec3 hot = mix(vec3(0.75, 0.08, 0.0), vec3(1.0, 0.72, 0.15), smoothstep(0.35, 0.7, (flow_a + flow_b) * 0.5));
	float crust = smoothstep(0.52, 0.66, flow_b) * 0.75;
	ALBEDO = mix(base, vec3(0.06, 0.02, 0.01), molten);
	EMISSION = hot * molten * (1.5 - crust) + vec3(1.0, 0.3, 0.02) * crack * near_river * (1.0 - molten) * 0.9;
	ROUGHNESS = 0.92;
}
