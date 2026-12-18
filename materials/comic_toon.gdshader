shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 base_color : source_color = vec4(0.12, 0.32, 0.82, 1.0);
uniform vec4 rim_color : source_color = vec4(0.20, 0.62, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;
uniform float texture_strength : hint_range(0.0, 1.0) = 1.0;
uniform bool use_vertex_color = false;
uniform float comic_dot_strength : hint_range(0.0, 0.28) = 0.12;
uniform float comic_dot_scale : hint_range(8.0, 128.0) = 54.0;
uniform float comic_dot_angle : hint_range(-3.14159, 3.14159) = 0.785398;
uniform float comic_hatch_strength : hint_range(0.0, 0.24) = 0.075;
uniform float comic_hatch_scale : hint_range(8.0, 96.0) = 42.0;
uniform float comic_grain_strength : hint_range(0.0, 0.08) = 0.018;
uniform float comic_shadow_threshold : hint_range(0.0, 1.0) = 0.34;
uniform float comic_shadow_softness : hint_range(0.05, 0.8) = 0.38;
uniform float rim_power : hint_range(0.5, 8.0) = 2.8;
uniform float damage_blend : hint_range(0.0, 1.0) = 0.0;
uniform float material_roughness : hint_range(0.04, 1.0) = 0.68;
uniform float material_metallic : hint_range(0.0, 1.0) = 0.08;
uniform float material_specular : hint_range(0.0, 1.0) = 0.42;
uniform bool use_albedo_texture = false;
uniform bool use_normal_texture = false;
uniform bool use_roughness_texture = false;
uniform bool use_metallic_texture = false;
uniform sampler2D albedo_texture : source_color, repeat_enable;
uniform sampler2D normal_texture : hint_normal, repeat_enable;
uniform sampler2D roughness_texture : repeat_enable;
uniform sampler2D metallic_texture : repeat_enable;
uniform vec2 texture_scale = vec2(1.0, 1.0);
uniform vec2 detail_fade_distance = vec2(24.0, 112.0);

void fragment() {
	vec2 tiled_uv = UV * texture_scale;
	float fade_end = max(detail_fade_distance.y, detail_fade_distance.x + 1.0);
	float detail_fade = 1.0 - smoothstep(detail_fade_distance.x, fade_end, length(VERTEX));
	float distance_detail_weight = mix(0.30, 1.0, detail_fade);
	vec3 sampled_texel = use_albedo_texture ? texture(albedo_texture, tiled_uv).rgb : vec3(1.0);
	vec3 texel = mix(vec3(1.0), sampled_texel, texture_strength);
	vec3 vertex_tint = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 material_tint = base_color.rgb * texel * vertex_tint;
	float material_luminance = dot(material_tint, vec3(0.2126, 0.7152, 0.0722));
	float shadow_tone = 1.0 - smoothstep(comic_shadow_threshold, comic_shadow_threshold + comic_shadow_softness, material_luminance);

	float dot_sine = sin(comic_dot_angle);
	float dot_cosine = cos(comic_dot_angle);
	vec2 rotated_dot_uv = vec2(
		dot_cosine * tiled_uv.x - dot_sine * tiled_uv.y,
		dot_sine * tiled_uv.x + dot_cosine * tiled_uv.y
	) * comic_dot_scale;
	vec2 dot_cell = fract(rotated_dot_uv) - vec2(0.5);
	float dot_distance = length(dot_cell);
	float dot_edge = max(fwidth(dot_distance), 0.008);
	float dot_mask = 1.0 - smoothstep(0.22 - dot_edge, 0.22 + dot_edge, dot_distance);
	float dot_tone = 1.0 - dot_mask * comic_dot_strength * shadow_tone * detail_fade;

	vec2 hatch_uv = tiled_uv * comic_hatch_scale;
	float hatch_edge = max(fwidth(hatch_uv.x), 0.006);
	float hatch_phase_a = abs(fract((hatch_uv.x + hatch_uv.y) * 0.7071) - 0.5);
	float hatch_phase_b = abs(fract((hatch_uv.x - hatch_uv.y) * 0.7071) - 0.5);
	float hatch_line_a = 1.0 - smoothstep(0.025, 0.025 + hatch_edge, hatch_phase_a);
	float hatch_line_b = 1.0 - smoothstep(0.025, 0.025 + hatch_edge, hatch_phase_b);
	float hatch_mask = max(hatch_line_a, hatch_line_b);
	float hatch_tone = 1.0 - hatch_mask * comic_hatch_strength * shadow_tone * detail_fade;

	float grain_hash = fract(sin(dot(floor(tiled_uv * 96.0), vec2(12.9898, 78.233))) * 43758.5453);
	float grain_value = (grain_hash - 0.5) * comic_grain_strength * distance_detail_weight;
	vec3 suit_color = clamp(material_tint * dot_tone * hatch_tone + vec3(grain_value), vec3(0.0), vec3(1.0));

	float damage = clamp(damage_blend, 0.0, 1.0);
	float scuff_pattern = step(0.84, fract(sin(dot(floor(UV * 42.0), vec2(31.7, 17.3))) * 15731.743));
	ALBEDO = mix(suit_color, suit_color * vec3(0.58, 0.40, 0.34), damage * 0.34);
	ALBEDO = mix(ALBEDO, vec3(0.09, 0.022, 0.016), scuff_pattern * damage * 0.42);

	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, tiled_uv).rgb;
		NORMAL_MAP_DEPTH = 0.42 * mix(0.55, 1.0, detail_fade);
	}
	float pbr_roughness = use_roughness_texture ? texture(roughness_texture, tiled_uv).r : material_roughness;
	float pbr_metallic = use_metallic_texture ? texture(metallic_texture, tiled_uv).r : material_metallic;
	ROUGHNESS = clamp(pbr_roughness, 0.04, 1.0);
	METALLIC = clamp(pbr_metallic, 0.0, 1.0);
	SPECULAR = clamp(material_specular, 0.0, 1.0);

	float view_facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - view_facing, rim_power);
	EMISSION = rim_color.rgb * rim * rim_strength + vec3(0.22, 0.028, 0.012) * scuff_pattern * damage * 0.16;
}
