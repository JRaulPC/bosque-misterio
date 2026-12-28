shader_type spatial;
// El modelo del busto de la viñeta, con el color de sus vértices, que el .glb guarda en lineal.
render_mode specular_disabled;
#include "color.gdshaderinc"
uniform float brillo = 0.0;

void fragment() {
	ALBEDO = SALIDA(COLOR.rgb);
	EMISSION = SALIDA(COLOR.rgb * brillo);
	ROUGHNESS = 1.0;
}
