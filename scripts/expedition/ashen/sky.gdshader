shader_type sky;
// Smoke-covered sky with a burning horizon and the great volcano to the north.

uniform vec3 zenith : source_color = vec3(0.07, 0.05, 0.07);
uniform vec3 horizon : source_color = vec3(0.55, 0.2, 0.09);
uniform float volcano = 1.0;
uniform float smoke = 0.7;
uniform sampler2D grain : filter_linear, repeat_enable;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 colour = mix(horizon, zenith, pow(up, 0.45));
	vec2 plane = EYEDIR.xz / (up + 0.18);
	float cloud = texture(grain, plane * 0.11 + vec2(TIME * 0.004, 0.0)).r * 0.65
		+ texture(grain, plane * 0.29 - vec2(TIME * 0.007, TIME * 0.003)).r * 0.35;
	float mass = smoothstep(0.42, 0.72, cloud) * smoke;
	vec3 belly = mix(vec3(0.05, 0.035, 0.035), horizon * 0.8, (1.0 - up) * 0.5);
	colour = mix(colour, belly, mass);
	// The volcano: a dark cone on the horizon, north of everything.
	if (volcano > 0.01 && EYEDIR.z < 0.0) {
		float side = atan(EYEDIR.x, -EYEDIR.z);
		float rough = (texture(grain, vec2(side * 1.7, 0.3)).r - 0.5) * 0.03;
		float top = 0.23;
		float edge = top - max(abs(side) - 0.07, 0.0) * 0.45 + rough;
		if (EYEDIR.y < edge && abs(side) < 0.75) {
			vec3 rock = mix(vec3(0.045, 0.025, 0.025), horizon * 0.45, 1.0 - smoothstep(0.0, 0.1, EYEDIR.y));
			float stream = 1.0 - smoothstep(0.0, 0.018, abs(texture(grain, vec2(side * 2.3, EYEDIR.y * 0.9)).r - 0.5));
			stream *= smoothstep(0.03, 0.2, EYEDIR.y);
			colour = mix(colour, rock + vec3(1.6, 0.4, 0.02) * stream, volcano);
		}
		// Fire and the column of smoke above the crater.
		float rise = EYEDIR.y - top;
		float glow = exp(-(side * side * 90.0 + rise * rise * 500.0));
		colour += vec3(1.4, 0.45, 0.05) * glow * volcano;
		if (rise > 0.0) {
			float width = 0.05 + rise * 0.45;
			float puff = texture(grain, vec2(side * 1.4, rise * 1.6 - TIME * 0.02)).r;
			float plume = smoothstep(width, width * 0.3, abs(side - rise * 0.35 + (puff - 0.5) * 0.12));
			plume *= smoothstep(0.25, 0.6, puff) * (1.0 - smoothstep(0.25, 0.55, rise));
			colour = mix(colour, vec3(0.09, 0.055, 0.05) + vec3(0.6, 0.18, 0.03) * exp(-rise * 14.0), plume * volcano);
		}
	}
	COLOR = colour;
}
