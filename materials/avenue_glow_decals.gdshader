shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 glow_color : source_color = vec4(1.0, 0.48, 0.18, 0.20);
uniform float glow_energy : hint_range(0.0, 2.0) = 0.62;

void fragment() {
	vec2 centred_uv = UV * 2.0 - vec2(1.0);
	float radial_falloff = 1.0 - smoothstep(0.12, 1.0, length(centred_uv));
	float edge_softness = pow(max(0.0, 1.0 - abs(centred_uv.x)), 2.4);
	float longitudinal_fade = smoothstep(0.0, 0.08, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
	float mask = max(radial_falloff, edge_softness * longitudinal_fade * 0.42);
	ALBEDO = glow_color.rgb * COLOR.rgb;
	ALPHA = glow_color.a * COLOR.a * mask * glow_energy;
}
