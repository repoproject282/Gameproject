shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 glass_base : source_color = vec3(0.018, 0.038, 0.082);
uniform vec3 warm_window : source_color = vec3(1.0, 0.72, 0.42); // #FFB86B
uniform vec3 cool_window : source_color = vec3(0.18, 0.52, 0.82);
uniform vec2 window_grid = vec2(6.0, 18.0);
uniform float window_emission_energy : hint_range(0.0, 4.0) = 1.82;
uniform float window_fill : hint_range(0.0, 1.0) = 0.48;
uniform float glass_roughness : hint_range(0.05, 1.0) = 0.30;
uniform float vertical_variation : hint_range(0.0, 0.4) = 0.16;

float hash21(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 grid_uv = UV * window_grid;
	vec2 cell_uv = fract(grid_uv);
	vec2 cell_id = floor(grid_uv);
	vec2 instance_seed = COLOR.rg * vec2(31.0, 47.0);
	float room_random = hash21(cell_id + instance_seed);
	vec2 cluster_id = floor(cell_id / vec2(3.0, 4.0));
	float cluster_random = hash21(cluster_id + instance_seed * 0.37);
	float cluster_occupancy = step(0.38, cluster_random) * window_fill;
	float lit_window = step(1.0 - cluster_occupancy, room_random);
	float panel = step(0.12, cell_uv.x) * (1.0 - step(0.88, cell_uv.x))
		* step(0.10, cell_uv.y) * (1.0 - step(0.90, cell_uv.y));
	float temperature = step(0.82, hash21(cell_id + instance_seed + vec2(19.0, 7.0)));
	vec3 emitted_window = mix(warm_window, cool_window, temperature);
	float floor_variation = 1.0 - vertical_variation * (0.5 + 0.5 * sin(UV.y * 31.0 + COLOR.b * 5.0));
	float mullion_variation = 0.94 + 0.06 * sin(UV.x * 19.0 + COLOR.r * 8.0);
	vec3 glass_tint = glass_base * mix(vec3(0.78), max(COLOR.rgb, vec3(0.28)), 0.38);
	ALBEDO = glass_tint * floor_variation * mullion_variation;
	ALBEDO = mix(ALBEDO, emitted_window * 0.58, panel * lit_window * 0.82);
	ROUGHNESS = glass_roughness;
	METALLIC = 0.28;
	SPECULAR = 0.72;
	EMISSION = emitted_window * panel * lit_window * window_emission_energy * floor_variation;
}
