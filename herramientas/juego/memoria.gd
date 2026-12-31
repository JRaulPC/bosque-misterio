extends SceneTree
## Comprueba la Memoria: datos, bolsa, condiciones, efectos y partidas, con una carpeta de pruebas que se borra
## al final. Los errores que provoca a propósito los cuenta (`previstos`) y herramientas/juego.mjs los compara
## con los que salen de verdad. Lo lanza herramientas/juego.mjs.

const CARPETA := "user://partidas-prueba"

var _fallos := 0
var _hechas := 0
var _previstos := 0
var _avisos: Array = []
var _cargadas := 0


func _initialize() -> void:
	Memoria.carpeta = CARPETA
	Memoria.avisos.cambiado.connect(func(c: String, v: Variant) -> void: _avisos.append([c, v]))
	Memoria.avisos.cargada.connect(func() -> void: _cargadas += 1)
	_datos()
	_bolsa()
	_condiciones()
	_efectos()
	_partidas()
	_limpiar()
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> previstos ", _previstos)
	print("> FIN")
	quit(1 if _fallos else 0)


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


## Lo que se espera que cuente como error o aviso de Memoria.
func _previsto(n := 1) -> void:
	_previstos += n


func _avisos_y_vaciar() -> Array:
	var a := _avisos.duplicate()
	_avisos.clear()
	return a


func _datos() -> void:
	Memoria.nueva()
	_ok(not Memoria.tiene("a/b"), "tiene en vacío")
	_ok(Memoria.leer("a/b") == null and Memoria.leer("a/b", 7) == 7, "leer con defecto")
	_avisos.clear()
	Memoria.poner("a/b", 3)
	_ok(Memoria.tiene("a/b") and Memoria.leer("a/b") == 3 and Memoria.leer("a/b") is int, "poner int")
	_ok(_avisos_y_vaciar() == [["a/b", 3]], "poner avisa")
	Memoria.poner("a/b", 3)
	_ok(_avisos.is_empty(), "mismo valor no avisa")
	Memoria.poner("a/b", 3.0)
	_ok(_avisos_y_vaciar() == [["a/b", 3.0]] and Memoria.leer("a/b") is float, "int a float cuenta como cambio")
	Memoria.poner("lista", [1, "dos", [true]])
	Memoria.poner("dic", {"x": 1, "y": {"z": 2.5}})
	_avisos.clear()
	Memoria.poner("lista", [1, "dos", [true]])
	Memoria.poner("dic", {"x": 1, "y": {"z": 2.5}})
	_ok(_avisos.is_empty(), "lista y diccionario iguales no avisan")
	Memoria.poner("lista", [1, "dos", [false]])
	_ok(_avisos.size() == 1, "lista distinta avisa")
	# Se guarda una copia: tocar lo que se leyó o lo que se puso no cambia la memoria.
	var l: Array = Memoria.leer("lista")
	l.append(9)
	_ok(Memoria.leer("lista") == [1, "dos", [false]], "leer devuelve copia")
	var original := [1]
	Memoria.poner("o", original)
	original.append(2)
	_ok(Memoria.leer("o") == [1], "poner guarda copia")
	_avisos.clear()
	Memoria.borrar("a/b")
	_ok(not Memoria.tiene("a/b") and _avisos_y_vaciar() == [["a/b", null]], "borrar avisa con nulo")
	Memoria.borrar("a/b")
	_ok(_avisos.is_empty(), "borrar lo que no hay no avisa")
	# Lo que no se puede guardar.
	_previsto(6)
	Memoria.poner("v", Vector2.ZERO)
	Memoria.poner("n", Node.new())
	Memoria.poner("m", [1, Vector3.ONE])
	Memoria.poner("k", {1: 2})
	Memoria.poner("f", INF)
	Memoria.poner("", 1)
	_ok(not Memoria.tiene("v") and not Memoria.tiene("n") and not Memoria.tiene("m") and not Memoria.tiene("k") and not Memoria.tiene("f") and not Memoria.tiene(""), "tipos no guardables se rechazan")
	_previsto()
	Memoria.poner("con espacio", 1)
	_ok(not Memoria.tiene("con espacio"), "clave con espacio rechazada")
	_previsto()
	Memoria.poner("d", {"$int": 1})
	_ok(not Memoria.tiene("d"), "clave reservada rechazada")


func _bolsa() -> void:
	Memoria.nueva()
	_avisos.clear()
	_ok(Memoria.lleva("llave") == 0 and Memoria.bolsa().is_empty(), "bolsa vacía")
	Memoria.coger("llave")
	Memoria.coger("moneda", 3)
	_ok(Memoria.lleva("llave") == 1 and Memoria.lleva("moneda") == 3, "coger")
	_ok(_avisos_y_vaciar() == [["bolsa/llave", 1], ["bolsa/moneda", 3]], "coger avisa con bolsa/<cosa>")
	Memoria.coger("moneda")
	_ok(Memoria.lleva("moneda") == 4, "coger suma")
	_avisos.clear()
	_ok(not Memoria.soltar("moneda", 5), "soltar de más es falso")
	_ok(Memoria.lleva("moneda") == 4 and _avisos.is_empty(), "soltar de más no cambia ni avisa")
	_ok(not Memoria.soltar("espada"), "soltar lo que no hay")
	_ok(Memoria.soltar("moneda", 4) and Memoria.lleva("moneda") == 0, "soltar todo")
	_ok(_avisos_y_vaciar() == [["bolsa/moneda", 0]], "soltar avisa con 0")
	_ok(not Memoria.bolsa().has("moneda") and Memoria.bolsa() == {"llave": 1}, "bolsa() sin lo que no hay")
	var copia := Memoria.bolsa()
	copia["x"] = 5
	_ok(Memoria.lleva("x") == 0 and Memoria.bolsa() == {"llave": 1}, "bolsa() es copia")
	_ok(Memoria.leer("bolsa/llave") == 1, "la bolsa vive en bolsa/<cosa>")
	_previsto(3)
	Memoria.coger("x", 0)
	Memoria.coger("", 1)
	_ok(not Memoria.soltar("llave", 0), "soltar 0 es falso")
	_ok(Memoria.lleva("llave") == 1, "cantidades malas no cambian nada")


func _condiciones() -> void:
	Memoria.nueva()
	Memoria.poner("sabe/cabina", true)
	Memoria.poner("falso", false)
	Memoria.poner("cero", 0)
	Memoria.poner("vacio", "")
	Memoria.poner("lista", [])
	Memoria.poner("npc/marga/confianza", 5)
	Memoria.poner("dec", 2.5)
	Memoria.poner("nombre", "Marga Díaz")
	Memoria.coger("llave")
	Memoria.coger("moneda", 3)
	var si: Array[String] = ["sabe/cabina", "!falso", "!cero", "!vacio", "!lista", "!no/existe", "!falso", "npc/marga/confianza",
		"npc/marga/confianza == 5", "npc/marga/confianza != 4", "npc/marga/confianza >= 5", "npc/marga/confianza <= 5",
		"npc/marga/confianza > 4", "npc/marga/confianza < 6", "npc/marga/confianza==5", "  npc/marga/confianza  >=  5  ",
		"no/existe == 0", "no/existe >= 0", "no/existe < 1", "no/existe != 3", "no/existe == false", "no/existe == \"\"",
		"dec > 2", "dec == 2.5", "dec < 3", "cero == 0", "cero == 0.0", "sabe/cabina == true", "falso == false",
		"nombre == Marga Díaz", "nombre == \"Marga Díaz\"", "nombre != 'otra'", "nombre > Ana",
		"lleva:llave", "!lleva:espada", "lleva:moneda >= 3", "lleva:moneda == 3", "lleva:moneda > 2", "lleva:moneda < 4",
		"lleva:espada == 0", "lleva:moneda>=3", "lleva:moneda != 2"]
	for c in si:
		_ok(Memoria.cumple(c), "debería cumplirse: " + c)
	var no: Array[String] = ["falso", "cero", "vacio", "lista", "no/existe", "!sabe/cabina", "npc/marga/confianza == 4",
		"npc/marga/confianza != 5", "npc/marga/confianza > 5", "npc/marga/confianza < 5", "no/existe > 0", "no/existe == 1",
		"nombre == Otra", "sabe/cabina == false", "lleva:espada", "!lleva:llave", "lleva:moneda >= 4", "lleva:moneda < 3",
		"nombre == 5", "dec == 2", "cero == \"0\"", "sabe/cabina > 0"]
	for c in no:
		_ok(not Memoria.cumple(c), "no debería cumplirse: " + c)
	# Un texto entre comillas que parece un número o un booleano sigue siendo texto.
	Memoria.poner("t", "true")
	Memoria.poner("n", "5")
	_ok(Memoria.cumple("t == \"true\"") and not Memoria.cumple("t == true"), "comillas: «true» es texto")
	_ok(Memoria.cumple("n == \"5\"") and not Memoria.cumple("n == 5"), "comillas: «5» es texto")
	_ok(Memoria.cumple_todas(PackedStringArray()), "cumple_todas vacía es verdadera")
	_ok(Memoria.cumple_todas(PackedStringArray(["sabe/cabina", "lleva:llave", "npc/marga/confianza >= 5"])), "cumple_todas")
	_ok(not Memoria.cumple_todas(PackedStringArray(["sabe/cabina", "lleva:espada"])), "cumple_todas falla con una")
	var malas: Array[String] = ["", "   ", "!", "== 3", "a ==", "!a == 3", "lleva:", "!lleva:", "lleva:moneda >= x", "lleva:moneda >= 1.5",
		"lleva:moneda == \"a\"", "a = 3", "a === 3", "a >> 3", "a b", "lleva: >= 3"]
	for c in malas:
		_ok(Memoria.error_de_condicion(c) != "", "debería ser una condición mala: «%s»" % c)
	for c in si + no:
		_ok(Memoria.error_de_condicion(c) == "", "debería ser una condición buena: «%s»" % c)
	# Una mala da error con el texto entero y vale falso; con cumple_todas, falso.
	for c in malas:
		_previsto()
		_ok(not Memoria.cumple(c), "cumple de una mala es falso: «%s»" % c)
	_previsto()
	_ok(not Memoria.cumple_todas(PackedStringArray(["sabe/cabina", "a === 3"])), "cumple_todas con una mala es falso")


func _efectos() -> void:
	Memoria.nueva()
	_avisos.clear()
	Memoria.aplicar("sabe/cabina-cortada")
	_ok(Memoria.leer("sabe/cabina-cortada") == true, "clave = true")
	Memoria.aplicar("!sabe/cabina-cortada")
	_ok(not Memoria.tiene("sabe/cabina-cortada"), "!clave la borra")
	Memoria.aplicar("a = 5")
	_ok(Memoria.leer("a") == 5 and Memoria.leer("a") is int, "= int")
	Memoria.aplicar("a=7")
	_ok(Memoria.leer("a") == 7, "= sin espacios")
	Memoria.aplicar("b = 2.5")
	_ok(Memoria.leer("b") == 2.5, "= float")
	Memoria.aplicar("c = false")
	_ok(Memoria.leer("c") == false and Memoria.tiene("c"), "= false guarda false")
	Memoria.aplicar("d = Hola mundo")
	_ok(Memoria.leer("d") == "Hola mundo", "= texto")
	Memoria.aplicar("e = \"true\"")
	_ok(Memoria.leer("e") == "true", "= texto entre comillas")
	Memoria.aplicar("f = 'tres'")
	_ok(Memoria.leer("f") == "tres", "= comillas simples")
	Memoria.aplicar("a += 1")
	_ok(Memoria.leer("a") == 8 and Memoria.leer("a") is int, "+= 1")
	Memoria.aplicar("a -= 3")
	_ok(Memoria.leer("a") == 5, "-= 3")
	Memoria.aplicar("npc/marga/confianza += 2")
	_ok(Memoria.leer("npc/marga/confianza") == 2, "+= sobre lo que no existe parte de 0")
	Memoria.aplicar("nueva-cuenta -= 1")
	_ok(Memoria.leer("nueva-cuenta") == -1, "-= con guion en la clave")
	Memoria.aplicar("cuenta-1-=2")
	_ok(Memoria.leer("cuenta-1") == -2, "-= sin espacios")
	Memoria.aplicar("b += 0.5")
	_ok(Memoria.leer("b") == 3.0 and Memoria.leer("b") is float, "+= float")
	Memoria.aplicar("a += 0.5")
	_ok(Memoria.leer("a") == 5.5, "int += float da float")
	_avisos.clear()
	Memoria.aplicar("coger:llave")
	Memoria.aplicar("coger:moneda 3")
	_ok(Memoria.lleva("llave") == 1 and Memoria.lleva("moneda") == 3, "coger:")
	_ok(_avisos_y_vaciar() == [["bolsa/llave", 1], ["bolsa/moneda", 3]], "coger: avisa")
	Memoria.aplicar("soltar:moneda 2")
	_ok(Memoria.lleva("moneda") == 1, "soltar: con cantidad")
	Memoria.aplicar("soltar:llave")
	_ok(Memoria.lleva("llave") == 0, "soltar:")
	Memoria.aplicar("soltar:espada")
	_ok(Memoria.lleva("espada") == 0, "soltar: lo que no hay no hace nada")
	Memoria.aplicar_todos(PackedStringArray(["x = 1", "x += 1", "coger:vela", "!a"]))
	_ok(Memoria.leer("x") == 2 and Memoria.lleva("vela") == 1 and not Memoria.tiene("a"), "aplicar_todos")
	var buenas: Array[String] = ["a", "!a", "a = 1", "a += 1", "a -= 1", "coger:llave", "soltar:llave", "coger:moneda 3", "x/y = Hola mundo", "a=1", "  a  =  1  "]
	for e in buenas:
		_ok(Memoria.error_de_efecto(e) == "", "debería ser un efecto bueno: «%s»" % e)
	var malas: Array[String] = ["", "  ", "!", "= 3", "a =", "!a = 1", "a == 1", "a >= 1", "a < 1", "a += x", "a += true", "a -= \"1\"", "coger:", "coger:llave 0",
		"coger:llave -1", "coger:llave x", "coger:llave 1.5", "soltar:", "soltar:llave 0", "coger llave", "lleva:llave", "lleva:llave = 1", "coger:llave = 1", "a b", "a = = 3"]
	for e in malas:
		_ok(Memoria.error_de_efecto(e) != "", "debería ser un efecto malo: «%s»" % e)
	# Un efecto malo da error con el texto entero y no cambia nada.
	var antes := Memoria._datos.duplicate(true)
	for e in malas:
		_previsto()
		Memoria.aplicar(e)
	_ok(Memoria._datos == antes, "los efectos malos no cambian nada")
	# Sumar a algo que no es un número: error, sin cambios.
	Memoria.aplicar("t = hola")
	_previsto()
	Memoria.aplicar("t += 1")
	_ok(Memoria.leer("t") == "hola", "+= sobre texto no cambia nada")
	_previsto()
	Memoria.aplicar_todos(PackedStringArray(["y = 1", "y +=", "y += 1"]))
	_ok(Memoria.leer("y") == 2, "aplicar_todos sigue tras uno malo")


func _partidas() -> void:
	Memoria.nueva()
	_cargadas = 0
	_ok(_cargadas == 0 and not Memoria.hay(1), "sin partida al empezar")
	Memoria.poner("entero", 2)
	Memoria.poner("float-entero", 2.0)
	Memoria.poner("float", 2.5)
	Memoria.poner("negativo", -3)
	Memoria.poner("grande", 9007199254740993)
	Memoria.poner("texto", "Ñandú \"con comillas\"\ny línea")
	Memoria.poner("si", true)
	Memoria.poner("no", false)
	Memoria.poner("lista", [1, 2.0, 2.5, "3", true, [4, 5.0], {"a": 6, "b": 7.0}])
	Memoria.poner("dic", {"x": 1, "y": {"z": 2.0, "w": [3]}})
	Memoria.coger("llave")
	Memoria.coger("moneda", 3)
	Memoria.sitio = {"escena": "claro", "x": 1.5, "y": 0.0, "z": -4.0, "giro": 90}
	_ok(Memoria.guardar(), "guardar")
	_ok(Memoria.hay(1) and not Memoria.hay(2), "hay")
	_ok(not FileAccess.file_exists(CARPETA + "/1.json.tmp"), "no queda el temporal")
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(CARPETA + "/1.json"))
	_ok(json is Dictionary and json.version == 1 and str(json.fecha).length() >= 19, "el archivo lleva versión y fecha")
	var antes := Memoria._datos.duplicate(true)
	var sitio_antes := Memoria.sitio.duplicate(true)
	Memoria.nueva()
	_ok(Memoria._datos.is_empty() and Memoria.sitio.is_empty() and _cargadas == 1, "nueva vacía y avisa cargada")
	_ok(Memoria.cargar(), "cargar")
	_ok(_cargadas == 2, "cargar avisa cargada")
	_ok(var_to_str(Memoria._datos) == var_to_str(antes), "los datos vuelven idénticos, con sus tipos")
	_ok(var_to_str(Memoria.sitio) == var_to_str(sitio_antes), "el sitio vuelve idéntico")
	_ok(Memoria.leer("entero") is int and Memoria.leer("float-entero") is float and Memoria.leer("float") is float, "int sigue int y 2.0 sigue float")
	_ok(Memoria.leer("grande") == 9007199254740993 and Memoria.leer("grande") is int, "int enorme sin perder")
	_ok(Memoria.leer("negativo") is int, "negativo sigue int")
	var l: Array = Memoria.leer("lista")
	_ok(l[0] is int and l[1] is float and l[2] is float and l[4] is bool and l[5][0] is int and l[5][1] is float and l[6].a is int and l[6].b is float, "tipos dentro de listas y diccionarios")
	_ok(Memoria.lleva("moneda") == 3 and Memoria.lleva("llave") == 1 and Memoria.bolsa() == {"llave": 1, "moneda": 3}, "la bolsa vuelve")
	_ok(Memoria.sitio.giro is int and Memoria.sitio.y is float, "tipos del sitio")
	_ok(Memoria.cumple("lleva:moneda >= 3") and Memoria.cumple("entero == 2"), "se puede jugar con lo cargado")

	# Segunda ranura, y sobreescribir sin romper.
	Memoria.poner("entero", 99)
	_ok(Memoria.guardar(2) and Memoria.hay(2), "ranura 2")
	Memoria.poner("entero", 100)
	_ok(Memoria.guardar(2), "guardar sobre lo que ya hay")
	_ok(Memoria.cargar(2) and Memoria.leer("entero") == 100, "se carga lo último")
	_ok(Memoria.cargar(1) and Memoria.leer("entero") == 2, "la ranura 1 sigue como estaba")

	# Lo malo no toca lo que hay en memoria.
	Memoria.poner("marca", "intacta")
	var base := var_to_str(Memoria._datos)
	var cargadas := _cargadas
	_previsto()
	_ok(not Memoria.cargar(7), "ranura que no existe")
	var casos := {
		3: "esto no es json {",
		4: "[1, 2, 3]",
		5: "{\"version\": 2, \"fecha\": \"x\", \"datos\": {\"a\": 1}, \"sitio\": {}}",
		6: "{\"fecha\": \"x\", \"datos\": {}, \"sitio\": {}}",
		8: "{\"version\": 1, \"fecha\": \"x\", \"datos\": [1], \"sitio\": {}}",
		9: "{\"version\": 1, \"fecha\": \"x\", \"datos\": {}, \"sitio\": 5}",
		10: "{\"version\": \"1\", \"datos\": {}}",
		11: "",
	}
	for r: int in casos:
		var f := FileAccess.open("%s/%d.json" % [CARPETA, r], FileAccess.WRITE)
		f.store_string(casos[r])
		f.close()
		_previsto()
		_ok(not Memoria.cargar(r), "partida mala %d devuelve falso" % r)
	_ok(var_to_str(Memoria._datos) == base and _cargadas == cargadas and Memoria.leer("marca") == "intacta", "las partidas malas no tocan la memoria")
	# Una de versión anterior que se lee (con enteros sin marca).
	var f := FileAccess.open(CARPETA + "/12.json", FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"fecha\": \"x\", \"datos\": {\"a\": 3, \"b\": 3.5}}")
	f.close()
	_ok(Memoria.cargar(12) and Memoria.leer("a") is int and Memoria.leer("b") == 3.5 and Memoria.sitio.is_empty(), "sin sitio en el archivo, sitio vacío")
	# Un sitio que no se puede guardar.
	Memoria.sitio = {"escena": Vector2.ZERO}
	_previsto()
	_ok(not Memoria.guardar(13) and not Memoria.hay(13), "sitio no guardable: falso y no escribe")
	Memoria.sitio = {}
	Memoria.borrar_partida(1)
	_ok(not Memoria.hay(1) and Memoria.hay(2), "borrar_partida")
	Memoria.borrar_partida(1)
	Memoria.borrar_partida(99)
	_ok(true, "borrar_partida de lo que no hay no falla")


func _limpiar() -> void:
	for f in DirAccess.get_files_at(CARPETA):
		DirAccess.remove_absolute(CARPETA + "/" + f)
	DirAccess.remove_absolute(CARPETA)
	_ok(not DirAccess.dir_exists_absolute(CARPETA), "carpeta de pruebas borrada")
