shader_type canvas_item;
render_mode unshaded;

// 柔和的斜向古铜鎏金流光与边缘高光着色器，用于高亮按钮、卡片与纹章。
uniform vec4 sheen_color : source_color = vec4(0.98, 0.86, 0.62, 1.0);
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.22;
uniform float sheen_speed : hint_range(0.0, 3.0) = 0.45;
uniform float sheen_width : hint_range(0.05, 0.8) = 0.26;
uniform float edge_glow : hint_range(0.0, 0.5) = 0.08;

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a <= 0.001) {
		COLOR = base;
	} else {
		float phase = fract(TIME * sheen_speed * 0.42);
		float sweep_pos = mix(-0.6, 1.6, phase);
		float diag = UV.x * 0.72 + UV.y * 0.28;
		float dist = abs(diag - sweep_pos);
		float band = smoothstep(sheen_width, 0.0, dist);
		band = pow(band, 1.8) * sheen_strength;

		float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float rim = smoothstep(0.14, 0.0, edge_dist) * edge_glow;

		vec3 lit = base.rgb + sheen_color.rgb * (band + rim) * base.a;
		COLOR = vec4(lit, base.a);
	}
}
