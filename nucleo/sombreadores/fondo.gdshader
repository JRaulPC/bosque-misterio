shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// La escena sin pintar, debajo de las pinceladas.
#include "color.gdshaderinc"

uniform sampler2D escena : filter_nearest, repeat_disable;
void fragment() { ALBEDO = SALIDA_SRGB(textureLod(escena, UV, 0.0).rgb); }
