shader_type sky;

// Warm golden-coral anime-cyberpunk sunset sky matching Reference Board 2:
// Rich golden-amber horizon -> warm coral-pink mid-sky -> vibrant violet-indigo upper zenith,
// glowing low sunset sun + backlit stylized cityscape cloud bands.

uniform vec3 zenith_color : source_color = vec3(0.14, 0.12, 0.38);
uniform vec3 upper_mid_color : source_color = vec3(0.46, 0.20, 0.56);
uniform vec3 lower_mid_color : source_color = vec3(0.92, 0.38, 0.52);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.68, 0.32);
uniform vec3 ground_color : source_color = vec3(0.12, 0.08, 0.20);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.48);
uniform vec3 sun_dir = vec3(0.18, 0.14, -0.97);

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	vec3 col;
	if (y >= 0.0) {
		float t1 = smoothstep(0.0, 0.14, y);
		float t2 = smoothstep(0.12, 0.38, y);
		float t3 = smoothstep(0.34, 0.85, y);
		col = mix(horizon_color, lower_mid_color, t1);
		col = mix(col, upper_mid_color, t2);
		col = mix(col, zenith_color, t3);
	} else {
		col = mix(horizon_color * 0.72, ground_color, smoothstep(0.0, -0.28, y));
	}

	// Warm sunset glow bloom & crisp sun disc
	vec3 sdir = normalize(sun_dir);
	float sdot = max(dot(dir, sdir), 0.0);
	float wide_glow = pow(sdot, 5.0) * 0.36;
	float tight_halo = pow(sdot, 24.0) * 0.55;
	float sun_disc = smoothstep(0.9955, 0.998, sdot);
	col += sun_color * (wide_glow + tight_halo);
	col = mix(col, sun_color * 1.4, sun_disc);

	// Stylized backlit sunset cloud layers
	if (y > 0.015 && y < 0.55) {
		vec2 p = dir.xz / (y + 0.14);
		float n1 = sin(p.x * 1.35 + TIME * 0.025) * cos(p.y * 0.95 - TIME * 0.018);
		float n2 = sin(p.x * 2.7 - p.y * 1.8 + TIME * 0.04) * 0.5;
		float cloud = smoothstep(0.18, 0.56, n1 + n2 * 0.5);
		cloud *= smoothstep(0.015, 0.12, y) * (1.0 - smoothstep(0.32, 0.55, y));
		vec3 cloud_lit = mix(vec3(0.42, 0.18, 0.48), vec3(1.0, 0.64, 0.38), pow(sdot, 2.0));
		col = mix(col, cloud_lit, cloud * 0.46);
	}

	COLOR = col;
}
