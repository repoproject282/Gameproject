shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color = vec4(0.72, 0.76, 0.82, 1.0);
uniform sampler2D albedo_texture : source_color, repeat_enable;
uniform sampler2D normal_texture : hint_normal, repeat_enable;
uniform sampler2D orm_texture : hint_default_white, repeat_enable;
uniform bool use_albedo_texture = false;
uniform bool use_normal_texture = false;
uniform bool use_orm_texture = false;
uniform vec2 texture_scale = vec2(1.0, 1.0);
uniform float paint_wash : hint_range(0.0, 0.5) = 0.12;
uniform float ink_hatch_strength : hint_range(0.0, 0.25) = 0.055;
uniform float ink_hatch_scale : hint_range(8.0, 160.0) = 64.0;
uniform float surface_grain : hint_range(0.0, 0.12) = 0.025;
uniform float roughness : hint_range(0.0, 1.0) = 0.82;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform vec2 detail_fade_distance = vec2(28.0, 118.0);

void fragment() {
	vec2 uv = UV * texture_scale;
	float fade_end = max(detail_fade_distance.y, detail_fade_distance.x + 1.0);
	float detail_fade = 1.0 - smoothstep(detail_fade_distance.x, fade_end, length(VERTEX));
	float distance_detail_weight = mix(0.30, 1.0, detail_fade);
	vec3 painted = use_albedo_texture ? texture(albedo_texture, uv).rgb : vec3(1.0);
	vec3 colour = painted * base_tint.rgb;
	float broad_wash = sin(uv.x * 7.0 + sin(uv.y * 4.0)) * sin(uv.y * 5.0);
	colour *= 1.0 + broad_wash * paint_wash;
	vec2 hatch_uv = uv * ink_hatch_scale;
	float hatch_a = step(0.52, fract((hatch_uv.x + hatch_uv.y) * 0.5));
	float hatch_b = step(0.52, fract((hatch_uv.x - hatch_uv.y) * 0.5));
	float hatch = min(hatch_a, hatch_b);
	float hatch_aa = max(fwidth(hatch_uv.x + hatch_uv.y), 0.015);
	float ink = smoothstep(0.0, hatch_aa, hatch) * ink_hatch_strength * detail_fade;
	float grain_seed = fract(sin(dot(floor(uv * 180.0), vec2(127.1, 311.7))) * 43758.5453);
	float grain = (grain_seed - 0.5) * surface_grain * distance_detail_weight;
	ALBEDO = max(colour * (1.0 - ink) + grain, vec3(0.0));
	if (use_normal_texture) {
		NORMAL_MAP = texture(normal_texture, uv).rgb;
		NORMAL_MAP_DEPTH = 0.7 * mix(0.55, 1.0, detail_fade);
	}
	if (use_orm_texture) {
		vec3 orm = texture(orm_texture, uv).rgb;
		AO = orm.r;
		ROUGHNESS = clamp(orm.g * roughness, 0.04, 1.0);
		METALLIC = clamp(orm.b * metallic, 0.0, 1.0);
	} else {
		AO = 1.0;
		ROUGHNESS = roughness;
		METALLIC = metallic;
	}
}
