// Los cálculos de luz van en lineal. SALIDA y SALIDA_SRGB dejan el color como lo espera cada modo de dibujo de Godot:
// Compatibility recibe sRGB en ALBEDO y EMISSION; Forward+ y Mobile, lineal. FOG siempre es lineal.
vec3 a_lineal(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
vec3 a_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, 0.0), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
#define SALIDA(C) (OUTPUT_IS_SRGB ? a_srgb(C) : (C))
#define SALIDA_SRGB(C) (OUTPUT_IS_SRGB ? (C) : a_lineal(C))
