shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lámina que refleja la escena vista desde abajo, rota por ondas horizontales.
#include "comun.gdshaderinc"

uniform sampler2D reflejo_tex : filter_linear, repeat_disable;
uniform mat4 reflejo_mat;
uniform vec3 derecha;
uniform vec3 agua_color;
uniform vec3 destello;
uniform float reflejo;
uniform float ondas;
uniform float vista = 25.0;
uniform float tan_y = 0.577; // en perspectiva, tangente de medio campo

varying vec3 w;

void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & CAM_DATOS) != 0u) {
		ALBEDO = SALIDA_SRGB(datos(0.5, -VERTEX.z));
	} else if ((CAMERA_VISIBLE_LAYERS & CAM_NORMAL) != 0u) {
		ALBEDO = SALIDA_SRGB(NORMAL * 0.5 + 0.5);
	} else {
		vec2 q = vec2(dot(w, derecha), dot(w.xz, vec2(-derecha.z, derecha.x)));
		float a = ruido(vec2(q.x * 0.45 + t * 0.25, q.y * 2.6 - t * 0.5)), b = ruido(vec2(q.x * 0.9 - t * 0.3, q.y * 5.5 + t * 0.4));
		float o = (a - 0.5) * 0.7 + (b - 0.5) * 0.3;
		vec4 p = reflejo_mat * vec4(w, 1.0);
		vec2 uv = p.xy / p.w * 0.5 + 0.5;
		// Metros que se ven de alto: en perspectiva, a la distancia del punto.
		float visto = perspectiva > 0.5 ? 2.0 * tan_y * length(w - cam_pos) : vista;
		uv += vec2(o * 0.9, (b - 0.5) * 1.6) * ondas / visto;
		uv = clamp(uv, 0.002, 0.998);
		vec3 base = mix(agua_color, niebla_color, 0.15);
		vec3 c = mix(base, a_lineal(texture(reflejo_tex, vec2(uv.x, 1.0 - uv.y)).rgb), reflejo * (0.82 + o * 0.5));
		c += base * o * ondas * 0.5 + destello * smoothstep(0.74, 0.8, a * 0.55 + b * 0.45) * ondas * 0.35;
		c = mix(max(c, 0.0), niebla_color, cuanta_niebla_en(w, 0.0, SCREEN_UV * VIEWPORT_SIZE, (CAMERA_VISIBLE_LAYERS & CAM_RECUADRO) != 0u ? foco_recuadro : foco)) + halos(w);
		ALBEDO = SALIDA(c);
	}
}
