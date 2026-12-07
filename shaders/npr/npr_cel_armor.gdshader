shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// Semi-realistic stylized NPR shader for cyborg armor, clothing, and sculpted props.
// Produces crisp stepped cel-shading with tinted shadows, stylized specular band, and Fresnel rim.

uniform vec4 albedo_color : source_color = vec4(0.18, 0.24, 0.38, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.12, 0.08, 0.26, 1.0);
uniform vec4 rim_color : source_color = vec4(0.15, 0.92, 1.0, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 8.0) = 0.0;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.35;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.35;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.65;
uniform float cel_softness : hint_range(0.01, 0.25) = 0.06;
uniform float panel_scale : hint_range(0.0, 20.0) = 6.0;
uniform float panel_strength : hint_range(0.0, 0.35) = 0.08;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// Subtle stylized seam/panel micro-shading so curved surfaces feel crafted, not flat plastic
	float seam_x = abs(fract(local_pos.x * panel_scale) - 0.5);
	float seam_y = abs(fract(local_pos.y * panel_scale) - 0.5);
	float seam = smoothstep(0.46, 0.49, max(seam_x, seam_y));
	vec3 base_col = mix(albedo_color.rgb, albedo_color.rgb * 0.72, seam * panel_strength);

	ALBEDO = base_col;
	METALLIC = metallic_val;
	ROUGHNESS = roughness_val;

	// View-dependent Fresnel rim light (gives strong Subway Surfers / Hi-Fi Rush silhouette pop)
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	EMISSION = emission_color.rgb * (emission_strength * 0.55) + rim_color.rgb * fresnel * (rim_strength * 0.42);
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	// 3-band stylized toon ramp: rich shadow -> saturated midtone -> crisp highlight (no blowout!)
	float band1 = smoothstep(-0.08 - cel_softness, -0.08 + cel_softness, ndotl);
	float band2 = smoothstep(0.42 - cel_softness, 0.42 + cel_softness, ndotl);
	float lit_factor = mix(0.24, 0.62, band1);
	lit_factor = mix(lit_factor, 0.88, band2);

	vec3 shaded_tint = mix(shadow_tint.rgb, vec3(1.0), band1);
	DIFFUSE_LIGHT += ALBEDO * shaded_tint * LIGHT_COLOR * ATTENUATION * lit_factor * 0.78;

	// Crisp stylized specular highlight band
	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndoth = max(dot(NORMAL, half_vec), 0.0);
	float spec_thresh = mix(0.96, 0.78, 1.0 - roughness_val);
	float spec_band = smoothstep(spec_thresh - 0.03, spec_thresh + 0.03, ndoth);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_band * mix(0.25, 0.85, metallic_val) * band1;
}

