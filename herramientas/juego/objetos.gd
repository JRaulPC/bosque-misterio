extends SceneTree
## Comprueba la interacción con las cosas (`Interactor`, `Investigable` y los comportamientos de nucleo/cosas) sobre
## mundo/prueba-objetos.tscn: qué cosa se elige, cada comportamiento con pulsaciones simuladas de teclado, ratón y
## mando, y el estado al salir y volver a la escena y al guardar y cargar. Con `fotos`, además, saca las fotos del botón,
## el armario, la carta y el aviso de la bolsa. Lo lanza herramientas/juego.mjs.
##
## El Interactor se mueve a mano (`_tic`): así el tiempo de cada comprobación no depende del ordenador.

const CARPETA := "user://partidas-prueba-objetos"
const ESCENA := "res://mundo/prueba-objetos.tscn"
const RAIZ_CLAVE := "cosa/prueba-objetos/Pueblo/"

var _fallos := 0
var _hechas := 0
var _previstos := 0
var _dir := ""
var _fotos := false
var _c: Caminante
var _i: Interactor
var _p: Pintor
var _v: Vineta
var _pueblo: Node3D
var _primera: PrimeraPersona


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var pedido: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	_dir = a[1]
	_fotos = pedido.fotos
	Memoria.carpeta = CARPETA
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_hacer()


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


func _dato(texto: String) -> void:
	print("> ", texto)


func _hacer() -> void:
	if _fotos:
		await _hacer_fotos()
	else:
		await _eleccion()
		await _comportamientos()
		await _estado()
		await _puerta()
		await _en_primera()
		_condiciones()
		await _compatibilidad()
		_contrastes()
		await _partes()
	DirAccess.remove_absolute(CARPETA + "/1.json")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CARPETA))
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> previstos ", _previstos)
	print("> FIN")
	quit(1 if _fallos else 0)


# ---------- Ayudas ----------

func _cargar(ruta := ESCENA) -> void:
	change_scene_to_file(ruta)
	for i in 4:
		await process_frame
	for i in 6:
		await physics_frame
	_c = _uno("Caminante") as Caminante
	_i = _uno("Interactor") as Interactor
	_p = get_first_node_in_group("pintor") as Pintor
	_v = get_first_node_in_group("vineta") as Vineta
	_primera = _uno("PrimeraPersona") as PrimeraPersona
	_pueblo = current_scene.get_node_or_null("Pueblo")
	_c.set_physics_process(false)
	_i.set_process(false) # lo muevo yo, con `_tic`
	if _primera:
		_primera.capturar_raton = false


func _uno(nombre: String) -> Node:
	return current_scene.find_child(nombre, true, false)


func _esperar(s: float) -> void:
	await create_timer(s).timeout


## Pone al personaje ahí, mirando hacia el otro punto, en el suelo (o a la altura dada).
func _poner_en(x: float, z: float, mx: float, mz: float, y := 0.05) -> void:
	_c.global_position = Vector3(x, y, z)
	_c.modelo.rotation.y = atan2(mx - x, mz - z)
	_c.velocity = Vector3.ZERO


## Mueve el Interactor `n` veces, `dt` segundos cada una.
func _tic(n := 1, dt := 0.1) -> void:
	for k in n:
		_i._process(dt)


func _quien() -> String:
	return "" if _i._elegido == null else str(_pueblo.get_path_to(_i._elegido))


func _clave(ruta: String, que: String) -> String:
	return RAIZ_CLAVE + ruta + "/" + que


func _nodo(ruta: String) -> Node:
	return _pueblo.get_node(ruta)


func _tecla(k: Key, mantener := 0.0) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	if mantener > 0.0:
		await _esperar(mantener)
	var s := e.duplicate() as InputEventKey
	s.pressed = false
	Input.parse_input_event(s)
	Input.flush_buffered_events()
	await process_frame


func _pad(boton: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = boton
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	var s := e.duplicate() as InputEventJoypadButton
	s.pressed = false
	Input.parse_input_event(s)
	Input.flush_buffered_events()
	await process_frame


func _clic(donde: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = donde
	m.global_position = donde
	Input.parse_input_event(m)
	Input.flush_buffered_events()
	await process_frame
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = donde
	e.global_position = donde
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	var s := e.duplicate() as InputEventMouseButton
	s.pressed = false
	Input.parse_input_event(s)
	Input.flush_buffered_events()
	await process_frame


func _centro(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## La viñeta se cierra de golpe, para seguir con lo siguiente.
func _cerrar_vineta() -> void:
	if _v.abierta():
		_v.cerrar()


func _mirando(hoja: Node3D, local: Vector3) -> Vector3:
	return (hoja.global_basis * local).normalized()


# ---------- Qué cosa se elige ----------

func _eleccion() -> void:
	Memoria.nueva()
	await _cargar()
	# Cercanía y mirada.
	_poner_en(-3, 1.6, -3, 0.5)
	_tic(3)
	_ok(_quien() == "Llave/Cogible", "de frente a la llave se elige la llave (sale «%s»)" % _quien())
	_poner_en(-3.8, -1.0, -3, 0.5)
	_tic(3)
	_ok(_quien() == "Llave/Cogible", "mirando a la llave gana la llave aunque el armario esté más cerca (sale «%s»)" % _quien())
	_poner_en(-3.8, -1.0, -5, -2)
	_tic(3)
	_ok(_quien() == "Armario/Abrible", "mirando al armario gana el armario (sale «%s»)" % _quien())
	_poner_en(-3.8, -1.0, -2.0, 4.0)
	_tic(3)
	_ok(_quien() != "Armario/Abrible", "de espaldas al armario no se elige (sale «%s»)" % _quien())
	_poner_en(0.0, -2.5, 0.0, 2.0)
	_tic(3)
	_ok(_quien() == "Taza/Investigable" or _quien() == "Plato/Investigable", "encima de una cosa se elige aunque se mire a otro lado (sale «%s»)" % _quien())

	# Dos cosas muy juntas: la que se mira, y sin parpadear.
	_poner_en(-0.1, -1.0, -0.1, -5.0)
	_tic(3)
	_ok(_quien() == "Taza/Investigable", "a la izquierda se elige la taza (sale «%s»)" % _quien())
	_poner_en(0.55, -1.0, 0.55, -5.0)
	_tic(8)
	_ok(_quien() == "Plato/Investigable", "a la derecha se elige el plato (sale «%s»)" % _quien())
	var cambios := 0
	var ingenuos := 0
	var antes := ""
	var cerca_antes := ""
	_poner_en(-0.1, -1.0, -0.1, -5.0)
	_tic(8)
	for paso in 71: # de x = -0,1 a 0,6 en pasos de 1 cm, a 60 cuadros por segundo
		var x := -0.1 + 0.01 * paso
		_poner_en(x, -1.0, x, -5.0)
		_tic(1, 1.0 / 60.0)
		var ahora := _quien()
		if antes != "" and ahora != antes:
			cambios += 1
		antes = ahora
		var cerca := "Taza/Investigable" if Vector2(x, -1.0).distance_to(Vector2(0, -2.5)) < Vector2(x, -1.0).distance_to(Vector2(0.45, -2.5)) else "Plato/Investigable"
		if cerca_antes != "" and cerca != cerca_antes:
			ingenuos += 1
		cerca_antes = cerca
	_ok(cambios == 1, "andando 70 cm de una cosa a otra el botón cambia una sola vez (cambia %d)" % cambios)
	_ok(antes == "Plato/Investigable", "y acaba en el plato (acaba en «%s»)" % antes)
	_dato("barrido: %d cambio con esta elección, %d con «la más cercana» a secas" % [cambios, ingenuos])
	# Temblando junto al punto medio (x = 0,225) no parpadea.
	_poner_en(0.0, -1.0, 0.0, -5.0)
	_tic(8)
	var inicial := _quien()
	var parpadeos := 0
	var naif := 0
	var ultimo_naif := ""
	for paso in 120:
		var x := 0.20 if paso % 2 == 0 else 0.25
		_poner_en(x, -1.0, x, -5.0)
		_tic(1, 1.0 / 60.0)
		if _quien() != inicial:
			parpadeos += 1
		var cerca := "Taza/Investigable" if Vector2(x, -1.0).distance_to(Vector2(0, -2.5)) < Vector2(x, -1.0).distance_to(Vector2(0.45, -2.5)) else "Plato/Investigable"
		if ultimo_naif != "" and cerca != ultimo_naif:
			naif += 1
		ultimo_naif = cerca
	_ok(parpadeos == 0, "temblando 5 cm junto al punto medio no parpadea (parpadea %d veces)" % parpadeos)
	_dato("temblor: %d cambios con esta elección, %d con «la más cercana» a secas" % [parpadeos, naif])

	# Altura: lo del piso de arriba no se elige desde abajo, y al revés.
	_poner_en(-3, 5.5, -3, 4.0)
	_tic(3)
	_ok(_quien() != "Balcon/Investigable", "desde el suelo no se elige lo que está 3 m más arriba (sale «%s»)" % _quien())
	_poner_en(-3, 5.5, -3, 4.0, 3.05)
	_tic(3)
	_ok(_quien() == "Balcon/Investigable", "desde arriba sí (sale «%s»)" % _quien())
	_poner_en(0, -1.0, 0, -2.5, 3.05)
	_tic(3)
	_ok(_quien() == "", "desde arriba no se elige lo que queda 3 m más abajo (sale «%s»)" % _quien())

	# Pared de por medio.
	_poner_en(0, 4.9, 0, 7.4)
	_tic(3)
	_ok(_quien() == "", "con un muro entre medias no se elige el baúl (sale «%s»)" % _quien())
	_poner_en(0, 8.6, 0, 7.4)
	_tic(3)
	_ok(_quien() == "BaulDetras/Investigable", "por el otro lado, sí (sale «%s»)" % _quien())


# ---------- Comportamientos ----------

func _comportamientos() -> void:
	Memoria.nueva()
	await _cargar()
	var arm := _nodo("Armario/Abrible") as Abrible
	var hoja_i := _nodo("Armario/HojaIzquierda") as Node3D
	var hoja_d := _nodo("Armario/HojaDerecha") as Node3D
	var llave_clave := "llave-oxidada"

	# --- Armario: dos acciones y tres formas de usarlas ---
	_poner_en(-5, -0.3, -5, -2)
	_tic(3, 0.2)
	_ok(_quien() == "Armario/Abrible", "se elige el armario (sale «%s»)" % _quien())
	_ok(_i._acciones == [0, 1], "el armario ofrece dos acciones")
	_ok(_i._boton.text == "F   Abrir" and _i._boton2.visible and _i._boton2.text == "R   Mirar", "botones «F   Abrir» y «R   Mirar» (salen «%s» y «%s»)" % [_i._boton.text, _i._boton2.text])
	_ok(_i._boton.position.x < _i._boton2.position.x and is_equal_approx(_i._boton.position.y, _i._boton2.position.y), "los botones van uno al lado del otro")
	await _tecla(KEY_F)
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) == true, "F abre el armario y lo recuerda")
	await _esperar(0.9)
	_ok(_mirando(hoja_i, Vector3.RIGHT).dot(Vector3(-0.17, 0, 0.98)) > 0.99, "la hoja izquierda gira 100 grados hacia fuera")
	_ok(_mirando(hoja_d, Vector3.LEFT).dot(Vector3(0.17, 0, 0.98)) > 0.99, "la derecha gira lo mismo, al revés")
	_tic(3, 0.2)
	_ok(_i._boton.text == "F   Cerrar", "con el armario abierto el botón dice «F   Cerrar» (dice «%s»)" % _i._boton.text)
	await _pad(JOY_BUTTON_A)
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) == false, "A del mando cierra")
	await _esperar(0.9)
	_ok(_mirando(hoja_i, Vector3.RIGHT).dot(Vector3.RIGHT) > 0.999, "y la hoja vuelve a su sitio")
	_tic(3, 0.2)
	_ok(_i._boton.text == "A   Abrir" and _i._boton2.text == "X   Mirar", "tras tocar el mando los botones dicen A y X (dicen «%s» y «%s»)" % [_i._boton.text, _i._boton2.text])
	await _clic(_centro(_i._boton))
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) == true, "un clic en el primer botón abre")
	await _esperar(0.9)
	await _tecla(KEY_F)
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) == false, "F lo cierra otra vez")
	await _esperar(0.9)
	_tic(3, 0.2)
	await _tecla(KEY_R)
	_ok(_v.abierta() and _v._lineas == PackedStringArray(["Un armario de madera oscura."]), "R hace la segunda acción: mirar")
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) != true, "mirar no abre el armario")
	await _tecla(KEY_F) # termina de escribir
	await _tecla(KEY_F) # cierra
	_ok(not _v.abierta(), "F pasa y cierra la viñeta")
	_tic(3, 0.2)
	await _pad(JOY_BUTTON_X)
	_ok(_v.abierta(), "X del mando hace la segunda acción")
	_cerrar_vineta()
	_tic(3, 0.2)
	await _clic(_centro(_i._boton2))
	_ok(_v.abierta(), "un clic en el segundo botón hace la segunda acción")
	_cerrar_vineta()
	_tic(3, 0.2)
	_ok(not _v.abierta() and _i._elegido != null, "tras cerrar la viñeta vuelve el botón")

	# --- Una sola acción: el botón es el de siempre ---
	_poner_en(0.0, -1.0, 0.0, -5.0)
	_tic(3, 0.2)
	_ok(_quien() == "Taza/Investigable" and _i._acciones == [0], "la taza ofrece una sola acción")
	_ok(not _i._boton2.visible and _i._boton.text == "F   Mirar taza", "con una acción solo hay un botón «F   Mirar taza» (hay «%s»)" % _i._boton.text)
	var p := _p.proyectar(_i._punto(_i._elegido))
	var tam := _i._boton.size
	var esperado := (p - Vector2(tam.x / 2.0, tam.y)).clamp(Vector2(8, 8) * _i._k, (Vector2(_i.get_viewport().get_visible_rect().size) - tam - Vector2(8, 8) * _i._k).max(Vector2.ZERO))
	_ok(_i._boton.position.is_equal_approx(esperado), "y va donde iba: centrado sobre la cosa")
	_i._process(0.0)
	_poner_en(0.0, -1.0, 0.0, -5.0)

	# --- Cajón con llave, y la llave ---
	var cajon := _nodo("Mesa/AbribleCajon") as Abrible
	var usos := [0]
	cajon.usado.connect(func() -> void: usos[0] += 1)
	_poner_en(-1.5, -3.6, -1.5, -5)
	_tic(3, 0.2)
	_ok(_quien() == "Mesa/AbribleCajon", "se elige el cajón (sale «%s»)" % _quien())
	await _tecla(KEY_F)
	_ok(_v.abierta() and _v._lineas == PackedStringArray(["Está cerrado con llave."]), "sin la llave dice que está cerrado con llave")
	_ok(not Memoria.tiene(_clave("Mesa/AbribleCajon", "abierto")) and usos[0] == 0, "y no se abre ni emite `usado`")
	_cerrar_vineta()
	_poner_en(-3, 1.4, -3, 0.5)
	_tic(3, 0.2)
	_ok(_quien() == "Llave/Cogible" and _i._boton.text == "F   Coger", "la llave ofrece «F   Coger» (ofrece «%s»)" % _i._boton.text)
	await _tecla(KEY_F)
	_ok(Memoria.lleva(llave_clave) == 1, "F la pasa a la bolsa")
	var llave := _nodo("Llave") as Node3D
	_ok(not llave.visible, "y desaparece")
	_ok(Memoria.leer(_clave("Llave/Cogible", "cogido")) == true, "y lo recuerda")
	var aviso := Vista.primero(current_scene, "aviso_bolsa") as AvisoBolsa
	_ok(aviso != null and aviso.texto == "Llave oxidada" and aviso.visto(), "sale el aviso «Llave oxidada»")
	_tic(3, 0.2)
	_ok(_quien() != "Llave/Cogible", "ya no se puede elegir la llave escondida")
	await _esperar(3.2)
	_ok(aviso != null and not aviso.visto(), "el aviso se va solo")
	_poner_en(-1.5, -3.6, -1.5, -5)
	_tic(3, 0.2)
	await _tecla(KEY_F)
	_ok(Memoria.leer(_clave("Mesa/AbribleCajon", "abierto")) == true and usos[0] == 1, "con la llave el cajón se abre y emite `usado`")
	await _esperar(0.7)
	_ok(is_equal_approx((_nodo("Mesa/Cajon") as Node3D).position.z, 0.7), "el cajón sale 40 cm (sale a z = %.2f)" % (_nodo("Mesa/Cajon") as Node3D).position.z)
	Memoria.soltar(llave_clave)
	_tic(3, 0.2)
	await _tecla(KEY_F)
	await _esperar(0.7)
	_ok(Memoria.leer(_clave("Mesa/AbribleCajon", "abierto")) == false and is_equal_approx((_nodo("Mesa/Cajon") as Node3D).position.z, 0.3), "cerrar no necesita la llave, una vez abierto")

	# --- Luz ---
	var farol := _nodo("Farol/Encendible") as Encendible
	var luz := _nodo("Farol/Luz") as OmniLight3D
	var bombilla := _brillo(_nodo("Farol"))
	_ok(bombilla != null, "el farol tiene una pieza de brillo")
	_ok(not luz.visible and _brilla(bombilla) == 0.0, "el farol empieza apagado: sin luz y sin brillo")
	_poner_en(3, -1.8, 3, -3)
	_tic(3, 0.2)
	_ok(_quien() == "Farol/Encendible" and _i._boton.text == "F   Encender", "se ofrece «F   Encender» (se ofrece «%s»)" % _i._boton.text)
	await _tecla(KEY_F)
	_ok(farol.encendido() and luz.visible and _brilla(bombilla) == 1.0, "F enciende la luz y la pieza de brillo")
	_ok(Memoria.leer(_clave("Farol/Encendible", "encendido")) == true, "y lo recuerda")
	_tic(3, 0.2)
	_ok(_i._boton.text == "F   Apagar", "ahora ofrece «F   Apagar»")
	await _tecla(KEY_F)
	_ok(not farol.encendido() and not luz.visible and _brilla(bombilla) == 0.0, "F lo apaga")
	_ok(_p._focos.has(luz), "el Pintor lleva la luz del farol entre sus focos")

	# --- Carta ---
	var carta := _nodo("Carta/Legible") as Legible
	_poner_en(3.2, 2.4, 3.2, 1.5)
	_tic(3, 0.2)
	_ok(_quien() == "Carta/Legible" and _i._boton.text == "F   Leer", "la carta ofrece «F   Leer» (ofrece «%s»)" % _i._boton.text)
	await _tecla(KEY_F)
	var lector := carta._lector
	_ok(lector != null and lector.abierto() and carta.leyendo(), "F abre la carta")
	_ok(_c.bloqueado, "y el personaje se queda quieto")
	_ok(not get_first_node_in_group("pintor").process_mode == Node.PROCESS_MODE_DISABLED and not paused, "sin pausar el mundo")
	_ok(lector._texto.text.begins_with("Querida Marga"), "página 1")
	_ok(lector._cuenta.text == "1 / 2", "con la cuenta de páginas")
	_tic(2, 0.2)
	_ok(_i._elegido == null, "con la carta abierta el Interactor no ofrece nada")
	await _tecla(KEY_F)
	_ok(lector.indice == 1 and lector._texto.text.begins_with("Te espero"), "F pasa a la página 2")
	await _tecla(KEY_LEFT)
	_ok(lector.indice == 0, "← vuelve a la 1")
	await _tecla(KEY_RIGHT)
	await _clic(_centro(lector._hoja) - Vector2(0, 60))
	_ok(not lector.abierto() and not _c.bloqueado, "un clic en la última página la cierra y suelta al personaje")
	_ok(Memoria.leer(_clave("Carta/Legible", "leido")) == true, "y recuerda que se leyó")
	# Cerrar con Esc, con B y con la ✕.
	for como in ["Esc", "B", "cruz"]:
		_tic(3, 0.2)
		await _tecla(KEY_F)
		match como:
			"Esc": await _tecla(KEY_ESCAPE)
			"B": await _pad(JOY_BUTTON_B)
			"cruz": await _clic(_centro(lector._cerrar))
		_ok(not lector.abierto() and not _c.bloqueado, "%s cierra la carta y suelta al personaje" % como)
	# Quieto de verdad: con la carta abierta una tecla de caminar no mueve; sin ella, sí.
	_c.set_physics_process(true)
	var antes_pos := _c.global_position
	_tic(3, 0.2)
	await _tecla(KEY_F)
	await _tecla(KEY_D, 0.4)
	var quieto := _c.global_position.distance_to(antes_pos)
	await _tecla(KEY_ESCAPE)
	await _tecla(KEY_D, 0.4)
	var anduvo := _c.global_position.distance_to(antes_pos)
	_c.set_physics_process(false)
	_ok(quieto < 0.01 and anduvo > 0.3, "con la carta abierta D no mueve (%.2f m) y sin ella sí (%.2f m)" % [quieto, anduvo])
	# Respetar que otro lo tuviera bloqueado.
	_poner_en(3.2, 2.4, 3.2, 1.5)
	_c.bloqueado = true
	_tic(3, 0.2)
	await _tecla(KEY_F)
	await _tecla(KEY_ESCAPE)
	_ok(_c.bloqueado, "si el personaje ya estaba bloqueado, sigue bloqueado al cerrar")
	_c.bloqueado = false
	# La cosa desaparece con la carta abierta.
	_tic(3, 0.2)
	await _tecla(KEY_F)
	_ok(_c.bloqueado, "(otra vez abierta)")
	var lector_viejo := carta._lector
	_nodo("Carta").queue_free()
	await process_frame
	await process_frame
	_ok(not _c.bloqueado, "si la carta desaparece abierta, el personaje no se queda bloqueado")
	_ok(not is_instance_valid(lector_viejo), "y el lector se va con ella")
	_i._elegido = null
	var no_quedan := Vista.grupo(current_scene, "lector").is_empty()
	_ok(no_quedan, "no queda ningún lector")


func _brillo(raiz: Node) -> MeshInstance3D:
	for m: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if m.mesh.surface_get_material(0).resource_name == "brillo":
			return m
	return null


func _brilla(m: MeshInstance3D) -> float:
	return (m.material_override as ShaderMaterial).get_shader_parameter("brilla")


# ---------- Estado: salir, volver, guardar y cargar ----------

func _estado() -> void:
	Memoria.nueva()
	await _cargar()
	var arm := _nodo("Armario/Abrible") as Abrible
	var cajon := _nodo("Mesa/AbribleCajon") as Abrible
	arm.usar_accion(0)
	(_nodo("Llave/Cogible") as Cogible).usar_accion(0)
	cajon.usar_accion(0)
	(_nodo("Farol/Encendible") as Encendible).usar_accion(0)
	await _esperar(0.9)
	await _cargar() # sale de la escena y vuelve a entrar
	_comprobar_puesto("al volver a la escena")
	arm = _nodo("Armario/Abrible") as Abrible
	_ok(arm._giro == null and arm._t == 1.0, "y sin animación: ya estaba abierto al entrar")
	_ok(Memoria.guardar(1), "se guarda la partida")
	Memoria.nueva()
	await process_frame
	_ok(not (_nodo("Armario/Abrible") as Abrible).abierto() and (_nodo("Llave") as Node3D).visible and not (_nodo("Farol/Encendible") as Encendible).encendido() and not (_nodo("Farol/Luz") as Light3D).visible, "con partida nueva todo vuelve a como empezó, sin salir de la escena")
	_ok(Memoria.cargar(1), "se carga la partida")
	await process_frame
	_comprobar_puesto("al cargar la partida sin salir de la escena")
	Memoria.nueva()
	Memoria.cargar(1)
	await _cargar()
	_comprobar_puesto("al cargar la partida y entrar en la escena")
	# Dos cosas con la misma clave dan un aviso.
	var a := Investigable.new()
	var b := Investigable.new()
	a.id = "repetida"
	b.id = "repetida"
	a.name = "A"
	b.name = "B"
	_pueblo.add_child(a)
	_pueblo.add_child(b)
	a.clave("x")
	_previstos += 1
	b.clave("x")
	b.clave("y") # una sola vez por cosa
	a.queue_free()
	b.queue_free()
	await process_frame


func _comprobar_puesto(cuando: String) -> void:
	var arm := _nodo("Armario/Abrible") as Abrible
	_ok(arm.abierto() and _mirando(_nodo("Armario/HojaIzquierda") as Node3D, Vector3.RIGHT).dot(Vector3(-0.17, 0, 0.98)) > 0.99, "armario abierto %s" % cuando)
	_ok(is_equal_approx((_nodo("Mesa/Cajon") as Node3D).position.z, 0.7), "cajón abierto %s" % cuando)
	_ok(not (_nodo("Llave") as Node3D).visible and Memoria.lleva("llave-oxidada") == 1, "llave cogida, escondida y en la bolsa %s" % cuando)
	var luz := _nodo("Farol/Luz") as Light3D
	_ok(luz.visible and _brilla(_brillo(_nodo("Farol"))) == 1.0, "farol encendido %s" % cuando)
	_ok((_nodo("Taza") as Node3D).visible, "lo demás sigue en su sitio %s" % cuando)


# ---------- Puerta que corta el paso ----------

func _puerta() -> void:
	Memoria.nueva()
	await _cargar()
	var pu := _nodo("Puerta/Abrible") as Abrible
	_c.set_physics_process(true)
	_c.set_process(true)
	_c.global_position = Vector3(7, 0.05, -0.5)
	_c.llegado.connect(func() -> void: pass)
	_c.ir_a(Vector3(7, 0, -3.8))
	await _esperar(2.2)
	var z_cerrada := _c.global_position.z
	_ok(z_cerrada > -1.6 and z_cerrada < -1.3, "una puerta cerrada corta el paso (el personaje se queda en z = %.2f)" % z_cerrada)
	_c.set_physics_process(false)
	_poner_en(7, -0.6, 7, -2)
	_tic(3, 0.2)
	_ok(_quien() == "Puerta/Abrible", "se elige la puerta aunque su propio cuerpo esté delante (sale «%s»)" % _quien())
	await _tecla(KEY_F)
	await _esperar(0.7)
	_ok(pu._forma.disabled, "al abrirla se quita su cuerpo")
	_c.set_physics_process(true)
	_c.ir_a(Vector3(7, 0, -3.8))
	await _esperar(2.4)
	_ok(_c.global_position.z < -3.6, "y se pasa (el personaje llega a z = %.2f)" % _c.global_position.z)
	# Cerrarla con el personaje en el hueco no lo atrapa.
	_c.set_physics_process(false)
	_c.parar()
	_poner_en(7, -2.0, 7, -3)
	_tic(3, 0.2)
	_ok(_quien() == "Puerta/Abrible", "(en el hueco todavía se elige: «%s»)" % _quien())
	await _tecla(KEY_F)
	await _esperar(0.7)
	_ok(not pu.abierto() and pu._forma.disabled, "cerrada con el personaje en el hueco, el cuerpo espera")
	_ok(_c.global_position.is_equal_approx(Vector3(7, 0.05, -2.0)), "y el personaje no se mueve")
	_poner_en(7, -3.5, 7, -5)
	await _esperar(0.3)
	_ok(not pu._forma.disabled, "al salir del hueco, el cuerpo vuelve")
	# Y recargar la escena la deja como estaba.
	await _cargar()
	_ok(not (_nodo("Puerta/Abrible") as Abrible).abierto() and not (_nodo("Puerta/Abrible") as Abrible)._forma.disabled, "recargada, cerrada y con cuerpo")


# ---------- Primera persona ----------

func _mirar_a(dx: float, dz: float) -> void:
	_primera._yaw = atan2(-dx, -dz)
	_primera._cabeceo = 0.0
	# Los ojos van un poco por detrás del cuerpo (se suavizan): se espera a que lleguen.
	await _esperar(0.3)


func _en_primera() -> void:
	Memoria.nueva()
	await _cargar()
	_ok(_primera.entrar(), "se entra en primera persona")
	_c.set_process(true)
	await process_frame
	_poner_en(0.2, -1.0, 0.0, -2.5)
	await _mirar_a(-0.2, -1.5)
	_tic(8)
	_ok(_quien() == "Taza/Investigable", "en primera persona, mirando a la taza se elige la taza (sale «%s»)" % _quien())
	await _mirar_a(0.25, -1.5)
	_tic(8)
	_ok(_quien() == "Plato/Investigable", "mirando al plato, el plato (sale «%s»)" % _quien())
	await _mirar_a(0.0, 1.0)
	_tic(3)
	_ok(_quien() == "", "mirando hacia atrás, nada (sale «%s»)" % _quien())
	# Armario con las teclas, en primera persona.
	_poner_en(-5, -0.3, -5, -2)
	await _mirar_a(0, -1)
	_tic(3, 0.2)
	_ok(_quien() == "Armario/Abrible" and _i._boton2.visible, "el armario, con sus dos botones")
	await _tecla(KEY_F)
	await _esperar(0.8)
	_ok(Memoria.leer(_clave("Armario/Abrible", "abierto")) == true, "F abre el armario en primera persona")
	_tic(3, 0.2)
	await _tecla(KEY_R)
	_ok(_v.abierta(), "R lo mira")
	_cerrar_vineta()
	# Carta.
	_poner_en(3.2, 2.4, 3.2, 1.5)
	await _mirar_a(0, -1)
	_tic(8)
	_ok(_quien() == "Carta/Legible", "la carta, en primera persona (sale «%s»)" % _quien())
	await _tecla(KEY_F)
	var lector := (_nodo("Carta/Legible") as Legible)._lector
	_ok(lector != null and lector.abierto() and _c.bloqueado, "se lee y se bloquea el personaje")
	await _tecla(KEY_ESCAPE)
	_ok(not lector.abierto() and not _c.bloqueado and _primera.dentro(), "se cierra, se suelta y se sigue en primera persona")
	_primera.salir()
	await process_frame


# ---------- Condiciones y efectos ----------

func _condiciones() -> void:
	Memoria.nueva()
	var n := Investigable.new()
	n.id = "cond"
	n.accion = "Abrir"
	n.si = PackedStringArray(["sabe/clave"])
	n.requiere = PackedStringArray(["lleva:moneda >= 2"])
	n.lineas_si_no = PackedStringArray(["Faltan monedas."])
	n.efectos = PackedStringArray(["visto = true", "soltar:moneda 2", "coger:pista"])
	n.lineas = PackedStringArray(["Hecho."])
	n.accion2 = "Mirar"
	n.si2 = PackedStringArray(["!sabe/clave"])
	n.lineas2 = PackedStringArray(["Nada."])
	root.add_child(n)
	var usos := [0]
	n.usado.connect(func() -> void: usos[0] += 1)
	_ok(n.ofrecidas() == [1], "`si` esconde la acción hasta que se cumple (ofrece %s)" % [n.ofrecidas()])
	Memoria.poner("sabe/clave", true)
	_ok(n.ofrecidas() == [0], "cumplido `si`, se ofrece la principal y la segunda desaparece por su `si2` (ofrece %s)" % [n.ofrecidas()])
	var dicho := n.usar_accion(0)
	_ok(dicho == PackedStringArray(["Faltan monedas."]), "`requiere` sin cumplir dice `lineas_si_no`")
	_ok(usos[0] == 0 and not Memoria.tiene("visto") and Memoria.lleva("pista") == 0, "y no emite `usado` ni aplica efectos")
	Memoria.coger("moneda", 3)
	dicho = n.usar_accion(0)
	_ok(dicho == PackedStringArray(["Hecho."]) and usos[0] == 1, "con `requiere` cumplido dice sus líneas y emite `usado`")
	_ok(Memoria.leer("visto") == true and Memoria.lleva("moneda") == 1 and Memoria.lleva("pista") == 1, "y aplica los `efectos`")
	Memoria.borrar("sabe/clave")
	_ok(n.ofrecidas() == [1] and n.usar_accion(1) == PackedStringArray(["Nada."]) and usos[0] == 1, "la segunda acción dice lo suyo y no emite `usado`")
	n.free()


# ---------- Lo que ya había sigue igual ----------

func _compatibilidad() -> void:
	Memoria.nueva()
	await _cargar("res://mundo/pueblo.tscn")
	var cab := current_scene.get_node("Pistas/Cabina/Investigable") as Investigable
	var usos := [0]
	cab.usado.connect(func() -> void: usos[0] += 1)
	_ok(cab.accion == "Mirar" and cab.alcance == 2.6 and cab.altura == 2.7 and cab.lineas.size() == 2, "la cabina conserva sus propiedades guardadas")
	_pueblo = current_scene
	var cp := cab.global_position
	_c.global_position = Vector3(cp.x + 1.4, 0.05, cp.z + 1.6)
	_c.modelo.rotation.y = atan2(cp.x - _c.global_position.x, cp.z - _c.global_position.z)
	_tic(3, 0.2)
	_ok(_i._elegido == cab and _i._boton.text == "F   Mirar" and not _i._boton2.visible, "la cabina se elige y enseña «F   Mirar» (enseña «%s»)" % _i._boton.text)
	await _tecla(KEY_F)
	_ok(usos[0] == 1 and _v.abierta() and _v._lineas.size() == 2, "F la usa: emite `usado` y abre la viñeta con sus dos líneas")
	_cerrar_vineta()
	_i.activo = false
	_tic(3, 0.2)
	_ok(_i._elegido == null, "con `Interactor.activo` en falso no se elige nada")
	_i.activo = true
	# La cutscene de prueba, que se lanza con `usado`.
	await _cargar("res://mundo/prueba-cutscene.tscn")
	var arco := current_scene.find_child("Investigable", true, false) as Investigable
	_pueblo = current_scene
	var lanzada := [0]
	arco.usado.connect(func() -> void: lanzada[0] += 1)
	var ap := arco.global_position
	_c.global_position = Vector3(ap.x + 0.5, 0.05, ap.z + 1.8)
	_c.modelo.rotation.y = atan2(ap.x - _c.global_position.x, ap.z - _c.global_position.z)
	_tic(3, 0.2)
	_ok(_i._elegido == arco and _i._boton.text == "F   Ver la cutscene", "el arco de la cutscene se elige (enseña «%s»)" % _i._boton.text)
	await _tecla(KEY_F)
	_ok(lanzada[0] == 1, "y su `usado` sigue lanzando la cutscene")


# ---------- Contraste y letra ----------

func _luminancia(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


func _contraste(a: Color, b: Color) -> float:
	var x := _luminancia(a)
	var y := _luminancia(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func _contrastes() -> void:
	for par: Array in [
		["carta: tinta sobre papel", Lector.TINTA, Lector.PAPEL],
		["aviso: tinta sobre papel", AvisoBolsa.TINTA, AvisoBolsa.PAPEL],
		["botón principal", Interactor.OSCURO, Interactor.AMARILLO],
		["botón principal al pasar el ratón", Interactor.OSCURO, Interactor.AMARILLO.lightened(0.15)],
		["botón segundo", Interactor.OSCURO, Interactor.CREMA],
		["botón segundo al pasar el ratón", Interactor.OSCURO, Interactor.CREMA.lightened(0.15)],
		["botones de la carta", Lector.TINTA, Lector.PAPEL.darkened(0.1)],
	]:
		var r := _contraste(par[1], par[2])
		_ok(r >= 7.0, "%s: contraste %.1f:1 (hace falta 7:1)" % [par[0], r])
		_dato("contraste %s: %.1f:1" % [par[0], r])
	var l := Lector.new()
	root.add_child(l)
	_ok((l._letra as FontVariation).base_font.resource_path.ends_with("Fraunces.ttf"), "la carta usa Fraunces")
	l.abrir("Un cuadro", PackedStringArray(["imagen:res://nucleo/texturas/mugre.png | Un paisaje", "Y su reverso."]))
	_ok(l._imagen.visible and l._imagen.texture != null and not l._texto.visible and l._pie_imagen.text == "Un paisaje", "una página de imagen enseña la imagen y su pie")
	l.pasar(1)
	_ok(not l._imagen.visible and l._texto.visible and l._texto.text == "Y su reverso.", "y la siguiente, texto")
	l.free()


# ---------- Fotos ----------

func _foto(nombre: String) -> void:
	for k in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	var ruta := "%s/%s-%dx%d.png" % [_dir, nombre, img.get_width(), img.get_height()]
	img.save_png(ruta)
	_dato(ruta)


func _hacer_fotos() -> void:
	Memoria.nueva()
	await _cargar()
	# En las fotos el Interactor corre solo y el Pintor sigue al personaje.
	_i.set_process(true)
	var tam := Vector2(root.get_visible_rect().size)
	var k := tam.y / 720.0
	_p.metros_min = 3.0
	_p._metros_meta = 5.5
	_p.metros = 5.5
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is Probador:
			n.visible = false

	# Una sola acción.
	_poner_en(0.15, -1.0, 0.15, -5.0)
	_p.foco = _c.global_position
	await _foto("boton-una-accion")
	# Dos acciones, con el armario cerrado.
	_poner_en(-5, -0.4, -5, -2)
	_p.foco = _c.global_position
	await _foto("armario-cerrado-dos-acciones")
	# Con el mando.
	var j := InputEventJoypadButton.new()
	j.button_index = JOY_BUTTON_START
	Input.parse_input_event(j)
	Input.flush_buffered_events()
	await _foto("armario-cerrado-mando")
	var e := InputEventKey.new()
	e.keycode = KEY_SHIFT
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	# Abierto.
	(_nodo("Armario/Abrible") as Abrible).usar_accion(0)
	await _esperar(1.0)
	await _foto("armario-abierto")
	# La llave y el aviso.
	_poner_en(-3, 1.2, -3, 0.5)
	_p.foco = _c.global_position
	for q in 10:
		await process_frame
	(_nodo("Llave/Cogible") as Cogible).usar_accion(0)
	await _foto("aviso-bolsa")
	# La carta.
	_poner_en(3.2, 2.4, 3.2, 1.5)
	_p.foco = _c.global_position
	for q in 10:
		await process_frame
	(_nodo("Carta/Legible") as Legible).usar_accion(0)
	var lector := (_nodo("Carta/Legible") as Legible)._lector
	await _foto("carta-pagina-1")
	lector.pasar(1)
	await _foto("carta-pagina-2")
	var alto_pagina := lector._hoja.size.y
	_ok(absi(roundi(alto_pagina) - roundi(620 * k)) <= 1, "la carta crece con la ventana: %d px de alto a %d de ventana (esperados %d)" % [alto_pagina, tam.y, roundi(620 * k)])
	_dato("página: %s px en una ventana de %s" % [lector._hoja.size, tam])
	lector.abrir("Un cuadro", PackedStringArray(["imagen:res://nucleo/texturas/mugre.png | Un paisaje, o eso parece"]))
	await _foto("cuadro-imagen")
	lector.cerrar()
	# Primera persona.
	_poner_en(-5, 0.9, -5, -2)
	_ok(_primera.entrar(), "primera persona")
	await _mirar_a(0, -1)
	for q in 20:
		await process_frame
	await _foto("armario-abierto-primera-persona")
	_primera.salir()


# ---------- Partes de un modelo ----------

## Un `Abrible` sobre `armario.glb` abre todas sus partes móviles, o solo las que se digan en `partes`; al cerrar vuelven.
func _partes() -> void:
	for solo: PackedStringArray in [PackedStringArray(), PackedStringArray(["puertaI"])]:
		Memoria.nueva()
		var m := (load("res://assets/modelos/armario.glb") as PackedScene).instantiate() as Node3D
		var a := Abrible.new()
		a.partes = solo
		a.id = "partes-armario"
		m.add_child(a)
		root.add_child(m)
		await process_frame
		var izq := m.find_child("puertaI", true, false) as Node3D
		var der := m.find_child("puertaD", true, false) as Node3D
		_ok(izq != null and der != null, "partes: el armario no tiene puertaI y puertaD")
		if izq == null or der == null:
			m.free()
			continue
		var que := "todas" if solo.is_empty() else str(solo)
		a.usar_accion(0)
		await create_timer(0.8).timeout
		_ok(absf(rad_to_deg(izq.rotation.y)) > 45.0, "partes (%s): la puertaI no se abre (gira %d°)" % [que, roundi(rad_to_deg(izq.rotation.y))])
		var der_abre := absf(rad_to_deg(der.rotation.y)) > 45.0
		_ok(der_abre == solo.is_empty(), "partes (%s): la puertaD %s" % [que, "se abre y no debería" if der_abre else "no se abre y debería"])
		a.usar_accion(0)
		await create_timer(0.8).timeout
		_ok(absf(rad_to_deg(izq.rotation.y)) < 1.0 and absf(rad_to_deg(der.rotation.y)) < 1.0, "partes (%s): al cerrar las puertas no vuelven a 0°" % que)
		m.free()
	Memoria.nueva()
