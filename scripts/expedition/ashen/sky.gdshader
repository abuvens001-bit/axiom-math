shader_type sky;
// Smoke-covered sky with a burning horizon and the great volcano to the north.

uniform vec3 zenith : source_color = vec3(0.07, 0.05, 0.07);
uniform vec3 horizon : source_color = vec3(0.55, 0.2, 0.09);
uniform float volcano = 1.0;
uniform float smoke = 0.7;
uniform float magic = 0.0; // turns the fire of the sky violet
uniform float moon = 0.0; // the red moon of the dark lands
uniform float frozen = 0.0; // turns the fire of the sky to ice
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
	// To the north: jagged mountains and the black citadel of the Ash Lord,
	// with lava pouring from its gate and a beam of fire above it.
	if (volcano > 0.01 && EYEDIR.z < 0.0) {
		float side = atan(EYEDIR.x, -EYEDIR.z);
		float h = EYEDIR.y;
		float crag = abs(texture(grain, vec2(side * 0.9, 0.31)).r - 0.5) * 0.16
			+ abs(texture(grain, vec2(side * 3.1, 0.77)).r - 0.5) * 0.05;
		float range_top = 0.012 + crag * 0.5;
		float mount = 0.075 - max(abs(side) - 0.12, 0.0) * 0.45 + crag * 0.12;
		float keep = 0.0;
		// Seven broad towers with pointed roofs on a curtain wall.
		for (int i = -3; i <= 3; i++) {
			float n = float(i);
			float centre = n * 0.036;
			float wall = 0.115 + (1.0 - abs(n) / 4.0) * 0.045 + sin(n * 11.7) * 0.008;
			float away = abs(side - centre);
			if (away < 0.012) keep = max(keep, wall);
			keep = max(keep, away < 0.015 ? wall + (1.0 - away / 0.015) * 0.035 : 0.0);
		}
		if (abs(side) < 0.12) keep = max(keep, 0.096);
		// The sky burns behind the citadel, so its outline reads clearly.
		colour += vec3(0.75, 0.2, 0.05) * exp(-(side * side * 40.0 + (h - 0.13) * (h - 0.13) * 160.0)) * volcano;
		float top = max(max(range_top, mount), keep);
		if (h < top && abs(side) < 1.6) {
			float stone = texture(grain, vec2(side * 6.0, h * 5.0)).r;
			vec3 rock = mix(vec3(0.035, 0.018, 0.022), vec3(0.11, 0.045, 0.045), stone);
			rock = mix(rock, horizon * 0.6, (1.0 - smoothstep(0.0, 0.09, h)) * 0.8);
			if (h > mount && h < keep) {
				float window = step(0.72, texture(grain, vec2(side * 31.0, h * 27.0)).r);
				rock = vec3(0.025, 0.012, 0.018) + vec3(1.2, 0.35, 0.03) * window * 0.7;
			}
			float vein = 1.0 - smoothstep(0.0, 0.012, abs(texture(grain, vec2(side * 2.3, h * 1.1)).r - 0.5));
			rock += vec3(1.4, 0.35, 0.02) * vein * step(h, mount) * smoothstep(0.02, 0.1, h) * step(abs(side), 0.35);
			colour = mix(colour, rock, volcano);
		}
		float wave = (texture(grain, vec2(0.2, h * 3.0 - TIME * 0.12)).r - 0.5) * 0.006;
		float fall = 1.0 - smoothstep(0.004 + (0.1 - h) * 0.05, 0.01 + (0.1 - h) * 0.08, abs(side + wave));
		fall *= step(h, 0.1) * step(0.008, h);
		colour += vec3(1.7, 0.55, 0.05) * fall * volcano;
		colour += vec3(1.5, 0.45, 0.04) * exp(-(side * side * 1800.0 + (h - 0.102) * (h - 0.102) * 3000.0)) * volcano;
		float beam = exp(-side * side * 22000.0) * smoothstep(0.18, 0.2, h) * (1.0 - smoothstep(0.3, 0.75, h));
		colour += vec3(1.6, 0.5, 0.08) * beam * volcano;
		colour += vec3(0.5, 0.12, 0.03) * exp(-(side * side * 14.0 + h * h * 60.0)) * volcano;
	}
	if (moon > 0.01 && EYEDIR.z < 0.0) {
		vec2 away = vec2(atan(EYEDIR.x, -EYEDIR.z) - 0.27, EYEDIR.y - 0.13);
		float disc = 1.0 - smoothstep(0.046, 0.05, length(away));
		float face = 0.7 + texture(grain, away * 5.0).r * 0.5;
		colour += vec3(0.5, 0.05, 0.08) * exp(-dot(away, away) * 160.0) * moon;
		colour = mix(colour, vec3(1.25, 0.32, 0.36) * face, disc * moon);
	}
	vec3 violet = vec3(colour.r * 0.5, colour.g * 0.5, colour.r * 0.75 + colour.b);
	float red_moon = 1.0 - smoothstep(0.05, 0.09, length(vec2(atan(EYEDIR.x, -EYEDIR.z) - 0.27, EYEDIR.y - 0.13)));
	COLOR = mix(mix(colour, violet, magic * (1.0 - red_moon * moon)), colour.bgr, frozen);
}
