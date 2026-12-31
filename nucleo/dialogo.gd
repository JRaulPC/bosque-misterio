class_name Dialogo
extends RefCounted
## Una conversación con un NPC: carga y recorre `personajes/<id>/dialogos/<nombre>.json` sin interfaz,
## para poder probarla. Guía del formato: `personajes/DIALOGOS.md`.
##
## Condiciones y efectos son los de `Memoria` (`cumple_todas`, `aplicar_todos`); no hay otro lenguaje.
##
## Cuándo se aplican los efectos de un nodo: al ENTRAR en él, una sola vez por visita, aunque la
## conversación se corte a medias (así lo que se ha oído queda recordado). Las líneas del nodo se
## deciden antes de aplicarlos (sus propios efectos no cambian su texto) y las respuestas, después
## (un nodo puede dar algo y ofrecer una respuesta que lo use). Los de una respuesta, al elegirla.
##
## Recorrido: `empezar()`, y mientras no `acabado()`: `lineas()` y `respuestas()` del nodo actual; con
## respuestas, `elegir(i)`; sin ellas, `seguir()` (va a `a` o acaba).

## Más allá de este número de nodos seguidos sin que nadie elija, se corta (no debería pasar: `errores_de` lo avisa).
const MAX_AUTOMATICOS := 100
## Las teclas 1 a 5 son las que eligen.
const MAX_RESPUESTAS := 5
const _AVISO := "aviso: "
const _RAIZ := ["version", "entradas", "nodos", "provisional", "nota"]
const _ENTRADA := ["si", "nodo", "nota"]
const _NODO := ["lineas", "efectos", "respuestas", "a", "nota"]
const _LINEA := ["texto", "animo", "gesto", "quien", "si", "nota"]
const _RESPUESTA := ["texto", "si", "efectos", "a", "una_vez", "bloqueada", "id", "nota"]

var personaje := ""
## El archivo, sin `.json`.
var nombre := ""
var provisional := false
## El nodo en que está.
var nodo := ""

var _entradas: Array = []
var _nodos: Dictionary = {}
var _acabado := true
var _lineas: Array[Dictionary] = []
var _filas: Array[Dictionary] = []
var _auto := 0


# --- Cargar ---

static func ruta_de(quien: String, archivo: String) -> String:
	return "%s/%s/dialogos/%s.json" % [Personaje.CARPETA, quien, archivo]


## Los diálogos de un personaje, por orden alfabético y sin extensión.
static func lista(quien: String) -> PackedStringArray:
	var r := PackedStringArray()
	var carpeta := "%s/%s/dialogos" % [Personaje.CARPETA, quien]
	if not DirAccess.dir_exists_absolute(carpeta):
		return r
	for f in DirAccess.get_files_at(carpeta):
		if f.get_extension() == "json":
			r.append(f.get_basename())
	r.sort()
	return r


## Nulo si no existe o no se puede leer. Sin nombre, el primero de la carpeta.
static func cargar(quien: String, archivo := "") -> Dialogo:
	if archivo == "":
		var todos := lista(quien)
		if todos.is_empty():
			return null
		archivo = todos[0]
	return desde_ruta(ruta_de(quien, archivo))


static func desde_ruta(ruta: String) -> Dialogo:
	if not FileAccess.file_exists(ruta):
		return null
	return desde_texto(FileAccess.get_file_as_string(ruta), ruta.get_base_dir().get_base_dir().get_file(), ruta.get_file().get_basename())


## Nulo si el texto no es un JSON con forma de diálogo.
static func desde_texto(texto: String, quien := "", archivo := "") -> Dialogo:
	var lector := JSON.new()
	if lector.parse(texto) != OK:
		return null
	return desde_datos(lector.data, quien, archivo) if lector.data is Dictionary else null


static func desde_datos(datos: Dictionary, quien := "", archivo := "") -> Dialogo:
	if not datos.get("entradas") is Array or not datos.get("nodos") is Dictionary:
		return null
	var d := Dialogo.new()
	d.personaje = quien
	d.nombre = archivo
	d.provisional = datos.get("provisional") == true
	d._entradas = datos.entradas
	d._nodos = datos.nodos
	return d


## Un diálogo de un solo nodo con estas líneas (para una frase suelta).
static func de_lineas(quien: String, lineas: Array) -> Dialogo:
	var ls := []
	for l: Variant in lineas:
		ls.append(l if l is Dictionary else {"texto": str(l)})
	return desde_datos({"entradas": [{"nodo": "frase"}], "nodos": {"frase": {"lineas": ls}}}, quien, "frase")


# --- Recorrer ---

## Elige la primera entrada cuyas condiciones se cumplan y entra en su nodo. Falso si ninguna.
func empezar() -> bool:
	_acabado = true
	nodo = ""
	_auto = 0
	for e: Variant in _entradas:
		if e is Dictionary and Memoria.cumple_todas(_textos(e.get("si"))):
			_entrar(str(e.get("nodo", "")))
			break
	return not _acabado


func acabado() -> bool:
	return _acabado


## Las líneas que salen en este nodo: {texto, animo, gesto, quien}; vacíos si no se dicen.
func lineas() -> Array[Dictionary]:
	return _lineas.duplicate(true)


## Lo que se puede responder: {texto, disponible, bloqueada, id, indice}. Una apagada (`bloqueada`) se ve pero no se elige.
func respuestas() -> Array[Dictionary]:
	return _filas.duplicate(true)


## Hay algo que elegir. Si no, el nodo sigue solo con `seguir()`.
func hay_respuestas() -> bool:
	for f in _filas:
		if f.disponible:
			return true
	return false


## Elige una de `respuestas()`. Aplica sus efectos, la recuerda si es de una vez, y va a su nodo o acaba.
func elegir(i: int) -> bool:
	if _acabado or i < 0 or i >= _filas.size() or not _filas[i].disponible:
		return false
	var f := _filas[i]
	var r: Dictionary = (_nodos[nodo].get("respuestas") as Array)[f.indice]
	if r.get("una_vez") == true:
		Memoria.poner(_clave_vez(nodo, r), true)
	Memoria.aplicar_todos(_textos(r.get("efectos")))
	_auto = 0
	_ir(str(r.get("a", "")))
	return true


## Para un nodo sin nada que elegir: va a su `a` o acaba.
func seguir() -> bool:
	if _acabado or hay_respuestas():
		return false
	_auto += 1
	if _auto > MAX_AUTOMATICOS:
		push_warning("Dialogo %s/%s: más de %d nodos seguidos sin que nadie elija; se corta" % [personaje, nombre, MAX_AUTOMATICOS])
		_acabado = true
		return false
	_ir(str(_nodos[nodo].get("a", "")))
	return true


## Corta la conversación aquí. Lo ya aplicado se queda.
func terminar() -> void:
	_acabado = true


func _ir(destino: String) -> void:
	if destino == "":
		_acabado = true
	else:
		_entrar(destino)


func _entrar(destino: String) -> void:
	if not _nodos.get(destino) is Dictionary:
		push_warning("Dialogo %s/%s: no existe el nodo «%s»" % [personaje, nombre, destino])
		_acabado = true
		return
	nodo = destino
	_acabado = false
	var n: Dictionary = _nodos[destino]
	_lineas.clear()
	for l: Variant in n.get("lineas", []) if n.get("lineas") is Array else []:
		var d: Dictionary = l if l is Dictionary else {"texto": str(l)}
		if Memoria.cumple_todas(_textos(d.get("si"))):
			_lineas.append({"texto": str(d.get("texto", "")), "animo": str(d.get("animo", "")), "gesto": str(d.get("gesto", "")), "quien": str(d.get("quien", ""))})
	Memoria.aplicar_todos(_textos(n.get("efectos")))
	_filas.clear()
	var rs: Array = n.get("respuestas") if n.get("respuestas") is Array else []
	for i in rs.size():
		if not rs[i] is Dictionary:
			continue
		var r: Dictionary = rs[i]
		if r.get("una_vez") == true and Memoria.leer(_clave_vez(destino, r), false) == true:
			continue
		var cumple := Memoria.cumple_todas(_textos(r.get("si")))
		var apagada := str(r.get("bloqueada", ""))
		if cumple:
			_filas.append({"texto": str(r.get("texto", "")), "disponible": true, "bloqueada": false, "id": _id(r), "indice": i})
		elif apagada != "":
			_filas.append({"texto": apagada, "disponible": false, "bloqueada": true, "id": _id(r), "indice": i})


## La clave de «ya elegida». Sale del `id` de la respuesta o, si no lo tiene, de su texto, y no del sitio
## que ocupa: reordenar las respuestas no la cambia (cambiar el texto sí; para evitarlo, pon `id`).
func _clave_vez(en: String, r: Dictionary) -> String:
	return "dialogo/%s/%s/%s/%s" % [personaje if personaje != "" else "_", nombre if nombre != "" else "_", en, _id(r)]


static func _id(r: Dictionary) -> String:
	var id := str(r.get("id", ""))
	return id if id != "" else str(r.get("texto", "")).md5_text().substr(0, 10)


static func _textos(v: Variant) -> PackedStringArray:
	var r := PackedStringArray()
	if v is Array:
		for x: Variant in v:
			if x is String:
				r.append(x)
	return r


# --- Revisar ---

## Lo que está mal en un archivo de diálogo, una frase por cosa. Los que empiezan por «aviso:» no impiden
## usarlo; el resto sí. Vacío si está perfecto. Mira nodos que faltan o sobran, condiciones y efectos mal
## escritos, textos vacíos, ánimos y gestos que el personaje no tiene, y bucles de los que no se sale.
static func errores_de(ruta: String) -> PackedStringArray:
	var e := PackedStringArray()
	if not FileAccess.file_exists(ruta):
		e.append("no existe %s" % ruta)
		return e
	var lector := JSON.new()
	if lector.parse(FileAccess.get_file_as_string(ruta)) != OK:
		e.append("no es JSON válido (línea %d): %s" % [lector.get_error_line(), lector.get_error_message()])
		return e
	var datos: Variant = lector.data
	if not datos is Dictionary:
		e.append("tiene que ser un objeto con «entradas» y «nodos»")
		return e
	return _revisar(datos, ruta.get_base_dir().get_base_dir().get_file(), ruta.get_file().get_basename())


## Si algún elemento de `errores_de` es un error y no un aviso.
static func hay_errores(lista_de_errores: PackedStringArray) -> bool:
	for t in lista_de_errores:
		if not t.begins_with(_AVISO):
			return true
	return false


static func _revisar(d: Dictionary, quien: String, archivo: String) -> PackedStringArray:
	var e := PackedStringArray()
	_extra(e, d, _RAIZ, "")
	if d.get("version") != 1 and d.get("version") != 1.0:
		e.append("«version» tiene que ser 1")
	if not d.get("entradas") is Array or (d.entradas as Array).is_empty():
		e.append("«entradas» tiene que ser una lista con al menos una entrada")
	if not d.get("nodos") is Dictionary or (d.nodos as Dictionary).is_empty():
		e.append("«nodos» tiene que ser un objeto con al menos un nodo")
	if e.size() > 0 and (not d.get("entradas") is Array or not d.get("nodos") is Dictionary):
		return e
	var nodos: Dictionary = d.nodos
	var cache := {quien: _animaciones_de(quien)}
	var arcos := {} # nodo -> lista de destinos
	var raices := []
	var hay_libre := false
	for i in (d.entradas as Array).size():
		var en: Variant = d.entradas[i]
		var donde := "entrada %d" % (i + 1)
		if not en is Dictionary:
			e.append("%s: tiene que ser un objeto" % donde)
			continue
		_extra(e, en, _ENTRADA, donde)
		_condiciones(e, en.get("si"), donde)
		hay_libre = hay_libre or _textos(en.get("si")).is_empty()
		var destino := str(en.get("nodo", ""))
		if destino == "" or not nodos.has(destino):
			e.append("%s: el nodo «%s» no existe" % [donde, destino])
		else:
			raices.append(destino)
	if not hay_libre:
		e.append(_AVISO + "ninguna entrada es incondicional: si no se cumple ninguna, no hay conversación")
	for k: Variant in nodos:
		var n := str(k)
		var donde := "nodo «%s»" % n
		if n == "" or n.contains(" ") or n.contains("\t"):
			e.append("%s: el nombre no puede estar vacío ni llevar espacios" % donde)
		if not nodos[k] is Dictionary:
			e.append("%s: tiene que ser un objeto" % donde)
			continue
		var nd: Dictionary = nodos[k]
		_extra(e, nd, _NODO, donde)
		arcos[n] = []
		_efectos(e, nd.get("efectos"), donde)
		if nd.has("lineas") and not nd.lineas is Array:
			e.append("%s: «lineas» tiene que ser una lista" % donde)
		for i in (nd.lineas as Array).size() if nd.get("lineas") is Array else 0:
			var l: Variant = nd.lineas[i]
			var dl := "%s, línea %d" % [donde, i + 1]
			if not l is Dictionary:
				e.append("%s: tiene que ser un objeto" % dl)
				continue
			_extra(e, l, _LINEA, dl)
			if not l.get("texto") is String or str(l.texto).strip_edges() == "":
				e.append("%s: falta el texto" % dl)
			_condiciones(e, l.get("si"), dl)
			var quien_l := str(l.get("quien", "")) if str(l.get("quien", "")) != "" else quien
			if not cache.has(quien_l):
				cache[quien_l] = _animaciones_de(quien_l)
			if not FileAccess.file_exists("%s/%s/ficha.json" % [Personaje.CARPETA, quien_l]):
				e.append("%s: no existe el personaje «%s»" % [dl, quien_l])
				continue
			var animo := str(l.get("animo", ""))
			if animo != "" and animo != "neutro" and animo not in _animos_de(quien_l):
				e.append("%s%s: «%s» no tiene imagen para el ánimo «%s» (se verá el neutro)" % [_AVISO, dl, quien_l, animo])
			var gesto := str(l.get("gesto", ""))
			if gesto != "" and cache[quien_l] is PackedStringArray and gesto not in cache[quien_l]:
				e.append("%s%s: «%s» no sabe hacer el gesto «%s»" % [_AVISO, dl, quien_l, gesto])
		if nd.has("a") and not nd.a is String:
			e.append("%s: «a» tiene que ser el nombre de un nodo" % donde)
		elif str(nd.get("a", "")) != "":
			if not nodos.has(nd.a):
				e.append("%s: «a» apunta a «%s», que no existe" % [donde, nd.a])
			else:
				arcos[n].append(nd.a)
		if nd.has("respuestas") and not nd.respuestas is Array:
			e.append("%s: «respuestas» tiene que ser una lista" % donde)
		var claves := {}
		var rs: Array = nd.get("respuestas") if nd.get("respuestas") is Array else []
		if rs.size() > MAX_RESPUESTAS:
			e.append("%s%s tiene %d respuestas: las teclas 1 a %d solo llegan a las primeras (con condiciones pueden salir menos)" % [_AVISO, donde, rs.size(), MAX_RESPUESTAS])
		for i in rs.size():
			var r: Variant = rs[i]
			var dr := "%s, respuesta %d" % [donde, i + 1]
			if not r is Dictionary:
				e.append("%s: tiene que ser un objeto" % dr)
				continue
			_extra(e, r, _RESPUESTA, dr)
			if not r.get("texto") is String or str(r.texto).strip_edges() == "":
				e.append("%s: falta el texto" % dr)
			if r.has("bloqueada") and (not r.bloqueada is String or str(r.bloqueada).strip_edges() == ""):
				e.append("%s: «bloqueada» tiene que ser un texto que no esté vacío" % dr)
			if r.has("una_vez") and not r.una_vez is bool:
				e.append("%s: «una_vez» tiene que ser verdadero o falso" % dr)
			if r.has("id") and (not r.id is String or str(r.id) == "" or str(r.id).contains(" ")):
				e.append("%s: «id» tiene que ser un texto sin espacios" % dr)
			_condiciones(e, r.get("si"), dr)
			_efectos(e, r.get("efectos"), dr)
			var clave := _id(r)
			if claves.has(clave):
				e.append("%s: repite la respuesta %d (mismo texto o mismo «id»): una_vez las confundiría" % [dr, claves[clave]])
			claves[clave] = i + 1
			if r.has("a") and not r.a is String:
				e.append("%s: «a» tiene que ser el nombre de un nodo" % dr)
			elif str(r.get("a", "")) != "":
				if not nodos.has(r.a):
					e.append("%s: «a» apunta a «%s», que no existe" % [dr, r.a])
				else:
					arcos[n].append(r.a)
	# A qué nodos se llega.
	var vistos := {}
	var pila: Array = raices.duplicate()
	while not pila.is_empty():
		var x: String = pila.pop_back()
		if vistos.has(x) or not arcos.has(x):
			continue
		vistos[x] = true
		pila.append_array(arcos[x])
	for k: Variant in nodos:
		if not vistos.has(str(k)) and nodos[k] is Dictionary:
			e.append("nodo «%s»: no se llega a él desde ninguna entrada" % k)
	# Bucles sin nadie que elija: nodos sin respuestas que se llevan unos a otros.
	var en_bucle := {}
	for k: Variant in nodos:
		var n := str(k)
		var camino := {}
		var x := n
		while nodos.get(x) is Dictionary and not _tiene_respuestas(nodos[x]) and str(nodos[x].get("a", "")) != "" and nodos.has(nodos[x].a) and not camino.has(x):
			camino[x] = true
			x = nodos[x].a
		if camino.has(x) and nodos.get(x) is Dictionary and not _tiene_respuestas(nodos[x]):
			en_bucle[n] = true
	for n: String in en_bucle:
		e.append("nodo «%s»: está en un bucle de nodos sin respuestas del que no se sale" % n)
	# Nodos desde los que no se puede acabar nunca (con respuestas que siempre vuelven).
	var cierra := {}
	var cambio := true
	while cambio:
		cambio = false
		for k: Variant in nodos:
			var n := str(k)
			if cierra.has(n) or not nodos[k] is Dictionary:
				continue
			var nd: Dictionary = nodos[k]
			var rs: Array = nd.get("respuestas") if nd.get("respuestas") is Array else []
			var sale := str(nd.get("a", "")) == "" and rs.is_empty()
			sale = sale or (str(nd.get("a", "")) != "" and cierra.has(str(nd.a)))
			for r: Variant in rs:
				if r is Dictionary:
					sale = sale or str(r.get("a", "")) == "" or cierra.has(str(r.a))
			if sale:
				cierra[n] = true
				cambio = true
	for k: Variant in nodos:
		if nodos[k] is Dictionary and not cierra.has(str(k)) and not en_bucle.has(str(k)):
			e.append("nodo «%s»: ninguna respuesta lleva a un final: la conversación no acaba" % k)
	return e


static func _tiene_respuestas(n: Dictionary) -> bool:
	return n.get("respuestas") is Array and not (n.respuestas as Array).is_empty()


static func _extra(e: PackedStringArray, d: Dictionary, permitidos: Array, donde: String) -> void:
	for k: Variant in d:
		if str(k) not in permitidos:
			e.append("%s%s: campo desconocido «%s»" % [_AVISO, donde if donde != "" else "raíz", k])


static func _condiciones(e: PackedStringArray, v: Variant, donde: String) -> void:
	if v == null:
		return
	if not v is Array:
		e.append("%s: «si» tiene que ser una lista de condiciones" % donde)
		return
	for c: Variant in v:
		if not c is String:
			e.append("%s: una condición no es texto" % donde)
		else:
			var m := Memoria.error_de_condicion(c)
			if m != "":
				e.append("%s: condición «%s»: %s" % [donde, c, m])


static func _efectos(e: PackedStringArray, v: Variant, donde: String) -> void:
	if v == null:
		return
	if not v is Array:
		e.append("%s: «efectos» tiene que ser una lista" % donde)
		return
	for c: Variant in v:
		if not c is String:
			e.append("%s: un efecto no es texto" % donde)
		else:
			var m := Memoria.error_de_efecto(c)
			if m != "":
				e.append("%s: efecto «%s»: %s" % [donde, c, m])


## Los ánimos con imagen en `hablar/`.
static func _animos_de(quien: String) -> PackedStringArray:
	var r := PackedStringArray()
	var carpeta := "%s/%s/hablar" % [Personaje.CARPETA, quien]
	if not DirAccess.dir_exists_absolute(carpeta):
		return r
	for f in DirAccess.get_files_at(carpeta):
		if f.get_extension() in ["png", "jpg", "webp"]:
			r.append(f.get_basename())
	return r


## Las animaciones de su modelo; nulo si no tiene o no se puede leer.
static func _animaciones_de(quien: String) -> Variant:
	var ruta := Personaje.ruta_modelo(quien)
	if not ResourceLoader.exists(ruta):
		return null
	var m: Node = (load(ruta) as PackedScene).instantiate()
	var a := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var r := PackedStringArray()
	if a:
		for n in a.get_animation_list():
			if n != "RESET":
				r.append(n)
	m.free()
	return r
