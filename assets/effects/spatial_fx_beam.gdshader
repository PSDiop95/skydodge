// Faisceau conique ou colonne de lumière : plein à la source, nul au bout, bords fondus.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float strength = 0.4;
varying float along;
void vertex() {
	along = VERTEX.y + 0.5;
}
void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = tint.rgb * strength * along * along * facing;
}
