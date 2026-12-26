// Lo que comparten todos los materiales del mundo: ruido, niebla y halos.
// Bits de la cámara que dibuja: 17 = normales (para los contornos), 18 = reflejo del lago, 19 = datos (qué es importante, dónde hay agua y a qué distancia).
#include "color.gdshaderinc"

const uint CAM_NORMAL = 131072u;
const uint CAM_REFLEJO = 262144u;
const uint CAM_DATOS = 524288u;

uniform vec3 niebla_color;
uniform float niebla;
uniform float niebla_altura = 1.0;
uniform float cierre = 40.0;
uniform float capas;
uniform float halo;
uniform float nitidez;
uniform float t;
uniform vec2 ancla;
uniform vec3 foco;
uniform vec3 mira = vec3(0.0, -1.0, 0.0);
uniform vec3 luz_pos[8];
uniform vec3 luz_color[8];
uniform int luces;

// Punteado ordenado, anclado al mundo para que no baile al mover la cámara.
float b2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float trama(vec2 a) { return (b2(a * 0.25) * 0.0625 + b2(a * 0.5) * 0.25 + b2(a)) / 1.3125; }

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + 1.0), f.x), f.y);
}

// Color y cantidad de niebla en un punto: por altura, con jirones, y un cierre alrededor del foco.
// `pixel` es el punto del lienzo, contado desde arriba a la izquierda.
float cuanta_niebla(vec3 w, float marca, vec2 pixel) {
	float jiron = ruido(w.xz * 0.16 + vec2(t * 0.35, t * 0.1)) * 0.65 + ruido(w.xz * 0.43 - vec2(t * 0.2, t * 0.3)) * 0.35;
	float f = niebla * exp(-max(w.y, 0.0) / niebla_altura) * smoothstep(0.1, 0.8, jiron + niebla * 0.35) * 1.15;
	f = clamp(max(f, smoothstep(cierre * 0.45, cierre, length(w.xz - foco.xz) + (jiron - 0.5) * 7.0)), 0.0, 1.0);
	f *= 1.0 - 0.55 * nitidez * marca;
	if (capas > 0.0) { f = min(1.0, floor(f * capas + trama(floor(pixel) + ancla) + 0.02) / capas); }
	return f;
}
vec3 halos(vec3 w) {
	vec3 c = vec3(0.0);
	for (int i = 0; i < luces; i++) {
		vec3 a = w - luz_pos[i];
		float delante = dot(a, mira), r = length(a - delante * mira);
		c += luz_color[i] * halo * (exp(-r * 1.1) * 0.55 + exp(-r * 0.4) * 0.16) * smoothstep(-1.2, 0.4, delante) * (0.35 + niebla);
	}
	return c;
}
// La distancia va en dos canales de 8 bits.
vec3 datos(float que, float lejos) {
	float d = clamp(lejos / 200.0, 0.0, 1.0) * 255.0;
	return vec3(que, floor(d) / 255.0, floor(fract(d) * 255.0) / 255.0);
}
