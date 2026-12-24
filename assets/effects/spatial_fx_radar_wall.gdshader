// Rideau radar : limite de la zone surveillée. Son bord inférieur est la hauteur sûre.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float strength = 1.0;
uniform float columns = 90.0;
varying float height_n;
varying float around;
void vertex() {
	height_n = VERTEX.y + 0.5;
	around = UV.x;
}
void fragment() {
	float base = smoothstep(0.045, 0.0, height_n);
	float fade = (1.0 - height_n) * (1.0 - height_n);
	float column = step(0.86, fract(around * columns));
	float scan = smoothstep(0.9, 1.0, fract(height_n * 3.0 - TIME * 0.35));
	ALBEDO = tint.rgb * (1.0 + base * 0.5);
	ALPHA = clamp((fade * (0.13 + column * 0.2 + scan * 0.16) + base * 0.85) * strength, 0.0, 0.9);
}
