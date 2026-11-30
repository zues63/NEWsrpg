shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float enabled = 0.0;
uniform float scanline = 0.16;
uniform float curvature = 0.06;
uniform float vignette = 0.25;
uniform float aberration = 0.001;
uniform float mask_strength = 0.08;
uniform float flicker = 0.02;
uniform float noise = 0.02;
uniform float gamma = 1.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = uv * 2.0 - 1.0;
	uv = (p * (1.0 + curvature * enabled * dot(p,p)) + 1.0) * 0.5;
	vec3 col = texture(screen_tex, uv).rgb;
	if(enabled > 0.5) {
		col.r = texture(screen_tex, uv + vec2(aberration,0.0)).r;
		col.b = texture(screen_tex, uv - vec2(aberration,0.0)).b;
		col *= 1.0 - scanline * (0.5 + 0.5 * sin(uv.y / SCREEN_PIXEL_SIZE.y * 3.14159265));
		float stripe = mod(floor(uv.x / SCREEN_PIXEL_SIZE.x),3.0);
		vec3 phosphor = vec3(stripe==0.0?1.0:0.65,stripe==1.0?1.0:0.65,stripe==2.0?1.0:0.65);
		col *= mix(vec3(1.0),phosphor,mask_strength);
		col *= 1.0 - vignette * smoothstep(0.2,1.4,length(p));
		col *= 1.0 - flicker * (0.5+0.5*sin(TIME*48.0));
		col += (fract(sin(dot(uv+TIME,vec2(12.9898,78.233)))*43758.5453)-0.5)*noise;
		if(any(lessThan(uv,vec2(0.0))) || any(greaterThan(uv,vec2(1.0)))) col=vec3(0.0);
	}
	COLOR=vec4(pow(max(col,vec3(0.0)),vec3(1.0/max(gamma,0.1))),1.0);
}
