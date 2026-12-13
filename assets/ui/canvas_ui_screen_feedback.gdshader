// SKY DODGE — projet SKY DODGE (développement solo, assisté par Claude Code).
// Cible : Android bas/milieu de gamme, rendu Mobile (Vulkan). Budget : 1 quad plein écran,
// 0 texture, ~25 ALU par pixel, dessiné SEULEMENT quand un effet est actif (voir ScreenFeedback).
// Variantes : aucune (pas de mot-clé).
shader_type canvas_item;
render_mode blend_mix;

// Retours plein écran peu coûteux : liseré rouge (dégâts / avion endommagé) et traits de
// vitesse sur les bords (boost). Le centre reste toujours transparent : les menaces
// ne sont jamais masquées. Aucune texture, aucune lecture de l'écran.
group_uniforms feedback;
uniform float damage : hint_range(0.0, 1.0) = 0.0;  // intensité du liseré rouge
uniform float speed : hint_range(0.0, 1.0) = 0.0;   // intensité des traits de vitesse (boost)
uniform vec3 damage_color : source_color = vec3(0.95, 0.1, 0.05);
group_uniforms;

const float ASPECT = 1.78;          // 16:9 ; corrige l'ovale en paysage
const float SECTORS = 48.0;         // nombre de traits radiaux possibles
const float STREAK_THRESHOLD = 0.55; // part des secteurs qui portent un trait
const float EDGE_START = 0.95;      // rayon où le liseré commence (le centre reste libre)
const float EDGE_END = 1.9;

float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= ASPECT;
	float r = length(p);
	float edge = smoothstep(EDGE_START, EDGE_END, r);
	float a = damage * edge * 0.75;
	vec3 col = damage_color;
	// traits radiaux : 48 secteurs, longueur pseudo-aléatoire qui défile
	float ang = atan(p.y, p.x);
	float sector = floor((ang + 3.14159) / 6.28318 * SECTORS);
	float h = hash(sector + floor(TIME * 14.0 + sector));
	float streak = step(STREAK_THRESHOLD, h) * smoothstep(1.15 + 0.3 * h, EDGE_END, r);
	float sa = speed * streak * 0.55;
	col = mix(col, vec3(1.0), clamp(sa / max(a + sa, 0.001), 0.0, 1.0));
	COLOR = vec4(col, clamp(a + sa, 0.0, 0.85));
}
