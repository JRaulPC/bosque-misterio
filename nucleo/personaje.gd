class_name Personaje
extends RefCounted
## Lo que se sabe de un personaje, leído de su carpeta `personajes/<id>/`: ficha, rasgos, frases y modelos.
## Los archivos los escriben el taller y `herramientas/personajes.mjs`; aquí solo se leen.

const CARPETA := "res://personajes"

var id := ""
var nombre := ""
var descripcion := ""
## Cómo habla.
var voz := ""
var rasgos := PackedStringArray()
var _frases: Array = []


## Nulo si no existe esa carpeta.
static func leer(quien: String) -> Personaje:
	var ficha: Variant = _json(quien, "ficha")
	if not ficha is Dictionary:
		return null
	var p := Personaje.new()
	p.id = quien
	p.nombre = ficha.get("nombre", quien)
	p.descripcion = ficha.get("descripcion", "")
	p.voz = ficha.get("voz", "")
	for r: Dictionary in ficha.get("rasgos", []):
		p.rasgos.append(r.get("texto", ""))
	var frases: Variant = _json(quien, "frases")
	if frases is Array:
		p._frases = frases
	return p


## Todos los que tienen carpeta.
static func todos() -> PackedStringArray:
	return DirAccess.get_directories_at(CARPETA)


static func ruta_modelo(quien: String) -> String:
	return "%s/%s/modelo.glb" % [CARPETA, quien]


## La imagen que sale cuando habla con ese ánimo, de la carpeta `hablar/` de su modelo. Si falta, la de
## «neutro»; nulo si no tiene ninguna.
static func imagen_habla(modelo: String, animo := "") -> Texture2D:
	if not modelo.begins_with(CARPETA + "/"):
		return null
	for cual: String in [animo, "neutro"]:
		for ext: String in ["png", "jpg", "webp"]:
			var ruta := "%s/hablar/%s.%s" % [modelo.get_base_dir(), cual, ext]
			if cual != "" and ResourceLoader.exists(ruta):
				return load(ruta)
	return null


## El modelo que sale al hablar si no hay imágenes: `habla.glb` si está al lado del suyo; si no, el mismo.
static func ruta_habla(modelo: String) -> String:
	var otra := modelo.get_base_dir() + "/habla.glb"
	return otra if modelo.begins_with(CARPETA + "/") and ResourceLoader.exists(otra) else modelo


## Sus frases, listas para `Vineta.decir`. Con `momento`, solo las de ese momento.
## La que tiene ánimo lo lleva delante, entre corchetes: «[triste] No vuelvas.»
func frases(momento := "") -> PackedStringArray:
	var lista := PackedStringArray()
	for f: Dictionary in _frases:
		if momento == "" or f.get("momento", "") == momento:
			var animo: String = f.get("animo", "")
			lista.append(("[%s] " % animo if animo != "" else "") + str(f.get("texto", "")))
	return lista


static func _json(quien: String, archivo: String) -> Variant:
	var ruta := "%s/%s/%s.json" % [CARPETA, quien, archivo]
	return JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
