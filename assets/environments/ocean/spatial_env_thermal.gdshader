// Signature thermique stylisée des installations et navires. Mobile, aucune texture.
shader_type spatial;
render_mode unshaded;
group_uniforms signature;
uniform float heat : hint_range(0.0, 1.0) = 0.8;
group_uniforms;
void fragment() {
	float intensity = heat * (0.53 + 0.31 * abs(NORMAL.z) + 0.14 * max(NORMAL.y, 0.0));
	ALBEDO = mix(vec3(0.19, 0.025, 0.12), vec3(1.0, 0.19, 0.025), smoothstep(0.2, 0.7, intensity));
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.97, 0.68), smoothstep(0.68, 0.97, intensity));
}
