class_name Memoria
extends RefCounted
## La memoria única del mundo: lo que se sabe, lo que se ha tocado y lo que se lleva encima. Toda estática y
## sin autoload, para que valga también en guiones `-s`. Los diálogos, los objetos y las puertas la leen y
## la escriben con condiciones y efectos escritos en texto (`cumple`, `aplicar`).
##
## Claves: texto con barras (`npc/marga/confianza`, `cosa/<escena>/<nodo>/abierto`, `sabe/cabina-cortada`).
## Valores: bool, int, float, String, y listas o diccionarios simples de esos (con claves de texto que no
## empiecen por «$»). La bolsa vive en las claves `bolsa/<cosa>`.
##
## Condiciones: `clave`, `!clave`, `clave == valor` (también `!= >= <= > <`), `lleva:llave`, `!lleva:llave`,
## `lleva:moneda >= 3`. Una clave que no existe vale 0, falso o «» según con qué se compare.
## Efectos: `clave`, `!clave` (la borra), `clave = valor`, `clave += 1`, `clave -= 1`, `coger:llave`,
## `soltar:llave`, `coger:moneda 3`. Valores en texto: true/false, números, y lo demás texto (comillas opcionales).

## Las estáticas no pueden emitir señales: las emite este objeto.
class Avisos extends RefCounted:
	## Cambia una clave (valor nulo si se borra). Solo si el valor cambia de verdad.
	signal cambiado(clave: String, valor: Variant)
	## Tras `cargar` y `nueva`: todo puede haber cambiado.
	signal cargada()

const VERSION := 1
const _PREFIJO_BOLSA := "bolsa/"
const _PREFIJO_NOMBRE := "nombre/"

static var avisos: Avisos = Avisos.new()
## Dónde se guardan las partidas; las pruebas usan otra.
static var carpeta := "user://partidas"
## Dónde estaba el personaje: {escena, x, y, z, giro}. Se guarda con lo demás; lo rellena otro.
static var sitio := {}

static var _datos := {}
static var _rx_cond: RegEx
static var _rx_efecto: RegEx
static var _rx_bolsa: RegEx


# --- Datos ---

static func poner(clave: String, valor: Variant) -> void:
	if clave == "" or clave.contains(" "):
		push_error("Memoria: clave no válida «%s»" % clave)
		return
	var tipo := _error_de_valor(valor)
	if tipo != "":
		push_error("Memoria: %s no se puede guardar en «%s»" % [tipo, clave])
		return
	var nuevo: Variant = valor.duplicate(true) if valor is Array or valor is Dictionary else valor
	if _datos.has(clave) and _igual(_datos[clave], nuevo):
		return
	_datos[clave] = nuevo
	avisos.cambiado.emit(clave, _copia(nuevo))


static func leer(clave: String, defecto: Variant = null) -> Variant:
	return _copia(_datos[clave]) if _datos.has(clave) else defecto


static func tiene(clave: String) -> bool:
	return _datos.has(clave)


static func borrar(clave: String) -> void:
	if _datos.erase(clave):
		avisos.cambiado.emit(clave, null)


# --- Bolsa ---

static func coger(cosa: String, cuantas := 1) -> void:
	if cosa == "" or cosa.contains(" ") or cuantas < 1:
		push_error("Memoria: no se puede coger %d de «%s»" % [cuantas, cosa])
		return
	_poner_bolsa(cosa, lleva(cosa) + cuantas)


## Falso, sin cambiar nada, si no hay bastantes.
static func soltar(cosa: String, cuantas := 1) -> bool:
	if cuantas < 1:
		push_error("Memoria: no se puede soltar %d de «%s»" % [cuantas, cosa])
		return false
	var hay := lleva(cosa)
	if hay < cuantas:
		return false
	_poner_bolsa(cosa, hay - cuantas)
	return true


static func lleva(cosa: String) -> int:
	var n: Variant = _datos.get(_PREFIJO_BOLSA + cosa, 0)
	return n if n is int else 0


## Una copia: {cosa: cantidad}.
static func bolsa() -> Dictionary:
	var r := {}
	for k: String in _datos:
		if k.begins_with(_PREFIJO_BOLSA) and _datos[k] is int and _datos[k] > 0:
			r[k.substr(_PREFIJO_BOLSA.length())] = _datos[k]
	return r


## El nombre con que se enseña una cosa de la bolsa. Lo apunta `Cogible`; si no lo hay, sale de su clave.
static func nombre_de(cosa: String) -> String:
	var n: Variant = _datos.get(_PREFIJO_NOMBRE + cosa)
	if n is String and n != "":
		return n
	var t := cosa.replace("-", " ").replace("_", " ")
	return t.left(1).to_upper() + t.substr(1)


static func nombrar(cosa: String, nombre: String) -> void:
	poner(_PREFIJO_NOMBRE + cosa, nombre)


static func _poner_bolsa(cosa: String, cantidad: int) -> void:
	var clave := _PREFIJO_BOLSA + cosa
	if cantidad <= 0:
		_datos.erase(clave)
	else:
		_datos[clave] = cantidad
	avisos.cambiado.emit(clave, maxi(cantidad, 0))


# --- Condiciones ---

static func cumple(condicion: String) -> bool:
	var c := _analizar_condicion(condicion)
	if c.has("error"):
		push_error("Memoria: condición «%s»: %s" % [condicion, c.error])
		return false
	var ok: bool
	if c.lleva:
		var n := lleva(c.clave)
		ok = n > 0 if c.op == "" else _comparar(n, c.op, c.valor)
	elif c.op == "":
		ok = _verdadero(_datos.get(c.clave))
	else:
		ok = _comparar(_datos.get(c.clave), c.op, c.valor)
	return not ok if c.negar else ok


## Todas a la vez; sin ninguna, verdadero.
static func cumple_todas(condiciones: PackedStringArray) -> bool:
	for c in condiciones:
		if not cumple(c):
			return false
	return true


## Vacío si la condición está bien escrita.
static func error_de_condicion(texto: String) -> String:
	return _analizar_condicion(texto).get("error", "")


static func _analizar_condicion(texto: String) -> Dictionary:
	if _rx_cond == null:
		_rx_cond = RegEx.create_from_string("^\\s*(!?)\\s*([^\\s=!<>]+)\\s*(?:(==|!=|>=|<=|>|<)\\s*(.+?))?\\s*$")
	var m := _rx_cond.search(texto)
	if m == null:
		return {"error": "no se entiende"}
	var c := {"negar": m.get_string(1) == "!", "clave": m.get_string(2), "op": m.get_string(3), "valor": null, "lleva": false}
	if c.op != "":
		if c.negar:
			return {"error": "no se puede negar y comparar a la vez"}
		if m.get_string(4)[0] in "=<>!":
			return {"error": "operador repetido o mal escrito"}
		c.valor = _valor(m.get_string(4))
	if c.clave.begins_with("lleva:"):
		c.lleva = true
		c.clave = c.clave.substr(6)
		if c.clave == "":
			return {"error": "falta qué cosa se lleva"}
		if c.op != "" and not c.valor is int:
			return {"error": "lleva se compara con un número entero"}
	return c


static func _verdadero(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL: return false
		TYPE_BOOL: return v
		TYPE_INT, TYPE_FLOAT: return v != 0
		_: return not v.is_empty()


static func _es_numero(v: Variant) -> bool:
	return v is int or v is float


static func _comparar(actual: Variant, op: String, valor: Variant) -> bool:
	if actual == null:
		# Lo que no existe vale lo «vacío» del tipo con que se compara.
		actual = 0 if _es_numero(valor) else false if valor is bool else ""
	var iguales: bool = float(actual) == float(valor) if _es_numero(actual) and _es_numero(valor) else typeof(actual) == typeof(valor) and actual == valor
	if op == "==":
		return iguales
	if op == "!=":
		return not iguales
	var ordenable := (_es_numero(actual) and _es_numero(valor)) or (actual is String and valor is String)
	if not ordenable:
		return false
	match op:
		">=": return actual >= valor
		"<=": return actual <= valor
		">": return actual > valor
		_: return actual < valor


## El valor escrito en texto: true/false, número, o texto (con comillas opcionales).
static func _valor(t: String) -> Variant:
	t = t.strip_edges()
	if t.length() >= 2 and (t[0] == "\"" or t[0] == "'") and t[-1] == t[0]:
		return t.substr(1, t.length() - 2)
	if t == "true":
		return true
	if t == "false":
		return false
	if t.is_valid_int():
		return t.to_int()
	if t.is_valid_float() and is_finite(t.to_float()):
		return t.to_float()
	return t


# --- Efectos ---

static func aplicar(efecto: String) -> void:
	var e := _analizar_efecto(efecto)
	if e.has("error"):
		push_error("Memoria: efecto «%s»: %s" % [efecto, e.error])
		return
	match e.tipo:
		"coger": coger(e.clave, e.cuantas)
		"soltar": soltar(e.clave, e.cuantas)
		"borrar": borrar(e.clave)
		"poner": poner(e.clave, e.valor)
		"sumar":
			var actual: Variant = _datos.get(e.clave, 0)
			if not _es_numero(actual):
				push_error("Memoria: efecto «%s»: «%s» no es un número" % [efecto, e.clave])
				return
			poner(e.clave, actual + e.valor)


static func aplicar_todos(efectos: PackedStringArray) -> void:
	for e in efectos:
		aplicar(e)


## Vacío si el efecto está bien escrito.
static func error_de_efecto(texto: String) -> String:
	return _analizar_efecto(texto).get("error", "")


static func _analizar_efecto(texto: String) -> Dictionary:
	if _rx_bolsa == null:
		_rx_bolsa = RegEx.create_from_string("^\\s*(coger|soltar):(\\S*?)(?:\\s+(\\S+))?\\s*$")
		_rx_efecto = RegEx.create_from_string("^\\s*(!?)\\s*([^\\s=!<>]+?)\\s*(?:(\\+=|-=|=)\\s*(.+?))?\\s*$")
	var b := _rx_bolsa.search(texto)
	if b != null:
		var cuantas := 1
		if b.get_string(3) != "":
			if not b.get_string(3).is_valid_int() or b.get_string(3).to_int() < 1:
				return {"error": "la cantidad tiene que ser un entero de 1 en adelante"}
			cuantas = b.get_string(3).to_int()
		if b.get_string(2) == "":
			return {"error": "falta qué cosa"}
		return {"tipo": b.get_string(1), "clave": b.get_string(2), "cuantas": cuantas}
	var m := _rx_efecto.search(texto)
	if m == null:
		return {"error": "no se entiende"}
	var clave := m.get_string(2)
	var op := m.get_string(3)
	if clave.begins_with("lleva:") or clave.begins_with("coger:") or clave.begins_with("soltar:"):
		return {"error": "la bolsa se toca con coger: y soltar:"}
	if m.get_string(1) == "!":
		return {"error": "no se puede negar y asignar a la vez"} if op != "" else {"tipo": "borrar", "clave": clave}
	if op == "":
		return {"tipo": "poner", "clave": clave, "valor": true}
	var texto_valor := m.get_string(4)
	if texto_valor[0] in "=<>!":
		return {"error": "operador repetido o mal escrito"}
	var valor: Variant = _valor(texto_valor)
	if op == "=":
		return {"tipo": "poner", "clave": clave, "valor": valor}
	if not _es_numero(valor):
		return {"error": "%s necesita un número" % op}
	return {"tipo": "sumar", "clave": clave, "valor": valor if op == "+=" else -valor}


# --- Partida ---

## Deja la memoria como al empezar: sin datos, bolsa vacía y sin sitio.
static func nueva() -> void:
	_datos = {}
	sitio = {}
	avisos.cargada.emit()


static func guardar(ranura := 1) -> bool:
	var error := _error_de_valor(sitio)
	if error != "":
		push_error("Memoria: el sitio no se puede guardar (%s)" % error)
		return false
	var archivo := {
		"version": VERSION,
		"fecha": Time.get_datetime_string_from_system(false, true),
		"datos": _codificar(_datos),
		"sitio": _codificar(sitio),
	}
	if DirAccess.make_dir_recursive_absolute(carpeta) != OK:
		push_error("Memoria: no se puede crear %s" % carpeta)
		return false
	var ruta := _ruta(ranura)
	var temporal := ruta + ".tmp"
	var f := FileAccess.open(temporal, FileAccess.WRITE)
	if f == null:
		push_error("Memoria: no se puede escribir %s" % temporal)
		return false
	f.store_string(JSON.stringify(archivo, "\t"))
	var bien := f.get_error() == OK
	f.close()
	if not bien or DirAccess.rename_absolute(temporal, ruta) != OK:
		DirAccess.remove_absolute(temporal)
		push_error("Memoria: no se ha podido guardar %s" % ruta)
		return false
	return true


## Falso, sin tocar lo que hay en memoria, si no existe, no se lee o es de una versión posterior.
static func cargar(ranura := 1) -> bool:
	var ruta := _ruta(ranura)
	if not FileAccess.file_exists(ruta):
		push_warning("Memoria: no hay partida en %s" % ruta)
		return false
	var lector := JSON.new()
	var json: Variant = lector.data if lector.parse(FileAccess.get_file_as_string(ruta)) == OK else null
	if not json is Dictionary or not json.get("version") is float and not json.get("version") is int:
		push_warning("Memoria: %s no se puede leer" % ruta)
		return false
	if json.version > VERSION:
		push_warning("Memoria: %s es de una versión posterior (%s)" % [ruta, json.version])
		return false
	var datos: Variant = _decodificar(json.get("datos"))
	var donde: Variant = _decodificar(json.get("sitio", {}))
	if not datos is Dictionary or not donde is Dictionary:
		push_warning("Memoria: %s está dañada" % ruta)
		return false
	_datos = datos
	sitio = donde
	avisos.cargada.emit()
	return true


static func hay(ranura := 1) -> bool:
	return FileAccess.file_exists(_ruta(ranura))


## Lo que se enseña de una partida sin cargarla: {fecha, escena}. Vacío si no existe o no se puede leer.
static func resumen(ranura := 1) -> Dictionary:
	if not hay(ranura):
		return {}
	var lector := JSON.new()
	if lector.parse(FileAccess.get_file_as_string(_ruta(ranura))) != OK or not lector.data is Dictionary:
		return {}
	var donde: Variant = lector.data.get("sitio")
	return {"fecha": str(lector.data.get("fecha", "")), "escena": str(donde.get("escena", "")) if donde is Dictionary else ""}


static func borrar_partida(ranura := 1) -> void:
	if hay(ranura):
		DirAccess.remove_absolute(_ruta(ranura))


static func _ruta(ranura: int) -> String:
	return "%s/%d.json" % [carpeta, ranura]


## JSON convierte los int en float. Se guardan así: el float entero como {"$float": 2.0} y el int
## que no cabe en un float sin perderse como {"$int": "texto"}; el resto, tal cual.
static func _codificar(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return {"$float": v} if v == floorf(v) else v
		TYPE_INT:
			return {"$int": str(v)} if absi(v) > 9007199254740992 else v
		TYPE_ARRAY:
			return v.map(_codificar)
		TYPE_DICTIONARY:
			var d := {}
			for k: String in v:
				d[k] = _codificar(v[k])
			return d
	return v


## Lo contrario; nulo si algo no cuadra. Un número entero sin marca era un int.
static func _decodificar(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floorf(v) and absf(v) <= 9007199254740992.0 else v
		TYPE_ARRAY:
			var lista := []
			for x: Variant in v:
				var y: Variant = _decodificar(x)
				if y == null and x != null:
					return null
				lista.append(y)
			return lista
		TYPE_DICTIONARY:
			if v.size() == 1 and v.has("$float") and v["$float"] is float:
				return v["$float"]
			if v.size() == 1 and v.has("$int") and v["$int"] is String and v["$int"].is_valid_int():
				return v["$int"].to_int()
			var d := {}
			for k: String in v:
				var y: Variant = _decodificar(v[k])
				if y == null and v[k] != null:
					return null
				d[k] = y
			return d
		TYPE_NIL:
			return null
	return v


# --- Comprobaciones internas ---

## Vacío si se puede guardar; si no, por qué no.
static func _error_de_valor(v: Variant) -> String:
	match typeof(v):
		TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return ""
		TYPE_FLOAT:
			return "" if is_finite(v) else "un número que no es finito"
		TYPE_ARRAY:
			for x: Variant in v:
				var e := _error_de_valor(x)
				if e != "":
					return e
			return ""
		TYPE_DICTIONARY:
			for k: Variant in v:
				if not k is String or k.begins_with("$"):
					return "una clave de diccionario que no es texto o empieza por «$»"
				var e := _error_de_valor(v[k])
				if e != "":
					return e
			return ""
	return "un valor de tipo %s" % type_string(typeof(v))


static func _igual(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Array or a is Dictionary:
		return var_to_str(a) == var_to_str(b)
	return a == b


static func _copia(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else v
