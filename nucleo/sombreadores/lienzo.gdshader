shader_type canvas_item;
// Último paso: contorno de lo importante, color, paleta y ampliación a píxeles enteros.
uniform sampler2D cuadro : filter_nearest, repeat_disable;
uniform sampler2D datos : filter_nearest, repeat_disable;
uniform vec2 res = vec2(1.0);
uniform vec2 pantalla = vec2(1.0);
uniform vec2 resto;
uniform vec2 ancla;
uniform float escala = 1.0;
uniform float nitidez;
uniform float aero;
uniform float tramado;
uniform float niveles;
uniform float saturacion = 1.0;
uniform float contraste = 1.0;
uniform float tinte;
uniform vec3 tinte_color;
uniform vec3 paleta[32];
uniform int colores;

float b2(vec2 a) { a = floor(a); return fract(a.x / 2.0 + a.y * a.y * 0.75); }
float trama(vec2 a) { return (b2(a * 0.25) * 0.0625 + b2(a * 0.5) * 0.25 + b2(a)) / 1.3125; }

void fragment() {
	vec2 p = floor(UV * pantalla / escala + 1.0 + resto);
	vec3 c = textureLod(cuadro, (p + 0.5) / res, 0.0).rgb;
	float tr = trama(p + ancla) + 0.02;
	vec3 yo = textureLod(datos, (p + 0.5) / res, 0.0).rgb;
	if (nitidez > 0.0 && yo.r < 0.75) { // contorno por fuera, salvo donde algo lo tapa
		float z = yo.g + yo.b / 255.0, k = 0.0;
		if (z <= 0.0) { z = 2.0; }
		for (int i = 0; i < 4; i++) {
			vec2 o = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(-1.0, 0.0) : i == 2 ? vec2(0.0, 1.0) : vec2(0.0, -1.0);
			vec3 v = textureLod(datos, (p + o + 0.5) / res, 0.0).rgb;
			k = max(k, step(0.75, v.r) * step(v.g + v.b / 255.0, z));
		}
		c = mix(c, c * 0.2 + tinte_color * 0.12, k * nitidez * 0.9 * (1.0 - aero));
	}
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, tinte_color + c * 0.5, tinte * pow(1.0 - l, 3.0));
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, saturacion);
	c = clamp((c - 0.42) * contraste + 0.42, 0.0, 1.0);
	if (colores > 0) {
		c += (tr - 0.5) * tramado * 0.3;
		float mejor = 1e9;
		vec3 e = c;
		for (int i = 0; i < colores; i++) {
			vec3 v = (c - paleta[i]) * vec3(0.55, 0.77, 0.4);
			float k = dot(v, v);
			if (k < mejor) { mejor = k; e = paleta[i]; }
		}
		c = e;
	} else if (niveles > 1.0) { c = floor(c * (niveles - 1.0) + mix(0.5, tr, tramado)) / (niveles - 1.0); }
	COLOR = vec4(c, 1.0);
}
