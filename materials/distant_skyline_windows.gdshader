shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 glass_base : source_color = vec3(0.018, 0.048, 0.085);
uniform vec3 warm_window : source_color = vec3(1.0, 0.43, 0.15);
uniform vec3 cool_window : source_color = vec3(1.0, 0.72, 0.38);
uniform vec2 window_grid = vec2(6.0, 18.0);
uniform float window_emission_energy : hint_range(0.0, 4.0) = 1.65;
uniform float window_fill : hint_range(0.0, 1.0) = 0.68;
uniform float glass_roughness : hint_range(0.05, 1.0) = 0.34;

void fragment() {
	vec2 grid_uv = UV * window_grid;
	vec2 cell_uv = fract(grid_uv);
	vec2 cell_id = floor(grid_uv);
	float random_value = fract(sin(dot(cell_id, vec2(127.1, 311.7))) * 43758.5453);
	float panel = step(0.13, cell_uv.x) * (1.0 - step(0.87, cell_uv.x))
		* step(0.12, cell_uv.y) * (1.0 - step(0.86, cell_uv.y));
	float lit_window = step(1.0 - window_fill + random_value * 0.12, random_value);
	float window_mask = panel * lit_window;
	float temperature = step(0.64, random_value);
	vec3 emitted_window = mix(warm_window, cool_window, temperature);
	vec3 glass_tint = glass_base * mix(vec3(0.78), max(COLOR.rgb, vec3(0.35)), 0.72);
	ALBEDO = mix(glass_tint, emitted_window * 0.72, window_mask * 0.78);
	ROUGHNESS = glass_roughness;
	METALLIC = 0.26;
	SPECULAR = 0.68;
	EMISSION = emitted_window * window_mask * window_emission_energy;
}