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
uniform float textura_mundo; // cuánto se ven las texturas de `mugre`
uniform float es_suelo; // 1 = el terreno
uniform sampler2D mugre : filter_nearest, repeat_disable; // tira de texturas de 128 px: herramientas/texturas.mjs

varying vec3 w;
varying vec3 local; // punto y cara en el objeto, para que la textura no resbale
varying vec3 cara;
varying float con_huesos;
varying float sin_mugre; // 1 = la mugre del mundo no toca esta pieza (UV.x: lo pide la receta)
varying float veta; // eje de la veta de los muebles: 0 x, 1 y, 2 z (UV.y)

// Metros de cada píxel de textura. Grandes a propósito: el aerógrafo se come lo fino.
const float TEXEL = 0.17;

// Cuánto aclara u oscurece cada material en un píxel de su textura. 1 = el color tal cual.
float textura(int m, vec2 p) {
	float azar = h(p);
	if (m == 1 || m == 2 || m == 7) { // sillería, ladrillo y pizarra: hiladas a matajunta
		vec2 pieza = m == 1 ? vec2(5.0, 3.0) : (m == 2 ? vec2(4.0, 2.0) : vec2(3.0, 3.0));
		float fila = floor(p.y / pieza.y);
		float x = p.x + floor(h(vec2(fila, 7.0)) * pieza.x);
		float tono = h(vec2(floor(x / pieza.x), fila));
		bool junta = mod(p.y, pieza.y) < 1.0 || mod(x, pieza.x) < 1.0;
		if (junta) { return m == 2 ? 1.55 : 0.55; }
		return 0.75 + 0.5 * tono + (azar - 0.5) * 0.15;
	}
	if (m == 3) { // tablas
		float tabla = floor(p.x / 3.0);
		if (mod(p.x, 3.0) < 1.0) { return 0.55; }
		return 0.8 + 0.4 * h(vec2(tabla, 3.0)) - 0.3 * step(0.93, h(vec2(p.x, floor(p.y / 2.0))));
	}
	if (m == 4) { // troncos: luz arriba, sombra abajo
		float k = mod(p.y, 3.0);
		return (k < 1.0 ? 0.5 : (k < 2.0 ? 0.95 : 1.3)) + 0.2 * (h(vec2(floor(p.x / 4.0), floor(p.y / 3.0))) - 0.5);
	}
	if (m == 5) { // cal, con desconchones
		return h(floor(p / 4.0) + 11.0) > 0.86 && azar > 0.3 ? 0.78 : 0.94 + 0.12 * azar;
	}
	if (m == 6) { // teja: canales y solapes
		float fila = floor(p.y / 3.0);
		if (mod(p.y, 3.0) < 1.0) { return 0.55; }
		return (mod(p.x + fila, 2.0) < 1.0 ? 1.25 : 0.85) + 0.25 * (h(vec2(floor(p.x / 2.0), fila)) - 0.5);
	}
	// paja: mechones verticales
	float mechon = floor((p.y + floor(h(vec2(p.x, 5.0)) * 5.0)) / 5.0);
	return 0.65 + 0.7 * h(vec2(p.x, mechon));
}

// Texturas de interior (9 madera, 10 tela, 11 cuero, 12 metal). Repite `texturaMueble` de taller/pixel.js: un cambio va en los dos.
// `p.x` va a lo largo de la veta y `p.y` a lo ancho; cada píxel mide 4 cm.
const float TEXEL_MUEBLE = 0.04;
float textura_mueble(int m, vec2 p) {
	if (m == 9) { // madera con veta
		float anillo = sin((p.y + 5.0 * ruido(vec2(p.x * 0.06, p.y * 0.35))) * 0.9);
		return 0.9 + 0.13 * anillo + 0.1 * (h(vec2(p.y, floor(p.x / 7.0))) - 0.5) - 0.22 * step(0.97, h(vec2(p.y, floor(p.x / 17.0) + 3.0)));
	}
	if (m == 10) { // tela tejida y gastada
		float hilo = mod(floor(p.x) + floor(p.y), 2.0);
		float gastado = smoothstep(0.62, 0.8, ruido(p * 0.1));
		return 0.86 + 0.1 * hilo + 0.1 * (h(floor(p / 3.0)) - 0.5) + 0.14 * gastado;
	}
	if (m == 11) { // cuero agrietado
		float grieta = step(0.96, h(floor(vec2(p.x * 0.6, p.y * 0.25)) + 7.0));
		return 0.88 + 0.2 * h(floor(p / 2.0)) - 0.35 * grieta + 0.1 * smoothstep(0.6, 0.85, ruido(p * 0.08));
	}
	// metal cepillado, con rayas y pátina
	return 0.92 + 0.16 * (h(vec2(floor(p.y), 5.0)) - 0.5) - 0.3 * step(0.975, h(vec2(floor(p.y / 2.0), floor(p.x / 11.0)))) + 0.12 * (ruido(p * 0.07) - 0.5);
}

vec3 con_textura_mueble(vec3 c, int m) {
	vec3 an = abs(normalize(cara));
	int a = an.y >= max(an.x, an.z) ? 1 : (an.x >= an.z ? 0 : 2); // hacia dónde mira la cara
	int g = int(veta + 0.5);
	vec2 p;
	if (g == a) { // testa: la veta sale de frente
		p = a == 1 ? local.xz : (a == 0 ? local.zy : local.xy);
	} else {
		int o = 3 - a - g;
		p = vec2(g == 0 ? local.x : (g == 1 ? local.y : local.z), o == 0 ? local.x : (o == 1 ? local.y : local.z));
	}
	return c * textura_mueble(m, floor(p / TEXEL_MUEBLE));
}

vec3 con_textura(vec3 c, float alfa) {
	if (int(alfa * 16.0 + 0.5) >= 9) { return con_textura_mueble(c, int(alfa * 16.0 + 0.5)); }
	vec3 n = normalize(cara);
	vec3 u = abs(n.y) > 0.99 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec2 p = vec2(dot(local, u), dot(local, cross(n, u)));
	return c * textura(int(alfa * 16.0 + 0.5), floor(p / TEXEL));
}

// Qué textura toca según el color: 0 losa, 1 tierra, 2 hueso, 3 corteza, 4 carne, 5 óxido, 6 tela.
int que_mugre(vec3 c) {
	if (es_suelo > 0.5) { return c.r > c.g ? 0 : 1; }
	if (con_huesos > 0.5) { return 6; }
	float alto = max(c.r, max(c.g, c.b)), bajo = min(c.r, min(c.g, c.b));
	if (alto - bajo < alto * 0.45) { return 2; }
	if (c.g >= c.r) { return 4; }
	return c.r > c.g * 4.0 ? 5 : 3;
}

vec3 con_mugre(vec3 c) {
	int que = que_mugre(c);
	vec3 n = normalize(cara), an = abs(n);
	vec2 p;
	if (es_suelo > 0.5) {
		p = w.xz / 0.0625;
		// Un color por tipo de suelo: si no, se verían los triángulos por debajo de la textura.
		c = mix(c, c.r > c.g ? vec3(0.21, 0.145, 0.075) : vec3(0.055, 0.125, 0.05), textura_mundo);
	} else if (con_huesos > 0.5) { // superficies curvas: se proyecta por el eje que más mira
		p = (an.y > max(an.x, an.z) ? local.xz : (an.x > an.z ? local.zy : local.xy)) / 0.03;
		p.y = -p.y;
	} else {
		vec3 u = an.y > 0.99 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
		p = -vec2(-dot(local, u), dot(local, cross(n, u))) / 0.045;
	}
	ivec2 q = ivec2(mod(floor(p), 128.0));
	return c * mix(1.0, texelFetch(mugre, q + ivec2(que * 128, 0), 0).r * 2.0, textura_mundo * mix(1.0, 0.55, con_huesos) * (1.0 - sin_mugre)); // más suave en el personaje, para que se lea; y nada donde la receta lo quita
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	// Con esqueleto, el punto en reposo viaja en CUSTOM0 (lo pone el Pintor), para que la textura no resbale al moverse.
	con_huesos = step(1.5, CUSTOM0.w);
	local = con_huesos > 0.5 ? CUSTOM0.xyz : VERTEX;
	cara = NORMAL;
	sin_mugre = UV.x;
	veta = floor(UV.y * 4.0 + 0.5);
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
		// 0.2 = con textura: el aerógrafo la puede respetar.
		EMISSION = SALIDA_SRGB(datos(COLOR.a < 0.99 ? max(marca, 0.2) : marca, -VERTEX.z));
	} else if ((CAMERA_VISIBLE_LAYERS & CAM_NORMAL) != 0u) {
		ALBEDO = vec3(0.0);
		EMISSION = SALIDA_SRGB(NORMAL * 0.5 + 0.5);
	} else {
		vec3 c = COLOR.a < 0.99 ? con_textura(COLOR.rgb, COLOR.a) : COLOR.rgb;
		if (textura_mundo > 0.0 && brilla < 0.5) {
			c = con_mugre(c);
			if (es_suelo > 0.5) { // aplana las facetas
				NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.85 * textura_mundo));
				n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
			}
		}
		ALBEDO = brilla > 0.5 ? vec3(0.0) : SALIDA(c);
		vec3 luz = brilla > 0.5 ? c : c * ambiente_color * ambiente * mix(0.45, 1.0, n.y * 0.5 + 0.5) / PI;
		if ((CAMERA_VISIBLE_LAYERS & CAM_REFLEJO) == 0u) {
			float f = cuanta_niebla_en(w, marca, SCREEN_UV * VIEWPORT_SIZE, (CAMERA_VISIBLE_LAYERS & CAM_RECUADRO) != 0u ? foco_recuadro : foco);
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
