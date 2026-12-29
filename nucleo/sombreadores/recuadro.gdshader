shader_type canvas_item;
// La imagen del recuadro con el espíritu del aerógrafo: se desdibuja un punto, se oscurece hacia los bordes,
// el borde se deshace en vez de cortar, y lleva grano quieto.
uniform vec2 tam = vec2(100.0); // píxeles del hueco
uniform float radio = 5.0;
uniform float suave = 2.0; // píxeles que dura el borde blando
uniform float desenfoque = 1.1; // píxeles de la imagen original
uniform float oscuro = 0.2;
uniform float grano = 0.07;
uniform float celda = 1.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float caja(vec2 p, vec2 mitad, float r) {
	vec2 q = abs(p) - mitad + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = floor(FRAGCOORD.xy / celda);
	float a0 = h(p), a1 = h(p + 31.7);
	vec3 c = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float g = float(i) * 2.39996 + a0 * TAU;
		c += texture(TEXTURE, UV + vec2(cos(g), sin(g)) * sqrt((float(i) + a1) / 8.0) * desenfoque * TEXTURE_PIXEL_SIZE).rgb;
	}
	c /= 8.0;
	vec2 v = (UV - 0.5) * 2.0;
	c *= 1.0 - oscuro * smoothstep(0.55, 1.45, length(v * vec2(1.0, 1.15)));
	c += (h(p + 7.3) - 0.5) * grano * (0.4 + dot(c, vec3(0.3, 0.59, 0.11)));
	float d = caja(UV * tam - tam * 0.5, tam * 0.5, radio);
	COLOR = vec4(clamp(c, 0.0, 1.0), smoothstep(0.0, -suave, d));
}
