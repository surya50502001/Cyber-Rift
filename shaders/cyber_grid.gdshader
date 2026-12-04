shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.07, 0.09, 0.13, 1.0);
uniform vec4 minor_line_color : source_color = vec4(0.12, 0.24, 0.34, 1.0);
uniform vec4 major_line_color : source_color = vec4(0.0, 0.78, 0.95, 1.0);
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
	float minor = grid_line(world_pos.xz, minor_step, 1.1);
	float major = grid_line(world_pos.xz, major_step, 1.6);
	vec3 col = mix(base_color.rgb, minor_line_color.rgb, minor * 0.65);
	col = mix(col, major_line_color.rgb, major * 0.85);
	ALBEDO = col;
	EMISSION = major_line_color.rgb * major * 0.35;
	ROUGHNESS = 0.75;
	METALLIC = 0.2;
}

