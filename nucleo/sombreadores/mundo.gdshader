shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
// Todo lo sólido: color por vértice, luz con envoltura, ambiente de cielo y suelo, viento y niebla.
#include "comun.gdshaderinc"

uniform vec3 ambiente_color;
uniform float ambiente;
uniform float pasos;
uniform float marca; // 1 = personaje o pista
uniform float brilla; // 1 = emite su propio color
uniform float mece; // cuánto lo mueve el viento
uniform float viento;

varying vec3 w;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (mece > 0.0) {
		float f = o.x * 0.35 + o.z * 0.2, k = (sin(t * 1.4 + f) + sin(t * 2.3 + f * 1.7) * 0.5) * mece * viento;
		w += vec3(-0.7 * k, 0.0, k) * max(0.0, w.y - o.y);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ROUGHNESS = 1.0;
	if ((CAMERA_VISIBLE_LAYERS & CAM_DATOS) != 0u) {
		ALBEDO = vec3(0.0);
		EMISSION = SALIDA_SRGB(datos(marca, -VERTEX.z));
	} else if ((CAMERA_VISIBLE_LAYERS & CAM_NORMAL) != 0u) {
		ALBEDO = vec3(0.0);
		EMISSION = SALIDA_SRGB(NORMAL * 0.5 + 0.5);
	} else {
		vec3 c = COLOR.rgb;
		ALBEDO = brilla > 0.5 ? vec3(0.0) : SALIDA(c);
		vec3 luz = brilla > 0.5 ? c : c * ambiente_color * ambiente * mix(0.45, 1.0, n.y * 0.5 + 0.5) / PI;
		if ((CAMERA_VISIBLE_LAYERS & CAM_REFLEJO) == 0u) {
			float f = cuanta_niebla(w, marca, SCREEN_UV * VIEWPORT_SIZE);
			vec3 a = halos(w) * mix(1.0, 0.3, marca);
			// El halo se suma encima de la niebla.
			if (f > 0.5) { FOG = vec4(niebla_color + a / f, f); }
			else { FOG = vec4(niebla_color, f); luz += a / (1.0 - f); }
		}
		EMISSION = SALIDA(luz);
	}
}

void light() {
	float k = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	k = pasos > 0.5 ? (70.0 + 185.0 * floor(min(k, 0.999) * pasos) / max(1.0, pasos - 1.0)) / 255.0 : (70.0 + 185.0 * k) / 255.0;
	// Con tope, para que una lámpara pegada no queme lo que alumbra; menos aún al personaje, que lleva la suya.
	DIFFUSE_LIGHT += k * min(ATTENUATION, mix(1.0, 0.3, marca * float(!LIGHT_IS_DIRECTIONAL))) * LIGHT_COLOR / PI;
}
