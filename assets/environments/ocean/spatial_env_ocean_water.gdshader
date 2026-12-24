// SKY DODGE — eau océan stylisée (projet solo, assisté par Claude Code).
// Cible : Android bas/milieu de gamme, rendu Mobile. Budget : 3 lectures de bruit, non éclairé,
// ~30 ALU (dont la rotation de la direction du vent),
// sans transparence ni lecture d'écran. Variantes : aucune.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
// Océan low-poly peu coûteux : 2 lectures de bruit défilantes, aucune réflexion réelle.
// Couleur = profondeur (grandes taches) + vaguelettes à bandes + reflet de soleil simplifié.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 deep_color : source_color = vec3(0.05, 0.28, 0.55);
uniform vec3 shallow_color : source_color = vec3(0.12, 0.62, 0.78);
uniform vec3 foam_color : source_color = vec3(0.92, 0.98, 1.0);
uniform vec3 sky_color : source_color = vec3(0.7, 0.82, 0.92);
uniform float scale_large = 0.0012;
uniform float scale_small = 0.012;
uniform float speed = 0.6;
uniform float glint_strength = 0.35;
uniform vec3 sun_dir = vec3(0.0, 0.7, 0.7);
group_uniforms wind;
// Direction du vent dans le plan (x, z), réglée depuis WindProfile : les vaguelettes
// et l'écume des crêtes défilent dans ce sens.
uniform vec2 wind_dir = vec2(0.0, -1.0);
// Force du vent 0–1 : accélère le défilement et blanchit davantage les crêtes.
uniform float wind_strength : hint_range(0.0, 1.0) = 0.35;
group_uniforms;

// Écart (radians) entre les deux couches de vaguelettes : croisées, pas parallèles.
const float CROSS_ANGLE = 0.6;
// Gain de vitesse de défilement à vent maximal.
const float WIND_SPEED_GAIN = 2.0;

varying vec3 world_pos;
varying vec4 wave_uv;
varying vec3 reflection_dir;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Transformations affines identiques sur les sommets du plan.
	// Les deux couches défilent sous le vent, légèrement croisées.
	vec2 dir_a = normalize(wind_dir);
	vec2 dir_b = vec2(dir_a.x * cos(CROSS_ANGLE) - dir_a.y * sin(CROSS_ANGLE),
		dir_a.x * sin(CROSS_ANGLE) + dir_a.y * cos(CROSS_ANGLE));
	float flow = TIME * speed * (1.0 + WIND_SPEED_GAIN * wind_strength);
	wave_uv.xy = world_pos.xz * scale_small - dir_a * flow * 0.02;
	wave_uv.zw = world_pos.xz * scale_small * 1.7 - dir_b * flow * 0.03;
	reflection_dir = reflect(-normalize(sun_dir), vec3(0.0, 1.0, 0.0));
}

void fragment() {
	float depth_n = texture(noise_tex, world_pos.xz * scale_large).r;
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.35, 0.7, depth_n));
	float w1 = texture(noise_tex, wave_uv.xy).r;
	float w2 = texture(noise_tex, wave_uv.zw).r;
	float ripple = w1 * 0.5 + w2 * 0.5;
	// bandes stylisées : crêtes claires quantifiées
	float crest = smoothstep(0.70, 0.74, ripple);
	col = mix(col, col * 1.25 + vec3(0.04), step(0.5, ripple) * 0.35);
	col = mix(col, foam_color, crest * (0.25 + 0.3 * wind_strength));
	// reflet de soleil : scintillement là où la crête face au soleil
	vec3 view_delta = CAMERA_POSITION_WORLD - world_pos;
	float d = length(view_delta);
	float glint = pow(max(dot(reflection_dir, view_delta / max(d, 0.001)), 0.0), 24.0);
	col += vec3(1.0, 0.95, 0.8) * glint * glint_strength * (0.5 + ripple);
	// voile d'horizon : se fond dans le ciel avec la distance (complète le brouillard)
	col = mix(col, sky_color, smoothstep(900.0, 2600.0, d) * 0.6);
	ALBEDO = col;
}
