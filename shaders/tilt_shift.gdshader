shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 3.0) = 1.1;
uniform float focus_center = 0.49;
uniform float focus_width = 0.27;

void fragment() {
    float distance_from_focus = abs(SCREEN_UV.y - focus_center);
    float blur = smoothstep(focus_width, 0.53, distance_from_focus) * strength;
    vec3 color = textureLod(screen_texture, SCREEN_UV, blur * 2.0).rgb;
    float vignette = smoothstep(0.3, 0.85, length((SCREEN_UV - vec2(0.5)) * vec2(1.0, 0.8)));
    COLOR = vec4(color * (1.0 - vignette * 0.12), 1.0);
}
