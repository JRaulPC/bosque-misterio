shader_type canvas_item;
// La placa del recuadro: amarillo de la viñeta con esquinas redondeadas, una línea de tinta alrededor del hueco
// de la imagen, otra fina cerca del borde y grano quieto. La imagen se pone encima, en el hueco.
uniform vec3 amarillo : source_color = vec3(0.949, 0.784, 0.294); // #F2C84B
uniform vec3 tinta : source_color = vec3(0.118, 0.090, 0.063); // #1E1710
uniform vec2 tam = vec2(100.0); // píxeles de la placa
uniform vec4 hueco = vec4(0.0); // x, y, ancho y alto del hueco, en píxeles
uniform float radio = 10.0;
uniform float radio_hueco = 5.0;
uniform float linea = 2.0;
uniform float filete = 1.0; // la línea fina cerca del borde
uniform float alfa = 0.97;
uniform float grano = 0.05;
uniform float celda = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// Distancia con signo a una caja redondeada.
float caja(vec2 p, vec2 mitad, float r) {
	vec2 q = abs(p) - mitad + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Cobertura de una banda de grosor g centrada en la distancia c.
float banda(float d, float c, float g) { return clamp(0.5 - (abs(d - c) - g * 0.5), 0.0, 1.0); }

void fragment() {
	vec2 p = UV * tam;
	float fuera = caja(p - tam * 0.5, tam * 0.5, radio);
	float dentro = caja(p - hueco.xy - hueco.zw * 0.5, hueco.zw * 0.5, radio_hueco);
	vec2 q = floor(FRAGCOORD.xy / celda);
	float g = h(q) * 0.7 + h(floor(q / 3.0) + 17.0) * 0.3;
	vec3 c = amarillo * (1.0 - grano * g);
	c = mix(c, tinta, banda(dentro, linea * 0.5, linea));
	c = mix(c, tinta, banda(fuera, -filete * 3.5 - filete * 0.5, filete) * 0.5);
	COLOR = vec4(c, clamp(0.5 - fuera, 0.0, 1.0) * alfa);
}
