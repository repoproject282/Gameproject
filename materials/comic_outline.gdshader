shader_type spatial;
render_mode cull_front, unshaded, world_vertex_coords;

uniform vec4 outline_color : source_color = vec4(0.012, 0.018, 0.035, 1.0);
uniform float outline_width : hint_range(0.005, 0.12) = 0.035;

void vertex() {
	// Tuned: a thinner world-space shell keeps small armour and facial pieces from becoming over-inked.
	VERTEX += normalize(NORMAL) * outline_width * 0.72;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
