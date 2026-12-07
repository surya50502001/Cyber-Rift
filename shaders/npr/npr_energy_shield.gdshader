shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

// Translucent hexagonal energy shield dome with Fresnel rim and animated impact ripple ring.

uniform vec4 shield_color : source_color = vec4(0.12, 0.88, 1.0, 1.0);
uniform vec4 hit_flash_color : source_color = vec4(1.0, 0.92, 0.45, 1.0);
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hex_scale : hint_range(4.0, 32.0) = 14.0;

varying vec3 v_local;

void vertex() {
	v_local = VERTEX;
}

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndotv, 0.0, 1.0), 2.2);

	// Procedural hex-comb lattice pattern
	vec2 p = vec2(atan(v_local.x, v_local.z) * 2.2, v_local.y * 2.4) * hex_scale * 0.25;
	float gx = abs(fract(p.x) - 0.5);
	float gy = abs(fract(p.y + floor(p.x) * 0.5) - 0.5);
	float hex_edge = smoothstep(0.38, 0.48, max(gx, gy));

	float scan = 0.75 + 0.25 * sin(v_local.y * 12.0 - TIME * 6.0);
	float ripple = sin(v_local.y * 20.0 - TIME * 18.0) * 0.5 + 0.5;

	vec3 col = mix(shield_color.rgb, hit_flash_color.rgb, hit_flash * (0.5 + 0.5 * ripple));
	float intensity = (fresnel * 1.45 + hex_edge * 0.38) * scan + hit_flash * 0.85;

	ALBEDO = col * intensity * 1.5;
	ALPHA = clamp(fresnel * 0.72 + hex_edge * 0.22 + hit_flash * 0.45, 0.05, 0.92);
}

