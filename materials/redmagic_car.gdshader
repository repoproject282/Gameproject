shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Red Magic car material for Godot 4.8.
// Vertex colour masks (when enabled):
//   COLOR.r = obsidian trim mask (0 paint, 1 trim)
//   COLOR.g = emission mask (0 off, 1 glowing)

uniform vec4 crimson_paint : source_color = vec4(0.710, 0.071, 0.169, 1.0);
uniform vec4 obsidian_trim : source_color = vec4(0.063, 0.075, 0.106, 1.0);
uniform vec4 emission_red : source_color = vec4(1.0, 0.008, 0.048, 1.0);
uniform vec4 emission_core : source_color = vec4(1.0, 0.70, 0.78, 1.0);

uniform bool use_vertex_masks = false;
uniform float facet_variation_scale : hint_range(1.0, 100.0, 1.0) = 38.0;
uniform float facet_variation_strength : hint_range(0.0, 0.5) = 0.18;
uniform float paint_roughness : hint_range(0.04, 1.0) = 0.24;
uniform float trim_roughness : hint_range(0.04, 1.0) = 0.31;
uniform float paint_metallic : hint_range(0.0, 1.0) = 0.72;
uniform float trim_metallic : hint_range(0.0, 1.0) = 0.58;
uniform float paint_specular : hint_range(0.0, 1.0) = 0.65;

uniform float emission_strength : hint_range(0.0, 20.0) = 6.0;
uniform float pulse_period : hint_range(0.05, 10.0) = 2.0;
uniform float pulse_minimum : hint_range(0.0, 1.0) = 0.15;
uniform float emission_noise_scale : hint_range(1.0, 64.0) = 7.5;
uniform float emission_core_mix : hint_range(0.0, 1.0) = 0.28;

float hash_2d(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Small 2D cellular pattern: a mobile-friendly approximation of the
// Blender Voronoi paint variation. It avoids a costly 3D node graph.
float cellular_distance(vec2 uv, float scale) {
    vec2 p = uv * scale;
    vec2 cell = floor(p);
    vec2 local = fract(p);
    float nearest = 10.0;

    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 offset = vec2(float(x), float(y));
            vec2 feature = offset + vec2(
                hash_2d(cell + offset),
                hash_2d(cell + offset + vec2(19.19, 7.17))
            );
            nearest = min(nearest, length(feature - local));
        }
    }
    return nearest;
}

void fragment() {
    float trim_mask = use_vertex_masks ? clamp(COLOR.r, 0.0, 1.0) : 0.0;
    float glow_mask = use_vertex_masks ? clamp(COLOR.g, 0.0, 1.0) : 0.0;

    float facets = cellular_distance(UV, facet_variation_scale);
    float facet_darkening = 1.0 - facets * facet_variation_strength;
    vec3 varied_paint = crimson_paint.rgb * facet_darkening;
    vec3 body_colour = mix(varied_paint, obsidian_trim.rgb, trim_mask);

    ALBEDO = body_colour;
    METALLIC = mix(paint_metallic, trim_metallic, trim_mask);
    ROUGHNESS = mix(paint_roughness, trim_roughness, trim_mask);
    SPECULAR = paint_specular;

    float safe_period = max(pulse_period, 0.05);
    float pulse_wave = 0.5 + 0.5 * sin(TAU * TIME / safe_period);
    float pulse = mix(pulse_minimum, 1.0, pulse_wave);

    float noise_value = hash_2d(floor(UV * emission_noise_scale));
    vec3 glow_colour = mix(emission_red.rgb, emission_core.rgb,
        clamp(noise_value * emission_core_mix, 0.0, 1.0));

    EMISSION = glow_colour * emission_strength * pulse * glow_mask;
}
