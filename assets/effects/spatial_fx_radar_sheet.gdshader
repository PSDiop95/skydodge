// Nappe radar : lignes au plafond de détection. L'intensité est portée par les sommets
// et seules les parties visibles ont de la géométrie : très peu de pixels transparents.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float strength = 1.0;
uniform float sweep_speed = 0.9;
void vertex() {
	// UV.x = 1 : secteur de balayage, tourné autour du centre.
	float a = -TIME * sweep_speed * UV.x;
	VERTEX.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xz;
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = COLOR.a * strength;
}
