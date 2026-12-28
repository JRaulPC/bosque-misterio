shader_type canvas_item;
// Pintura pulverizada: bordes que se deshacen en grano, estela de lo importante y tela. Repite el de taller/pixel.js.
uniform sampler2D cuadro : filter_nearest, repeat_disable;
uniform sampler2D datos : filter_nearest, repeat_disable;
uniform vec2 res = vec2(1.0);
uniform vec2 origen; // esquina del lienzo en el mundo, para que el grano viaje con el paisaje
uniform float pm = 40.0; // píxeles por metro
uniform float aero;
uniform float difuso; // en metros, igual que la estela
uniform float estela;
uniform float grano;
uniform float nitidez;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + 1.0), f.x), f.y);
}
vec3 en(vec2 p) { return textureLod(cuadro, (clamp(floor(p), vec2(1.0), res - 2.0) + 0.5) / res, 0.0).rgb; }
float marca(vec2 p) { return step(0.75, textureLod(datos, (floor(p) + 0.5) / res, 0.0).r); }
// 0.2 en los datos = superficie con textura (las casas): se difumina menos. El 0.5 es del agua.
float textura(vec2 p) { float q = textureLod(datos, (floor(p) + 0.5) / res, 0.0).r; return step(0.1, q) * step(q, 0.3); }
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

void fragment() {
	vec2 p = floor(UV * res), k = mod(p + origen, 911.0), w = (p + origen) / pm;
	float a0 = h(k), a1 = h(k + 31.7), a2 = h(k + 73.1), propio = 0.0, limpio = 0.0;
	// Lo destacado se nota poco a poco, para que su silueta no quede recortada.
	for (int i = 0; i < 12; i++) {
		float g = float(i) * 2.39996 + a0 * TAU;
		vec2 q = p + vec2(cos(g), sin(g)) * sqrt((float(i) + a1) / 12.0) * aero * difuso * pm * 0.4;
		propio += marca(q) / 12.0;
		limpio += textura(q) / 12.0;
	}
	// Bordes que se pierden y se encuentran: el radio cambia de una zona a otra.
	float r = aero * difuso * pm * (0.5 + ruido(w * 0.45)) * (1.0 - 0.75 * nitidez * propio) * (1.0 - 0.7 * limpio), s = 0.0;
	vec3 c = vec3(0.0);
	for (int i = 0; i < 40; i++) {
		float f = (float(i) + a1) / 40.0, g = float(i) * 2.39996 + a0 * TAU, v = exp(-f * 2.5);
		c += en(p + vec2(cos(g) * 0.85, sin(g) * 1.2) * sqrt(f) * r) * v;
		s += v;
	}
	c /= s;
	// Estela: lo destacado tira de su color hacia arriba, en franjas de distinta altura.
	if (estela > 0.0 && propio < 1.0) {
		float alto = estela * pm * (0.35 + 0.9 * ruido(vec2(w.x * 2.4 / max(difuso, 0.02), 3.0))), fuerza = 0.0, n = 0.0;
		vec3 e = vec3(0.0);
		for (int i = 0; i < 28; i++) {
			float d = (float(i) + a2) / 28.0;
			vec2 q = p + vec2((a0 - 0.5) * difuso * 0.5 * pm, d * alto);
			if (q.y < res.y && marca(q) > 0.5) {
				vec3 x = en(q);
				float v = (1.0 - d) * (0.15 + lum(x));
				e += x * v;
				n += v;
				fuerza = max(fuerza, 1.0 - d);
			}
		}
		if (n > 0.0) { c = mix(c, max(c, e / n * 1.15), fuerza * aero * (1.0 - propio)); }
	}
	float tela = ruido(vec2(k.x * 0.8, k.y * 0.22)) + ruido(vec2(k.x * 0.22, k.y * 0.8)) - 1.0;
	c += grano * aero * ((a2 - 0.5) * 0.1 + tela * 0.07) * (0.35 + lum(c));
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
