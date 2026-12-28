shader_type canvas_item;
// El busto de la viñeta con el mismo espíritu del aerógrafo: bordes que se deshacen en grano y un poco de tela.
uniform float radio = 1.4; // píxeles
uniform float grano = 0.05;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = floor(FRAGCOORD.xy);
	float a0 = h(p), a1 = h(p + 31.7);
	vec3 c = vec3(0.0);
	float a = 0.0;
	for (int i = 0; i < 12; i++) {
		float g = float(i) * 2.39996 + a0 * TAU;
		vec4 t = texture(TEXTURE, UV + vec2(cos(g), sin(g)) * sqrt((float(i) + a1) / 12.0) * radio * TEXTURE_PIXEL_SIZE);
		c += t.rgb * t.a;
		a += t.a;
	}
	c = a > 0.0 ? c / a : c;
	a /= 12.0;
	c += (h(p + 7.3) - 0.5) * grano * (0.4 + dot(c, vec3(0.3, 0.59, 0.11)));
	COLOR = vec4(clamp(c, 0.0, 1.0), a);
}
