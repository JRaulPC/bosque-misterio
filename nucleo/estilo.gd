class_name Estilo
## Lee un estilo del laboratorio (estilos/*.json). Lo que falte toma un valor razonable.

const BASE := {
	"pincel": 0.0, "trazo": 0.45, "largo": 3.0, "fundir": 0.5, "vibra": 0.4, "relieve": 0.35, "nitidez": 0.8,
	"aero": 0.0, "difuso": 0.3, "estela": 1.2, "grano": 0.5,
	"aguaColor": "#2f5a68", "reflejo": 0.65, "ondas": 0.5,
	"alto": 270.0, "estable": true, "cuadros": 10.0, "zoom": 19.0, "inclinacion": 32.0, "giro": 45.0, "pasos": 4.0, "contorno": 0.0, "arista": 0.0,
	"luzColor": "#9db8e8", "luzFuerza": 1.7, "luzGiro": 100.0, "ambienteColor": "#4a6a86", "ambienteFuerza": 1.5, "lamparas": 1.3,
	"nieblaColor": "#5f7f8c", "niebla": 0.5, "nieblaAltura": 1.8, "cierre": 24.0, "capas": 6.0, "halo": 0.7, "viento": 0.8,
	"colores": [], "tramado": 0.35, "niveles": 14.0, "textura": 0.0, "saturacion": 1.1, "contraste": 1.1, "tinteColor": "#1a1f45", "tinte": 0.3,
}


## Valores que no pueden ser cero: la imagen se calcula dividiendo por ellos.
const MINIMOS := {"alto": 60.0, "zoom": 2.0, "trazo": 0.05, "largo": 1.0, "nieblaAltura": 0.05, "cierre": 1.0}


static func leer(ruta: String) -> Dictionary:
	var datos: Variant = interpretar(FileAccess.get_file_as_string(ruta))
	if datos == null:
		push_error("No se puede leer el estilo %s" % ruta)
		return BASE.duplicate(true)
	return sanear(datos)


## El texto copiado del laboratorio, o null si no es un estilo.
static func interpretar(texto: String) -> Variant:
	var json := JSON.new()
	if json.parse(texto) != OK or not json.data is Dictionary:
		return null
	for clave in ["alto", "zoom", "luzColor"]:
		if not json.data.has(clave):
			return null
	return json.data


## Completa lo que falte y descarta lo que no sea del tipo esperado.
static func sanear(datos: Dictionary) -> Dictionary:
	var estilo := BASE.duplicate(true)
	for clave: String in BASE:
		var v: Variant = datos.get(clave)
		if BASE[clave] is float and (v is float or v is int):
			estilo[clave] = maxf(float(v), MINIMOS.get(clave, 0.0))
		elif BASE[clave] is bool and v is bool:
			estilo[clave] = v
		elif BASE[clave] is String and v is String and Color.html_is_valid(v):
			estilo[clave] = v
		elif BASE[clave] is Array and v is Array:
			estilo[clave] = v.filter(func(c: Variant) -> bool: return c is String and Color.html_is_valid(c))
	return estilo


## Nombre para mostrar: el que lleve dentro o, si no, el del archivo.
static func nombre(ruta: String) -> String:
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if datos is Dictionary and datos.get("nombre") is String:
		return datos.nombre
	return ruta.get_file().get_basename().replace("-", " ").capitalize()
