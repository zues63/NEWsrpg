shader_type spatial;
render_mode cull_disabled;

uniform vec4 deep_color : source_color = vec4(0.035, 0.16, 0.22, 1.0);
uniform vec4 crest_color : source_color = vec4(0.28, 0.60, 0.62, 1.0);
uniform float water_time = 0.0;
uniform float ripple_scale = 8.0;
varying vec3 world_position;

void vertex() {
    world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
    vec2 p = world_position.xz;
    float a = sin(p.x * ripple_scale + p.y * 3.1 + water_time * 1.4);
    float b = sin(p.y * 12.0 - p.x * 2.0 - water_time * 0.9);
    float c = sin(p.x * 3.0 + p.y * 4.0 + water_time * 0.5);
    float crest = smoothstep(0.68, 0.98, a * b * 0.5 + 0.5);
    ALBEDO = mix(deep_color.rgb, crest_color.rgb, crest * 0.48 + c * 0.05);
    NORMAL_MAP = vec3(0.5 + a * 0.12, 0.5 + b * 0.08, 1.0);
    NORMAL_MAP_DEPTH = 0.8;
    ROUGHNESS = 0.16 + (1.0 - crest) * 0.09;
    METALLIC = 0.42;
    SPECULAR = 0.85;
    EMISSION = crest_color.rgb * crest * 0.07;
}
