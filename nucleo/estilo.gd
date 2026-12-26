class_name Estilo
## Lee un estilo del laboratorio (estilos/*.json). Lo que falte toma un valor razonable.

const BASE := {
	"pincel": 0.0, "trazo": 0.45, "largo": 3.0, "fundir": 0.5, "vibra": 0.4, "relieve": 0.35, "nitidez": 0.8,
	"aguaColor": "#2f5a68", "reflejo": 0.65, "ondas": 0.5,
	"alto": 270.0, "estable": true, "cuadros": 10.0, "zoom": 19.0, "inclinacion": 32.0, "giro": 45.0, "pasos": 4.0,
	"luzColor": "#9db8e8", "luzFuerza": 1.7, "luzGiro": 100.0, "ambienteColor": "#4a6a86", "ambienteFuerza": 1.5, "lamparas": 1.3,
	"nieblaColor": "#5f7f8c", "niebla": 0.5, "nieblaAltura": 1.8, "cierre": 24.0, "capas": 6.0, "halo": 0.7, "viento": 0.8,
	"colores": [], "tramado": 0.35, "niveles": 14.0, "saturacion": 1.1, "contraste": 1.1, "tinteColor": "#1a1f45", "tinte": 0.3,
}


static func leer(ruta: String) -> Dictionary:
	var estilo := BASE.duplicate(true)
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if datos is Dictionary:
		estilo.merge(datos, true)
	else:
		push_error("No se puede leer el estilo %s" % ruta)
	return estilo
