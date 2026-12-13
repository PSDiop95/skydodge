// SKY DODGE — projet SKY DODGE (développement solo, assisté par Claude Code).
// Cible : Android bas/milieu de gamme, rendu Mobile (Vulkan). Budget : 1 quad plein écran,
// 0 texture, ~6 ALU par pixel. Dessiné seulement pendant un flash d'impact ou tant que
// l'avion est endommagé (voir ScreenFeedback).
// Variantes : aucune (pas de mot-clé).
// Séparé de canvas_ui_screen_feedback (traits de vitesse) : la version commune calculait
// atan + hash sur tout l'écran pendant tout l'état « endommagé » ; mesuré sur SM-A235F,
// les fins de partie tombaient vers 40 fps.
shader_type canvas_item;
render_mode blend_mix;

// Liseré rouge sur les bords ; le centre reste transparent (les menaces restent visibles).
group_uniforms feedback;
uniform float damage : hint_range(0.0, 1.0) = 0.0;  // intensité du liseré
uniform vec3 damage_color : source_color = vec3(0.95, 0.1, 0.05);
group_uniforms;

const float ASPECT = 1.78;      // 16:9 ; corrige l'ovale en paysage
const float EDGE_START = 0.95;  // rayon où le liseré commence
const float EDGE_END = 1.9;
const float MAX_ALPHA = 0.75;

void fragment() {
	mediump vec2 p = UV * 2.0 - 1.0;
	p.x *= ASPECT;
	mediump float edge = smoothstep(EDGE_START, EDGE_END, length(p));
	COLOR = vec4(damage_color, damage * edge * MAX_ALPHA);
}
