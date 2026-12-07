shader_type sky;

// Vibrant stylized twilight-cyberpunk NPR sky with glowing sunset horizon, crisp sun disc, and painted cloud bands.

uniform vec3 zenith_color : source_color = vec3(0.12, 0.18, 0.48);
uniform vec3 mid_sky_color : source_color = vec3(0.36, 0.24, 0.66);
uniform vec3 horizon_color : source_color = vec3(1.0, 0.42, 0.68);
uniform vec3 ground_color : source_color = vec3(0.10, 0.08, 0.22);
uniform vec3 sun_color : source_color = vec3(1.0, 0.88, 0.42);
uniform vec3 sun_dir = vec3(0.25, 0.22, -0.94);

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	vec3 col;
	if (y >= 0.0) {
		float mid_t = smoothstep(0.0, 0.26, y);
		float top_t = smoothstep(0.22, 0.82, y);
		col = mix(horizon_color, mid_sky_color, mid_t);
		col = mix(col, zenith_color, top_t);
	} else {
		col = mix(horizon_color * 0.65, ground_color, smoothstep(0.0, -0.35, y));
	}

	// Stylized sun disc + soft halo
	vec3 sdir = normalize(sun_dir);
	float sdot = max(dot(dir, sdir), 0.0);
	float halo = pow(sdot, 12.0) * 0.45;
	float disc = smoothstep(0.994, 0.9965, sdot);
	// Retro-stylized horizontal slice cutouts in lower sun disc
	float slice = step(0.22, fract(dir.y * 42.0)) + step(0.225, dir.y);
	col += sun_color * halo;
	col = mix(col, sun_color * 1.35, disc * clamp(slice, 0.0, 1.0));

	// Stylized banded high clouds
	if (y > 0.03) {
		vec2 cuv = dir.xz / (y + 0.18);
		float wave = sin(cuv.x * 1.6 + TIME * 0.03) * cos(cuv.y * 1.2 - TIME * 0.02);
		float cloud = smoothstep(0.32, 0.58, wave) * smoothstep(0.03, 0.22, y) * (1.0 - smoothstep(0.45, 0.85, y));
		vec3 cloud_col = mix(horizon_color * 1.15, vec3(0.55, 0.82, 1.0), smoothstep(0.1, 0.4, y));
		col = mix(col, cloud_col, cloud * 0.32);
	}

	COLOR = col;
}
