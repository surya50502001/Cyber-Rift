shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.03, 0.04, 0.08, 1.0);
uniform vec4 cyan_line_color : source_color = vec4(0.0, 0.9, 1.0, 1.0);
uniform vec4 magenta_line_color : source_color = vec4(0.95, 0.2, 0.85, 1.0);
uniform float minor_step : hint_range(0.5, 10.0) = 2.0;
uniform float major_step : hint_range(2.0, 40.0) = 10.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid_line(vec2 coord, float step_size, float width) {
	vec2 p = coord / step_size;
	vec2 grid = abs(fract(p - 0.5) - 0.5) / (fwidth(p) + 0.0001);
	float line = min(grid.x, grid.y);
	return 1.0 - min(line / width, 1.0);
}

void fragment() {
	float minor = grid_line(world_pos.xz, minor_step, 1.15);
	float major = grid_line(world_pos.xz, major_step, 1.85);
	float band = step(0.5, fract(world_pos.z / (major_step * 2.0)));
	vec3 major_col = mix(cyan_line_color.rgb, magenta_line_color.rgb, band);
	vec3 col = mix(base_color.rgb, cyan_line_color.rgb * 0.35, minor * 0.55);
	col = mix(col, major_col, major * 0.9);
	ALBEDO = col;
	EMISSION = major_col * major * 0.95 + cyan_line_color.rgb * minor * 0.15;
	ROUGHNESS = mix(0.18, 0.08, major);
	METALLIC = 0.55;
	SPECULAR = 0.85;
}
