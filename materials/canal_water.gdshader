shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_water : source_color = vec4(0.004, 0.034, 0.090, 1.0);
uniform vec4 cyan_caustic : source_color = vec4(0.094, 0.878, 1.0, 1.0);
uniform float caustic_strength : hint_range(0.0, 3.0) = 1.65;
uniform float surface_roughness : hint_range(0.04, 1.0) = 0.22;

void fragment() {
	vec2 flow_uv = UV;
	float flow_time = TIME * 0.42;
	float wave_a = sin((flow_uv.x * 25.0 + flow_uv.y * 5.0) - flow_time);
	float wave_b = cos((flow_uv.y * 13.0 - flow_uv.x * 8.0) + flow_time * 0.68);
	float caustic = pow(max(0.0, 0.5 + 0.5 * wave_a * wave_b), 5.0);
	float long_ripple = pow(max(0.0, 0.5 + 0.5 * sin(flow_uv.y * 82.0 + TIME * 0.72 + sin(flow_uv.x * 18.0) * 2.0)), 8.0);
	float edge_fade = smoothstep(0.0, 0.055, min(flow_uv.x, 1.0 - flow_uv.x));
	vec3 water_base = deep_water.rgb * (0.90 + 0.10 * sin(flow_uv.y * 5.0 + TIME * 0.12));
	vec3 cyan_sheen = cyan_caustic.rgb * (caustic * 0.20 + long_ripple * 0.32) * edge_fade;
	ALBEDO = water_base + cyan_sheen * 0.26;
	ROUGHNESS = surface_roughness;
	METALLIC = 0.24;
	SPECULAR = 0.86;
	EMISSION = cyan_caustic.rgb * (caustic * 0.12 + long_ripple * 0.22) * caustic_strength;
}
