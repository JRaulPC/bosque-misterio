shader_type canvas_item;
// El rectángulo amarillo de la viñeta: casi opaco arriba, algo más ligero abajo, con grano fino y quieto.
// El grano solo oscurece un poco y nunca pasa del límite que fija el contraste con la tinta.
uniform vec3 amarillo : source_color = vec3(0.949, 0.784, 0.294); // #F2C84B
uniform float alfa_arriba = 0.98;
uniform float alfa_abajo = 0.9;
uniform float grano = 0.05;
uniform float celda = 1.0; // píxeles de pantalla por grano

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / celda);
	// Dos tamaños de grano: el fino manda y uno más grueso lo rompe para que no parezca ruido digital.
	float g = h(p) * 0.7 + h(floor(p / 3.0) + 17.0) * 0.3;
	COLOR = vec4(amarillo * (1.0 - grano * g), mix(alfa_arriba, alfa_abajo, UV.y));
}
