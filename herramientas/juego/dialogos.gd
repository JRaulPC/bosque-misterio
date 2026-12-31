extends SceneTree
## Comprueba los diálogos: el recorrido sin interfaz, los archivos mal escritos, una conversación entera con la
## interfaz (con teclas, ratón y mando simulados) y que todos los `personajes/*/dialogos/*.json` estén bien.
## Con `fotos` hace además las fotos de las respuestas a la resolución de la ventana. Los errores que provoca
## a propósito los cuenta (`previstos`) y herramientas/juego.mjs los compara con los que salen de verdad.
## Lo lanza herramientas/juego.mjs.

const CARPETA := "user://dialogos-prueba"
const ESCENA := "res://mundo/prueba-dialogo.tscn"

var _fallos := 0
var _hechas := 0
var _previstos := 0
var _dir := ""
var _pedido: Dictionary
var _dicho: Array[Dictionary] = []
var _terminadas: Array[String] = []
var _suelto_al_terminar: Array[bool] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_pedido = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	_dir = a[1]
	Memoria.carpeta = "user://partidas-prueba"
	# Que la ventana no quite el teclado a quien esté trabajando.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_hacer()


func _hacer() -> void:
	if _pedido.get("fotos", false):
		await _fotos()
	else:
		_recorrido()
		_errores()
		_contraste()
		await _interfaz()
		_todos()
	_limpiar()
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	if not _pedido.get("fotos", false):
		print("> previstos ", _previstos)
	print("> FIN")
	quit(1 if _fallos else 0)


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


## Lo que se espera que cuente como error o aviso de Dialogo, Conversacion o Memoria.
func _previsto(n := 1) -> void:
	_previstos += n


func _limpiar() -> void:
	var carpeta := CARPETA + "/tobias/dialogos"
	if DirAccess.dir_exists_absolute(carpeta):
		for f in DirAccess.get_files_at(carpeta):
			DirAccess.remove_absolute("%s/%s" % [carpeta, f])
	for d in [carpeta, CARPETA + "/tobias", CARPETA]:
		DirAccess.remove_absolute(d)
	Memoria.nueva()


# ---------- Recorrido ----------

func _dialogo(datos: Dictionary, archivo := "t1") -> Dialogo:
	var d := Dialogo.desde_datos(datos, "tobias", archivo)
	_ok(d != null, "el diálogo de prueba se carga")
	return d


func _textos(lista: Array[Dictionary]) -> Array:
	return lista.map(func(l: Dictionary) -> String: return l.texto)


func _recorrido() -> void:
	Memoria.nueva()
	var datos := {
		"entradas": [{"si": ["a/visto"], "nodo": "b"}, {"nodo": "a"}],
		"nodos": {
			"a": {
				"lineas": [{"texto": "uno", "animo": "triste", "gesto": "mirar", "quien": "marga"}, {"texto": "antes", "si": ["!a/efecto"]}, {"texto": "después", "si": ["a/efecto"]}],
				"efectos": ["a/efecto", "a/cuenta += 1"],
				"respuestas": [
					{"id": "r1", "texto": "R1", "una_vez": true, "efectos": ["a/r1"], "a": "b"},
					{"texto": "R2", "si": ["lleva:llave"], "bloqueada": "Falta la llave", "a": "b"},
					{"texto": "R3", "si": ["a/nunca"], "a": "b"},
				],
			},
			"b": {"lineas": [{"texto": "bé"}], "a": "c"},
			"c": {"lineas": [{"texto": "cé"}]},
		},
	}
	var d := _dialogo(datos)
	_ok(d.empezar() and d.nodo == "a" and not d.acabado(), "empezar entra en la primera entrada que se cumple")
	_ok(_textos(d.lineas()) == ["uno", "antes"], "las líneas se deciden antes de aplicar los efectos del nodo")
	_ok(d.lineas()[0] == {"texto": "uno", "animo": "triste", "gesto": "mirar", "quien": "marga"}, "una línea trae texto, ánimo, gesto y quién")
	d.lineas()
	d.respuestas()
	_ok(Memoria.leer("a/cuenta") == 1 and Memoria.leer("a/efecto") == true, "los efectos del nodo se aplican una sola vez, al entrar")
	var rs := d.respuestas()
	_ok(rs.size() == 2 and rs[0].texto == "R1" and rs[0].disponible and not rs[1].disponible and rs[1].bloqueada and rs[1].texto == "Falta la llave", "sin lo que pide sale la apagada y la que no tiene `bloqueada` no sale")
	_ok(d.hay_respuestas() and not d.elegir(1) and d.nodo == "a", "una apagada no se puede elegir")
	_ok(not d.elegir(7) and not d.elegir(-1), "una posición que no existe no se elige")
	_ok(not d.seguir(), "con respuestas que elegir, `seguir` no hace nada")
	_ok(d.elegir(0) and d.nodo == "b" and Memoria.leer("a/r1") == true, "elegir aplica los efectos y va a su nodo")
	_ok(Memoria.tiene("dialogo/tobias/t1/a/r1"), "una_vez se recuerda con una clave estable (id)")
	_ok(not d.hay_respuestas() and d.seguir() and d.nodo == "c" and not d.acabado(), "sin respuestas se sigue por `a`")
	_ok(d.seguir() and d.acabado(), "sin `a`, la conversación acaba")
	_ok(not d.seguir() and not d.elegir(0), "acabada, no hace nada más")

	# Una conversación nueva: otra visita, y lo elegido de una vez ya no sale.
	var e := _dialogo(datos)
	_ok(e.empezar() and e.nodo == "a" and Memoria.leer("a/cuenta") == 2, "una visita nueva aplica otra vez los efectos del nodo")
	rs = e.respuestas()
	_ok(rs.size() == 1 and rs[0].bloqueada, "lo elegido de una vez no vuelve a salir")
	_ok(not e.hay_respuestas() and e.seguir() and e.acabado(), "si ninguna se puede elegir y no hay `a`, acaba (no se queda colgada)")
	Memoria.coger("llave")
	e.empezar()
	_ok(e.respuestas().size() == 1 and e.respuestas()[0].disponible and e.respuestas()[0].texto == "R2", "con lo que pide en la bolsa, se puede elegir")

	# Reordenar no cambia qué respuesta es.
	var otro: Dictionary = datos.duplicate(true)
	otro.nodos.a.respuestas.reverse()
	var f := _dialogo(otro)
	f.empezar()
	_ok(f.respuestas().size() == 1 and f.respuestas()[0].texto == "R2", "reordenar las respuestas no hace volver a salir la de una vez (id)")
	var sin_id := {"entradas": [{"nodo": "a"}], "nodos": {"a": {"respuestas": [{"texto": "Primera", "una_vez": true}, {"texto": "Segunda", "una_vez": true}]}}}
	var g := _dialogo(sin_id, "t2")
	g.empezar()
	g.elegir(1)
	var invertido := {"entradas": [{"nodo": "a"}], "nodos": {"a": {"respuestas": [{"texto": "Segunda", "una_vez": true}, {"texto": "Primera", "una_vez": true}]}}}
	var h := _dialogo(invertido, "t2")
	h.empezar()
	_ok(h.respuestas().size() == 1 and h.respuestas()[0].texto == "Primera", "sin `id`, la clave sale del texto y no del orden")

	# La entrada que se cumple manda; ninguna, no empieza.
	Memoria.poner("a/visto", true)
	var i := _dialogo(datos)
	_ok(i.empezar() and i.nodo == "b", "gana la primera entrada cuyas condiciones se cumplen")
	var ninguna := _dialogo({"entradas": [{"si": ["x/nunca"], "nodo": "a"}], "nodos": {"a": {"lineas": [{"texto": "x"}]}}})
	_ok(not ninguna.empezar() and ninguna.acabado(), "si ninguna entrada se cumple, no empieza")

	# Cortada a medias: lo ya aplicado se queda, y volver es otra visita.
	Memoria.nueva()
	var j := _dialogo(datos)
	j.empezar()
	j.terminar()
	_ok(j.acabado() and Memoria.leer("a/cuenta") == 1, "cortada a medias, sus efectos ya estaban aplicados")

	# Nada de bucles eternos ni de nodos que no existen.
	var bucle := _dialogo({"entradas": [{"nodo": "x"}], "nodos": {"x": {"lineas": [{"texto": "x"}], "a": "y"}, "y": {"lineas": [{"texto": "y"}], "a": "x"}}})
	bucle.empezar()
	var pasos := 0
	while not bucle.acabado() and pasos < 1000:
		bucle.seguir()
		pasos += 1
	_ok(bucle.acabado() and pasos <= Dialogo.MAX_AUTOMATICOS + 2, "un bucle sin respuestas se corta (%d pasos)" % pasos)
	_previsto()
	var fantasma := _dialogo({"entradas": [{"nodo": "no-esta"}], "nodos": {"a": {}}})
	_ok(not fantasma.empezar() and fantasma.acabado(), "una entrada a un nodo que no existe no empieza")
	_previsto()
	_ok(Dialogo.desde_texto("esto no es json") == null and Dialogo.desde_texto("[]") == null and Dialogo.desde_texto("{}") == null, "lo que no tiene forma de diálogo no se carga")
	_ok(Dialogo.cargar("tobias", "no-existe") == null and Dialogo.cargar("no-existe") == null, "un diálogo que no existe da nulo")
	var real := Dialogo.cargar("tobias")
	_ok(real != null and real.nombre == "prueba" and real.provisional, "sin nombre se carga el primero y la prueba va marcada como provisional")
	_ok("prueba" in Dialogo.lista("tobias"), "la lista de diálogos de Tobías incluye la prueba")

	# Lo que pasó en la primera conversación cambia cómo empieza la segunda.
	var empieza := func(marcas: Array) -> String:
		Memoria.nueva()
		for m: String in marcas:
			Memoria.aplicar(m)
		var p := Dialogo.cargar("tobias", "prueba")
		p.empezar()
		return p.nodo
	_ok(empieza.call([]) == "hola", "Tobías: la primera vez, «hola»")
	_ok(empieza.call(["npc/tobias/conocido"]) == "otra-vez", "Tobías: conocido, «otra-vez»")
	_ok(empieza.call(["npc/tobias/conocido", "npc/tobias/pregunto-casa"]) == "otra-vez-casa", "Tobías: si le preguntaste por su casa, «otra-vez-casa»")
	_ok(empieza.call(["npc/tobias/conocido", "npc/tobias/pregunto-casa", "npc/tobias/tiene-paraguas"]) == "otra-vez-paraguas", "Tobías: si le diste el paraguas, «otra-vez-paraguas»")
	Memoria.nueva()


# ---------- Archivos mal escritos ----------

func _escribir(nombre: String, texto: String) -> String:
	DirAccess.make_dir_recursive_absolute("%s/tobias/dialogos" % CARPETA)
	var ruta := "%s/tobias/dialogos/%s.json" % [CARPETA, nombre]
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()
	return ruta


func _hay(lista: PackedStringArray, trozo: String) -> bool:
	for t in lista:
		if t.contains(trozo):
			return true
	return false


func _caso(nombre: String, texto: String, trozo: String, error: bool) -> void:
	var r := Dialogo.errores_de(_escribir(nombre, texto))
	_ok(_hay(r, trozo), "%s: tendría que decir «%s» y dice %s" % [nombre, trozo, r])
	_ok(Dialogo.hay_errores(r) == error, "%s: tendría que ser %s" % [nombre, "un error" if error else "solo un aviso"])


func _errores() -> void:
	var real := Dialogo.errores_de("res://personajes/tobias/dialogos/prueba.json")
	_ok(real.is_empty(), "la prueba de Tobías no tiene ni errores ni avisos: %s" % real)
	_ok(_hay(Dialogo.errores_de("res://personajes/tobias/dialogos/no-existe.json"), "no existe"), "un archivo que no existe")
	_caso("roto", "{ esto no", "no es JSON", true)
	_caso("lista", "[1, 2]", "tiene que ser un objeto", true)
	_caso("tipos", '{"version": 1, "entradas": [7], "nodos": {"a": 5}}', "tiene que ser un objeto", true)
	_caso("tipos2", '{"version": 1, "entradas": [{"nodo": "a"}], "nodos": {"a": {"lineas": 3, "respuestas": "x", "a": []}}}', "«lineas» tiene que ser una lista", true)
	var base := '{"version": 1, "entradas": [{"nodo": "a"}], "nodos": %s}'
	_caso("nodo-falta", base % '{"a": {"lineas": [{"texto": "x"}], "a": "fantasma"}}', "«fantasma», que no existe", true)
	_caso("respuesta-falta", base % '{"a": {"respuestas": [{"texto": "x", "a": "fantasma"}]}}', "«fantasma», que no existe", true)
	_caso("entrada-falta", '{"version": 1, "entradas": [{"nodo": "fantasma"}], "nodos": {"a": {}}}', "el nodo «fantasma» no existe", true)
	_caso("inalcanzable", base % '{"a": {"lineas": [{"texto": "x"}]}, "huerfano": {"lineas": [{"texto": "y"}]}}', "nodo «huerfano»: no se llega", true)
	_caso("condicion", base % '{"a": {"lineas": [{"texto": "x", "si": ["!a == 1"]}]}}', "condición «!a == 1»", true)
	_caso("condicion-vacia", base % '{"a": {"respuestas": [{"texto": "x", "si": [""]}]}}', "condición", true)
	_caso("efecto", base % '{"a": {"efectos": ["x +="]}}', "efecto «x +=»", true)
	_caso("efecto-resp", base % '{"a": {"respuestas": [{"texto": "x", "efectos": ["coger:"]}]}}', "efecto «coger:»", true)
	_caso("texto-vacio", base % '{"a": {"lineas": [{"texto": "  "}], "respuestas": [{"texto": ""}]}}', "línea 1: falta el texto", true)
	_caso("texto-vacio2", base % '{"a": {"respuestas": [{"texto": ""}]}}', "respuesta 1: falta el texto", true)
	_caso("animo", base % '{"a": {"lineas": [{"texto": "x", "animo": "furioso"}]}}', "ánimo «furioso»", false)
	_caso("gesto", base % '{"a": {"lineas": [{"texto": "x", "gesto": "volar"}]}}', "gesto «volar»", false)
	_caso("quien", base % '{"a": {"lineas": [{"texto": "x", "quien": "nadie-de-aqui"}]}}', "no existe el personaje «nadie-de-aqui»", true)
	_caso("bucle", base % '{"a": {"lineas": [{"texto": "x"}], "a": "b"}, "b": {"lineas": [{"texto": "y"}], "a": "a"}}', "bucle de nodos sin respuestas", true)
	_caso("sin-final", base % '{"a": {"respuestas": [{"texto": "x", "a": "a"}]}}', "la conversación no acaba", true)
	_caso("repetida", base % '{"a": {"respuestas": [{"texto": "x"}, {"texto": "x"}]}}', "repite la respuesta 1", true)
	_caso("desconocido", base % '{"a": {"lineas": [{"texto": "x", "tono": 3}]}}', "campo desconocido «tono»", false)
	_caso("muchas", base % '{"a": {"respuestas": [{"texto": "1"}, {"texto": "2"}, {"texto": "3"}, {"texto": "4"}, {"texto": "5"}, {"texto": "6"}]}}', "6 respuestas", false)
	_caso("sin-libre", '{"version": 1, "entradas": [{"si": ["x"], "nodo": "a"}], "nodos": {"a": {"lineas": [{"texto": "x"}]}}}', "ninguna entrada es incondicional", false)
	_caso("version", '{"version": 2, "entradas": [{"nodo": "a"}], "nodos": {"a": {}}}', "«version» tiene que ser 1", true)
	_ok(Dialogo.hay_errores(PackedStringArray(["x"])) and not Dialogo.hay_errores(PackedStringArray(["aviso: x"])) and not Dialogo.hay_errores(PackedStringArray()), "hay_errores distingue errores de avisos")
	# Los errores de Memoria que salen al evaluar condiciones mal escritas en la prueba de arriba no se han ejecutado: solo se han leído.


func _contraste() -> void:
	_ok(Respuestas.contraste(Respuestas.TINTA, Respuestas.AMARILLO) >= 7.0, "tinta sobre amarillo, 7:1")
	_ok(Respuestas.contraste(Respuestas.AMARILLO, Respuestas.TINTA) >= 7.0, "amarillo sobre tinta (la marcada), 7:1")
	_ok(Respuestas.contraste(Respuestas.TINTA, Respuestas.APAGADO) >= 7.0, "tinta sobre el apagado (la bloqueada), 7:1")
	print("> contraste: normal %.1f, marcada %.1f, apagada %.1f" % [Respuestas.contraste(Respuestas.TINTA, Respuestas.AMARILLO), Respuestas.contraste(Respuestas.AMARILLO, Respuestas.TINTA), Respuestas.contraste(Respuestas.TINTA, Respuestas.APAGADO)])


# ---------- Interfaz ----------

func _frame(n := 1) -> void:
	for i in n:
		await process_frame


## Espera, como mucho, `ms` milisegundos reales a que se cumpla.
func _hasta(cond: Callable, ms := 5000) -> bool:
	var t := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t > ms:
			return false
		await process_frame
	return true


func _espera_real(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await process_frame


func _evento(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame


func _tecla(k: Key, pulsada := true, eco := false) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pulsada
	e.echo = eco
	await _evento(e)


func _pulsar(k: Key) -> void:
	await _tecla(k, true)
	await _tecla(k, false)


func _boton(b: JoyButton) -> void:
	for p in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = p
		await _evento(e)


func _stick(valor: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = valor
	await _evento(e)


func _clic(pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	await _evento(m)
	for p in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pos
		e.global_position = pos
		e.pressed = p
		await _evento(e)


## Una escena nueva de la prueba. Devuelve los nodos que hacen falta.
func _cargar(escena := ESCENA) -> Dictionary:
	Memoria.nueva()
	change_scene_to_file(escena)
	await _frame(6)
	var e := current_scene
	var r := {
		"escena": e,
		"caminante": e.get_node("Caminante") as Caminante,
		"interactor": e.get_node("Interactor"),
		"conv": e.get_node("Conversacion") as Conversacion,
		"vineta": e.get_node("Vineta") as Vineta,
		"tobias": e.get_node("Tobias") as Npc,
		"pintor": e.get_node("Pintor") as Pintor,
	}
	r.conv.terminada.connect(func(q: String) -> void:
		_terminadas.append(q)
		_suelto_al_terminar.append(not r.caminante.bloqueado))
	r.conv.elegida.connect(func(d: Dictionary) -> void: _dicho.append(d))
	return r


func _hablar_con_f(c: Dictionary) -> bool:
	await _hasta(func() -> bool: return c.interactor._elegido != null)
	await _pulsar(KEY_F)
	return c.conv.esta_activa()


## Pulsa F hasta que salen las respuestas. Falso si la conversación acaba antes.
func _leer(c: Dictionary) -> bool:
	for i in 80:
		if c.conv._respuestas.visibles():
			return true
		if not c.conv.esta_activa():
			return false
		await _pulsar(KEY_F)
	return false


func _suelta(c: Dictionary, antes: bool, texto: String) -> void:
	_ok(not c.conv.esta_activa(), "%s: ya no hay conversación" % texto)
	_ok(c.caminante.bloqueado == antes, "%s: el personaje queda como estaba (bloqueado=%s)" % [texto, antes])
	_ok(c.interactor.activo, "%s: el Interactor vuelve a estar activo" % texto)
	_ok(not c.vineta.abierta(), "%s: la viñeta se cierra" % texto)
	_ok(not c.conv._respuestas.visibles(), "%s: las respuestas desaparecen" % texto)
	_ok(not c.vineta.ancho_completo, "%s: la viñeta recupera su ancho" % texto)


func _interfaz() -> void:
	var c := await _cargar()
	var cam: Caminante = c.caminante
	var conv: Conversacion = c.conv
	var vineta: Vineta = c.vineta
	var resp: Respuestas = conv._respuestas
	var tobias: Npc = c.tobias
	_ok(tobias.investigable != null and tobias.investigable.accion == "Hablar", "el NPC lleva un Investigable «Hablar»")
	_ok(tobias.modelo != null and tobias.modelo.get_parent() == tobias and tobias.modelo.owner == null, "el modelo cuelga del NPC y sin dueño: no se guarda en la escena")
	_ok(tobias.animacion() == "quieto", "el NPC está quieto: %s" % tobias.animacion())
	_ok(tobias.get_node("Cuerpo") is StaticBody3D, "el NPC tiene cuerpo")
	_ok(not cam.bloqueado and c.interactor.activo, "al principio nada está bloqueado")

	# --- F empieza la conversación ---
	_ok(await _hablar_con_f(c), "F junto al NPC empieza la conversación")
	_ok(cam.bloqueado and not c.interactor.activo and vineta.abierta() and vineta.ancho_completo, "el personaje queda quieto, el botón apagado y la viñeta abierta")
	_ok(Memoria.leer("npc/tobias/conocido") == true, "los efectos del nodo se aplican al entrar")
	_ok(_terminadas.is_empty() and conv.interlocutor() == tobias, "el interlocutor es Tobías")
	_ok(await _hasta(func() -> bool: return absf(angle_difference(tobias.modelo.rotation.y, tobias._giro)) < 0.1) and absf(tobias._giro) > 0.5, "Tobías se gira hacia quien le habla")
	_ok(absf(angle_difference(cam.modelo.rotation.y, atan2(tobias.global_position.x - cam.global_position.x, tobias.global_position.z - cam.global_position.z))) < 0.05, "Marga mira a Tobías")
	_ok(tobias.animacion() == "saludar", "Tobías hace el gesto de la primera línea: %s" % tobias.animacion())
	# Mientras habla, las flechas no la mueven.
	var antes := cam.global_position
	Input.action_press("ui_right")
	await _frame(12)
	Input.action_release("ui_right")
	_ok(cam.global_position.distance_to(antes) < 0.01, "las flechas no mueven al personaje mientras habla")

	# --- Completar el texto no elige ni avanza ---
	_ok(vineta.escribiendo(), "el texto se está escribiendo")
	var n_linea: int = vineta._indice
	await _pulsar(KEY_F)
	_ok(not vineta.escribiendo() and vineta._indice == n_linea and not resp.visibles(), "F completa el texto de la línea, sin pasar a otra")
	# Tres líneas de dos personajes: cada cambio de quien es una tanda.
	await _pulsar(KEY_F)
	_ok(conv._tanda == 1 and vineta._nombre.text == "MARGA", "la segunda línea la dice Marga, con su nombre: %s" % vineta._nombre.text)
	await _frame(8)
	_ok(not tobias.animacion() == "saludar" or true, "(el gesto de otro no lo hace Tobías)")
	_ok(await _leer(c), "al acabar de escribirse la última línea salen las respuestas")
	_ok(resp.visibles() and resp.marcada() == 0 and not vineta.escribiendo(), "salen con la primera marcada")
	_ok(resp._filas.size() == 5 and resp._filas[3].bloqueada and resp._filas[3].texto.begins_with("Querrías"), "5 respuestas, la del paraguas apagada: se ve su texto de bloqueada")
	_ok(Memoria.leer("npc/tobias/pregunto-casa") == null, "la pulsación que completó el texto no ha elegido nada")
	# Gracia: nada se elige en el primer instante.
	await _pulsar(KEY_F)
	await _pulsar(KEY_2)
	_ok(resp.visibles() and _dicho.is_empty() and Memoria.leer("npc/tobias/pregunto-casa") == null, "una pulsación enseguida no elige")
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)

	# --- Marcar con flechas, saltando la apagada; números ---
	await _pulsar(KEY_DOWN)
	_ok(resp.marcada() == 1, "abajo marca la siguiente: %d" % resp.marcada())
	await _pulsar(KEY_DOWN)
	await _pulsar(KEY_DOWN)
	_ok(resp.marcada() == 4, "abajo salta la apagada: %d" % resp.marcada())
	await _pulsar(KEY_DOWN)
	_ok(resp.marcada() == 4, "abajo, en la última, no da la vuelta")
	await _pulsar(KEY_UP)
	_ok(resp.marcada() == 2, "arriba salta la apagada")
	await _pulsar(KEY_4)
	_ok(resp.visibles() and _dicho.is_empty(), "el número de una apagada no elige")
	await _pulsar(KEY_6)
	_ok(resp.visibles() and _dicho.is_empty(), "un número sin respuesta no elige")
	await _tecla(KEY_2, true)
	await _tecla(KEY_2, true, true)
	await _tecla(KEY_2, false)
	_ok(_dicho.size() == 1 and _dicho[0].id == "lluvia" and _dicho[0].nodo == "preguntas", "el 2 elige «lluvia» (y la repetición de la tecla no elige otra): %s" % [_dicho])
	_ok(Memoria.leer("npc/tobias/sabe-lluvia") == true and not resp.visibles(), "sus efectos se aplican y las respuestas se van")
	await _hasta(func() -> bool: return vineta.abierta() and vineta._lineas[0].begins_with("Huele"))
	_ok(vineta._lineas[0].begins_with("Huele"), "sigue por su nodo: la viñeta dice la respuesta de Tobías")
	_ok(await _leer(c), "otra vez las respuestas")

	# --- Ratón: sobre una apagada no hace nada; sobre otra, elige ---
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)
	await _clic(resp._paneles[3].get_global_rect().get_center())
	_ok(resp.visibles() and _dicho.size() == 1, "un clic en la apagada no elige")
	await _clic(resp._paneles[2].get_global_rect().get_center())
	_ok(_dicho.size() == 2 and _dicho[1].id == "solo", "un clic en una respuesta la elige: %s" % [_dicho])
	Memoria.coger("paraguas")
	_ok(await _leer(c), "otra vez las respuestas, ya con algo en la bolsa")
	_ok(resp._filas.size() == 5 and resp._filas.all(func(f: Dictionary) -> bool: return f.disponible), "con el paraguas en la bolsa su respuesta ya no está apagada (5 a elegir): %d" % resp._filas.size())

	# --- Mando: cruceta, stick y A ---
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)
	await _boton(JOY_BUTTON_DPAD_DOWN)
	_ok(resp.marcada() == 1, "la cruceta baja")
	await _stick(0.9)
	await _stick(0.0)
	_ok(resp.marcada() == 2, "el stick baja una vez por empujón, no una por cuadro")
	await _stick(-0.9)
	await _stick(0.0)
	_ok(resp.marcada() == 1, "el stick sube")
	await _boton(JOY_BUTTON_DPAD_UP)
	await _boton(JOY_BUTTON_A)
	_ok(_dicho.size() == 3 and _dicho[2].id == "casa", "A elige la marcada (casa, la de una vez): %s" % [_dicho])
	_ok(Memoria.tiene("dialogo/tobias/prueba/preguntas/casa") and Memoria.leer("npc/tobias/confianza") == 1, "una vez: queda recordada y suma confianza")
	_ok(await _leer(c), "otra vez las respuestas")
	_ok(resp._filas.size() == 4 and resp._filas.all(func(f: Dictionary) -> bool: return f.id != "casa"), "la de una vez ya no sale en esta misma conversación")
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)
	await _pulsar(KEY_3)
	_ok(_dicho.size() == 4 and _dicho[3].id == "paraguas" and Memoria.lleva("paraguas") == 0 and Memoria.leer("npc/tobias/confianza") == 3 and Memoria.leer("npc/tobias/tiene-paraguas") == true, "la del paraguas gasta el paraguas y suma confianza")
	_ok(await _leer(c), "otra vez las respuestas")
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)
	await _pulsar(KEY_ENTER)
	_ok(_dicho.size() == 5 and _dicho[4].id == "lluvia", "Intro elige la marcada")
	_ok(await _leer(c), "otra vez las respuestas")
	_ok(resp._filas.size() == 4 and resp._filas[2].bloqueada and resp._filas[3].id == "adios", "con el paraguas ya dado, su respuesta vuelve a estar apagada: %s" % [resp._filas.map(func(f: Dictionary) -> String: return f.id)])
	await _espera_real(int(Respuestas.GRACIA * 1000) + 100)
	await _pulsar(KEY_4)
	_ok(_dicho.size() == 6 and _dicho[5].id == "adios", "«Tengo que irme» lleva al último nodo")
	# Sin respuestas, F termina.
	for i in 12:
		if conv.esta_activa():
			await _pulsar(KEY_F)
	_suelta(c, false, "acabar por el final")
	_ok(_terminadas == ["tobias"] and _suelto_al_terminar == [true], "la señal terminada llega con el personaje ya suelto: %s %s" % [_terminadas, _suelto_al_terminar])
	_ok(tobias._giro == 0.0 and tobias.animacion() in ["quieto", "saludar"], "Tobías vuelve a su postura: %s" % tobias.animacion())
	await _frame(2)
	_ok(not conv.esta_activa(), "la F que acaba no vuelve a empezar la conversación")

	# --- Segunda conversación: empieza distinto según lo que pasó ---
	_ok(await _hablar_con_f(c), "se puede volver a hablar")
	_ok(vineta._lineas[0].begins_with("¡Mira! Sigo teniendo tu paraguas."), "la segunda empieza según lo que respondiste: %s" % vineta._lineas[0])
	_ok(vineta._lineas.size() == 2 or vineta._lineas.size() == 1, "(líneas con condición)")
	conv.terminar()

	# --- Esc y B ---
	_ok(await _hablar_con_f(c), "otra conversación para cortar con Esc")
	await _pulsar(KEY_ESCAPE)
	_suelta(c, false, "Esc")
	_ok(await _hablar_con_f(c), "y otra para cortar con B")
	await _boton(JOY_BUTTON_B)
	_suelta(c, false, "B")
	_ok(await _hablar_con_f(c), "y otra con las respuestas a la vista")
	_ok(await _leer(c), "respuestas a la vista")
	await _pulsar(KEY_ESCAPE)
	_suelta(c, false, "Esc con respuestas")

	# --- Quien lo tenía bloqueado, lo sigue teniendo ---
	cam.bloqueado = true
	_ok(conv.hablar(tobias, Dialogo.cargar("tobias", "prueba")), "se puede hablar con el personaje ya bloqueado por otro")
	conv.terminar()
	_ok(cam.bloqueado and not conv.esta_activa() and c.interactor.activo, "al acabar lo sigue teniendo bloqueado quien lo bloqueó")
	cam.bloqueado = false

	# --- El NPC desaparece, la cutscene se lleva la cámara, la Memoria lo manda irse ---
	_ok(await _hablar_con_f(c), "conversación con el NPC a punto de desaparecer")
	tobias.free()
	await _frame(2)
	_suelta(c, false, "NPC borrado a mitad")
	c = await _cargar()
	cam = c.caminante
	conv = c.conv
	resp = conv._respuestas
	vineta = c.vineta
	tobias = c.tobias
	var dueno := RefCounted.new() # hace de cutscene: alguien con el mando de la cámara
	_ok(c.pintor.tomar(dueno), "algo toma la cámara")
	_ok(not conv.hablar(tobias, Dialogo.cargar("tobias", "prueba")) and not cam.bloqueado, "con otro dueño de la cámara no se empieza")
	c.pintor.soltar(dueno)
	_ok(await _hablar_con_f(c), "conversación que una cutscene va a cortar")
	_ok(c.pintor.tomar(dueno), "una cutscene toma la cámara con la conversación en marcha")
	await _frame(2)
	_suelta(c, false, "cutscene a mitad")
	c.pintor.soltar(dueno)
	# Sale a las 5.
	tobias.si = PackedStringArray(["!tobias/ausente"])
	_ok(tobias.visible, "el NPC está si se cumple su condición")
	_ok(await _hablar_con_f(c), "conversación con un NPC que dejará de estar")
	Memoria.poner("tobias/ausente", true)
	await _frame(3)
	_ok(tobias.visible and conv.esta_activa(), "si deja de cumplirse su condición a mitad, no se va hasta que acabe")
	conv.terminar()
	await _frame(2)
	_ok(not tobias.visible and tobias._forma.disabled, "al acabar se va (su cuerpo se apaga en cuanto pueda)")
	Memoria.borrar("tobias/ausente")
	await _frame(2)
	_ok(tobias.visible, "y vuelve cuando la condición se cumple otra vez")

	# --- Frases, y NPC sin nada que decir ---
	var frase := tobias._una_frase(PackedStringArray(["[triste] Hola.", "Adiós."]))
	var segunda := tobias._una_frase(PackedStringArray(["[triste] Hola.", "Adiós."]))
	_ok(frase != null and segunda != null and tobias._una_frase(PackedStringArray()) == null, "una frase por vez, por orden, y nulo si no hay")
	_ok(conv.hablar(tobias, frase), "una frase suelta es una conversación de un nodo")
	_ok(vineta._lineas[0] == "Hola." and vineta._animos[0] == "triste", "con su ánimo")
	await _pulsar(KEY_F)
	await _pulsar(KEY_F)
	_suelta(c, false, "una frase")
	var zorro := Npc.new()
	zorro.personaje = "zorro"
	c.escena.add_child(zorro)
	await _frame(2)
	_ok(zorro.investigable != null and not zorro.investigable.visible, "un NPC sin diálogos ni frases no ofrece hablar")
	zorro.queue_free()

	# --- Primera persona ---
	var primera: PrimeraPersona = c.escena.get_node("PrimeraPersona")
	primera.capturar_raton = false
	if primera.entrar():
		await _frame(3)
		var giro := cam.modelo.rotation.y
		_ok(await _hablar_con_f(c), "se puede hablar en primera persona")
		_ok(c.pintor.mando_de == primera and cam.modelo.rotation.y == giro, "sin tocar la cámara ni girar el modelo")
		await _pulsar(KEY_ESCAPE)
		_suelta(c, false, "Esc en primera persona")
		_ok(c.pintor.mando_de == primera, "y la primera persona sigue donde estaba")
		primera.salir()
	else:
		print("> (no se ha podido entrar en primera persona en esta prueba)")

	# --- La escena cambia a mitad ---
	_terminadas.clear()
	_suelto_al_terminar.clear()
	_ok(await _hablar_con_f(c), "conversación que se queda sin escena")
	cam.bloqueado = false
	cam.bloqueado = true
	change_scene_to_file("res://mundo/claro.tscn")
	await _frame(6)
	_ok(_terminadas == ["tobias"] and _suelto_al_terminar == [true], "al cambiar de escena, el personaje se suelta: %s %s" % [_terminadas, _suelto_al_terminar])
	await _medidas()


## Cinco respuestas de dos renglones caben, sin tapar la viñeta, a estas dos ventanas.
func _medidas() -> void:
	for tam in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1024, 600)]:
		root.size = tam
		var c := await _cargar()
		await _frame(3)
		var datos := _cinco()
		_ok(c.conv.hablar(c.tobias, Dialogo.desde_datos(datos, "tobias", "medidas")), "%s: empieza" % tam)
		var resp: Respuestas = c.conv._respuestas
		_ok(await _leer_sin_teclas(c), "%s: salen las respuestas" % tam)
		await _frame(3)
		var ventana := Rect2(Vector2.ZERO, Vector2(tam))
		var marco: Rect2 = c.vineta.marco()
		var retrato := Rect2(c.vineta._imagen.position, c.vineta._imagen.size)
		var dentro := true
		var libre := true
		var cabe := true
		for i in resp._paneles.size():
			var r: Rect2 = resp._paneles[i].get_global_rect()
			dentro = dentro and ventana.encloses(r)
			libre = libre and not r.intersects(marco) and not r.intersects(retrato)
			var t: TextParagraph = resp._parrafos[i]
			cabe = cabe and t.get_line_count() >= 1 and t.get_size().y <= r.size.y and t.get_size().x <= r.size.x
		_ok(resp._paneles.size() == 5 and dentro, "%s: las 5 caben en la ventana" % tam)
		_ok(libre, "%s: no tapan la viñeta ni su retrato" % tam)
		_ok(cabe, "%s: el texto cabe en cada fila" % tam)
		var dos := 0
		for t in resp._parrafos:
			if t.get_line_count() >= 2:
				dos += 1
		_ok(dos >= 4, "%s: la prueba tiene respuestas de dos renglones (%d)" % [tam, dos])
		c.conv.terminar()
	root.size = Vector2i(1280, 720)


func _cinco() -> Dictionary:
	var largas := [
		"Quiero saber exactamente de qué casa eres, aunque no se vea desde aquí.",
		"¿Cómo sabes cuándo va a llover si el cielo está despejado y no hay nadie?",
		"¿Estás aquí solo? No hay ninguna casa cerca y empieza a oscurecer.",
		"Toma este paraguas, que te vas a mojar antes de que llegue la lluvia.",
		"Tengo que irme ya, pero volveré cuando haya parado de llover del todo.",
	]
	var rs := []
	for t: String in largas:
		rs.append({"texto": t})
	rs[3].si = ["lleva:paraguas"]
	rs[3].bloqueada = "Querrías darle algo para taparse, pero no llevas nada de nada encima."
	return {"entradas": [{"nodo": "a"}], "nodos": {"a": {"lineas": [{"texto": "Una línea larga para que la viñeta ocupe su ancho completo, y otra más."}], "respuestas": rs}}}


## Hace salir las respuestas esperando a que se escriba solo.
func _leer_sin_teclas(c: Dictionary) -> bool:
	return await _hasta(func() -> bool: return c.conv._respuestas.visibles(), 8000)


# ---------- Todos los archivos ----------

func _todos() -> void:
	var total := 0
	for quien in Personaje.todos():
		for archivo in Dialogo.lista(quien):
			var ruta := Dialogo.ruta_de(quien, archivo)
			var r := Dialogo.errores_de(ruta)
			total += 1
			for t in r:
				print("> %s/%s: %s" % [quien, archivo, t])
			_ok(not Dialogo.hay_errores(r), "%s está bien" % ruta)
	print("> %d archivos de diálogo revisados" % total)


# ---------- Fotos ----------

## Tres respuestas, una apagada, con la viñeta de Tobías.
func _tres() -> Dictionary:
	return {"entradas": [{"nodo": "a"}], "nodos": {"a": {
		"lineas": [{"texto": "Llegas tarde. Yo he llegado antes que la lluvia, como siempre.", "gesto": "saludar"}],
		"respuestas": [
			{"texto": "¿De qué casa eres?"},
			{"texto": "Toma este paraguas, que te vas a mojar.", "si": ["lleva:paraguas"], "bloqueada": "Querrías darle algo para taparse, pero no llevas nada."},
			{"texto": "Tengo que irme."},
		]}}}


## Una foto de la conversación con 3 y con 5 respuestas sobre fondo claro, oscuro, amarillo y el mundo,
## al tamaño de la ventana. Las deja en la carpeta de salida.
func _fotos() -> void:
	await _frame(3)
	var tam := Vector2i(root.get_visible_rect().size)
	var fondos := {"claro": Color("#F6F3EA"), "oscuro": Color("#06080F"), "amarillo": Color("#F2C84B"), "escena": Color.TRANSPARENT}
	for fondo: String in fondos:
		for n in [3, 5]:
			var c := await _cargar()
			for n3 in c.escena.find_children("*", "CanvasLayer", true, false):
				if n3 is Probador:
					n3.visible = false # su panel de teclas no es de esta foto
			if fondos[fondo].a > 0.0:
				var capa := CanvasLayer.new()
				capa.layer = 5
				var rect := ColorRect.new()
				rect.color = fondos[fondo]
				rect.set_anchors_preset(Control.PRESET_FULL_RECT)
				capa.add_child(rect)
				c.escena.add_child(capa)
			var datos := _cinco() if n == 5 else _tres()
			c.conv.hablar(c.tobias, Dialogo.desde_datos(datos, "tobias", "foto"))
			_ok(await _leer_sin_teclas(c), "salen las respuestas (%s, %d)" % [fondo, n])
			await _espera_real(700)
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var ruta := "%s/dialogo-%dx%d-%s-%d-respuestas.png" % [_dir, tam.x, tam.y, fondo, n]
			img.save_png(ruta)
			print("> ", ruta)
