shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Una capa de pinceladas. Cada ejemplar es un rectángulo que toma el color de la escena en su centro.
// Su sitio y su azar dependen de la celda del mundo, así que al mover la cámara viajan con el paisaje.
// Aquí los píxeles se cuentan desde arriba a la izquierda.
#include "color.gdshaderinc"

uniform sampler2D escena : filter_nearest, repeat_disable;
uniform sampler2D datos : filter_nearest, repeat_disable;
uniform vec2 res;
uniform vec2 origen;
uniform vec2 base;
uniform float celda = 1.0;
uniform float ancho = 1.0;
uniform float cols = 1.0;
uniform float pincel;
uniform float largo = 1.0;
uniform float fundir;
uniform float vibra;
uniform float relieve;
uniform float nitidez;
uniform float detalle_min;
uniform int capa;

varying vec2 q;
varying vec2 sitio;
varying flat vec3 col;
varying flat vec3 extra; // semilla, luz, propia

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + 1.0), f.x), f.y);
}
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void vertex() {
	vec2 c = base + vec2(mod(float(INSTANCE_ID), cols), floor(float(INSTANCE_ID) / cols));
	vec2 k = mod(c, 911.0) + float(capa) * 37.0;
	vec4 r = vec4(h(k), h(k + 17.3), h(k + 41.7), h(k + 73.1));
	float r5 = h(k + 5.9), r6 = h(k + 93.7);
	vec2 p = (c + 0.5 + (r.xy - 0.5) * 1.1) * celda - origen, esquina = VERTEX.xy;
	q = esquina;
	bool vale = r5 <= pincel * 1.02 && all(greaterThan(p, vec2(-ancho * largo))) && all(lessThan(p, res + ancho * largo));
	VERTEX = vec3(0.0, 0.0, 10.0); // fuera de la vista
	if (vale) {
		vec2 tope = res - 2.0;
		vec3 dato = textureLod(datos, (clamp(floor(p), vec2(1.0), tope) + 0.5) / res, 0.0).rgb;
		float propia = step(0.75, dato.r), agua = step(0.25, dato.r) * (1.0 - propia), respeta = step(h(k + 29.0), nitidez);
		// La última capa es solo para lo importante; las gruesas lo dejan en paz.
		vale = capa == 3 ? propia * respeta > 0.5 : propia * respeta < 0.5;
		if (vale) {
			#define EN(P) textureLod(escena, (clamp(floor(P), vec2(1.0), tope) + 0.5) / res, 0.0).rgb
			float g1 = max(1.5, ancho);
			vec3 c0 = EN(p), a = EN(p + vec2(g1, 0.0)), b = EN(p - vec2(g1, 0.0)), d = EN(p + vec2(0.0, g1)), e = EN(p - vec2(0.0, g1));
			vec2 g = vec2(lum(a) - lum(b), lum(d) - lum(e));
			float detalle = max(max(length(a - c0), length(b - c0)), max(length(d - c0), length(e - c0)));
			vale = detalle * mix(1.0, 0.6, agua) >= detalle_min + (r6 - 0.5) * 0.1 * (capa == 0 ? 0.0 : 1.0);
			if (vale) {
				// Sigue los bordes; donde no los hay, se deja llevar por una corriente suave. En el agua, horizontal.
				float ang = (ruido(c * celda / (ancho * 9.0) + 3.0) - 0.5) * 3.4 + (r.w - 0.5) * 0.9;
				float borde = atan(g.y, g.x) + 1.5708;
				vec2 dir = mix(vec2(cos(2.0 * ang), sin(2.0 * ang)), vec2(cos(2.0 * borde), sin(2.0 * borde)), smoothstep(0.03, 0.2, length(g)) * 0.85);
				ang = mix(0.5 * atan(dir.y, dir.x), (r.w - 0.5) * 0.16, agua);
				vec2 eje = vec2(cos(ang), sin(ang));
				float l = ancho * 0.5 * largo * (0.7 + r.x * 0.6) * mix(1.0, 1.35, agua);
				float corte = max(length(EN(p + eje * l) - c0), length(EN(p - eje * l) - c0));
				l = max(l * mix(1.0 - 0.65 * smoothstep(0.08, 0.3, corte), 1.0, fundir), ancho * 0.5);
				// Color: el del centro, contagiado por un vecino, y separado en tonos cálidos y fríos.
				float vuelta = r6 * 6.283;
				vec2 pv = p + vec2(cos(vuelta), sin(vuelta)) * ancho * (1.0 + 2.5 * r.y) * fundir;
				float ajena = step(0.75, textureLod(datos, (clamp(floor(pv), vec2(1.0), tope) + 0.5) / res, 0.0).r);
				col = mix(c0, EN(pv), fundir * r.z * 0.75 * (1.0 - nitidez * max(propia, ajena)));
				float calor = (r.w - 0.5) * 2.0;
				col += vibra * (1.0 - 0.7 * nitidez * propia) * (vec3(1.0, 0.15, -1.0) * calor * 0.085 + vec3(1.0, -0.8, 0.9) * (r.y - 0.5) * 0.1 + (r.x - 0.5) * 0.12) * (0.45 + lum(col));
				extra = vec3(r.z, -cos(ang), propia);
				sitio = p + eje * esquina.x * l + vec2(-eje.y, eje.x) * esquina.y * ancho * 0.5 * (0.8 + r.y * 0.4);
				vec2 n = sitio / res * 2.0 - 1.0;
				VERTEX = vec3(n.x * res.x / res.y, -n.y, -(0.1 + (0.75 - float(capa) * 0.25 + h(k + 61.0) * 0.24) * 0.8));
			}
		}
	}
}

void fragment() {
	float cerda = ruido(vec2(q.y * 4.0 + extra.x * 57.0, q.x * 1.3 + extra.x * 23.0));
	if (abs(q.y) > sqrt(max(0.0, 1.0 - pow(abs(q.x), 3.0))) * (0.78 + cerda * 0.3) || cerda < smoothstep(0.3, 1.1, q.x) * 0.8) { discard; }
	float aqui = step(0.75, textureLod(datos, (floor(sitio) + 0.5) / res, 0.0).r);
	if (abs(aqui - extra.z) > 0.5 && fract(extra.x * 7.31) < nitidez) { discard; }
	vec3 c = clamp(col * (1.0 + relieve * ((cerda - 0.5) * 0.4 + q.y * extra.y * 0.13)), 0.0, 1.0);
	ALBEDO = SALIDA_SRGB(c);
}
