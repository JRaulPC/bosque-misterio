shader_type canvas_item;
// Contorno oscuro en las siluetas y claro en los cantos, antes de las pinceladas.
// La niebla ya está puesta: se aparta, se traza sobre el color de debajo y se devuelve.
#include "comun.gdshaderinc"

uniform sampler2D escena : filter_nearest, repeat_disable;
uniform sampler2D tex_datos : filter_nearest, repeat_disable;
uniform sampler2D normales : filter_nearest, repeat_disable;
uniform vec2 res = vec2(1.0);
uniform float contorno;
uniform float arista;
uniform vec3 ojo;
uniform vec3 derecha;
uniform vec3 arriba;
uniform float metros = 0.05; // por píxel; en perspectiva, radianes (tangente) por píxel

const float UMBRAL = 0.5;

// En perspectiva un píxel abarca más metros cuanto más lejos: el salto de profundidad que cuenta como borde crece con ella.
float umbral(float d) { return perspectiva > 0.5 ? UMBRAL * max(1.0, d * d / 64.0) : UMBRAL; }

float hondo(vec2 p) {
	vec3 v = textureLod(tex_datos, (p + 0.5) / res, 0.0).rgb;
	float z = (v.g + v.b / 255.0) * 200.0;
	return z > 0.0 ? z : 200.0;
}
vec3 normal(vec2 p) { return textureLod(normales, (p + 0.5) / res, 0.0).rgb * 2.0 - 1.0; }

void fragment() {
	vec2 p = floor(UV * res);
	vec3 c = textureLod(escena, (p + 0.5) / res, 0.0).rgb;
	float d = hondo(p);
	if (contorno + arista > 0.0 && d < 199.0) {
		vec3 n = normal(p);
		float fuera = 0.0, canto = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0);
			float dv = hondo(p + o), dd = dv - d, um = umbral(min(d, dv));
			vec3 dn = n - normal(p + o);
			fuera = max(fuera, smoothstep(um, um * 1.6, dd));
			canto = max(canto, step(abs(dd), um * 0.7) * smoothstep(0.25, 0.6, length(dn)) * step(0.01, dot(dn, vec3(0.4, 1.0, 0.3))));
		}
		float k = (1.0 - contorno * fuera) * (1.0 + arista * canto * (1.0 - fuera) * 1.6);
		vec2 q = (p + 0.5 - res * 0.5) * metros;
		vec3 w = perspectiva > 0.5 ? ojo + (derecha * q.x - arriba * q.y + mira) * d : ojo + derecha * q.x - arriba * q.y + mira * d;
		float marca = step(0.75, textureLod(tex_datos, (p + 0.5) / res, 0.0).r);
		float f = cuanta_niebla(w, marca, p);
		vec3 a = a_lineal(c);
		vec3 debajo = clamp(a - niebla_color * f - halos(w) * mix(1.0, 0.3, marca), 0.0, 1.0);
		c = a_srgb(clamp(a + debajo * (k - 1.0), 0.0, 1.0));
	}
	COLOR = vec4(c, 1.0);
}
