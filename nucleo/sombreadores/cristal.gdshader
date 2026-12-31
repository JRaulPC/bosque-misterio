shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// Cristal de los objetos (material «cristal» del modelo): deja ver lo de detrás. Se dibuja solo en la imagen: no cuenta para contornos, profundidad ni pinceladas.
// Repite `vidrio` de taller/pixel.js: un cambio va en los dos.
#include "comun.gdshaderinc"

varying vec3 w;

void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & (CAM_DATOS | CAM_NORMAL)) != 0u) { discard; }
	vec3 n = normalize(NORMAL), ojo = normalize(VIEW);
	float f = pow(1.0 - abs(dot(n, ojo)), 2.5); // más opaco en el borde del tubo
	float destello = pow(max(dot(reflect(-normalize(vec3(0.4, 0.6, 0.7)), n), ojo), 0.0), 18.0);
	vec3 c = mix(COLOR.rgb * 0.9, vec3(1.0), f * 0.5 + destello * 0.8);
	if ((CAMERA_VISIBLE_LAYERS & CAM_REFLEJO) == 0u) {
		float niebla_aqui = cuanta_niebla_en(w, 0.0, SCREEN_UV * VIEWPORT_SIZE, (CAMERA_VISIBLE_LAYERS & CAM_RECUADRO) != 0u ? foco_recuadro : foco);
		c = mix(c, niebla_color, niebla_aqui);
	}
	ALBEDO = SALIDA(c);
	ALPHA = clamp(0.2 + 0.45 * f + destello * 0.6, 0.0, 0.9);
}
