shader_type spatial;
// Lava pouring down a cliff.
render_mode unshaded, cull_disabled;
uniform sampler2D lava_tex : source_color, filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 flow = vec2(UV.x * 1.4 + sin(UV.y * 9.0 + TIME) * 0.03, UV.y * 2.0 - TIME * 0.45);
	vec3 colour = texture(lava_tex, flow).rgb * 1.5;
	colour *= 0.7 + 0.5 * texture(lava_tex, flow * vec2(2.3, 0.7) + vec2(0.4, -TIME * 0.2)).r;
	ALBEDO = colour;
	ALPHA = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
}
