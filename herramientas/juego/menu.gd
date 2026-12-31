extends SceneTree
## Prueba con teclas de verdad la cámara (giro y zoom), el menú de pausa, guardar y cargar, y la bolsa. Lo lanza herramientas/juego.mjs.
## Con `fotos`, además, una foto de cada pantalla y del pueblo con la cámara girada.

const ESCENA := "res://mundo/prueba-pueblo-vivo.tscn"

var _fallos := 0
var _hechas := 0
var _dir := ""
var _fotos := false
var _p: Pintor
var _c: Caminante
var _m: Menu


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_fotos = JSON.parse_string(FileAccess.get_file_as_string(a[0])).fotos
	_dir = a[1]
	Memoria.carpeta = "user://partidas-prueba-menu"
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_hacer.call_deferred()


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


func _cuadros(n: int) -> void:
	for i in n:
		await process_frame


func _buscar() -> void:
	_p = get_first_node_in_group("pintor") as Pintor
	_c = _p.seguir as Caminante
	_m = get_first_node_in_group("menu") as Menu


func _pulsar(k: Key, abajo: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = abajo
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tecla(k: Key, cuadros := 2) -> void:
	_pulsar(k, true)
	await _cuadros(cuadros)
	_pulsar(k, false)
	await _cuadros(3)


func _boton(id: String) -> void:
	(_m._pantalla.nodo(id) as Button).pressed.emit()
	await _cuadros(3)


func _nota() -> String:
	return (_m._pantalla.nodo("nota") as Label).text


func _foto(nombre: String) -> void:
	if not _fotos:
		return
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is Probador:
			n.visible = false
	await _cuadros(40)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
	print("> %s/%s.png" % [_dir, nombre])


func _hacer() -> void:
	Memoria.nueva()
	change_scene_to_file(ESCENA)
	await _cuadros(30)
	_buscar()
	await _camara()
	await _menu()
	await _partida()
	for i in range(1, 4):
		Memoria.borrar_partida(i)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Memoria.carpeta))
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> FIN")
	quit(1 if _fallos else 0)


func _camara() -> void:
	for i in 60:
		_p.acercar(0.9)
	await _cuadros(90)
	_ok(is_equal_approx(_p.metros, _p.metros_max) and _p.metros_max <= 18.0, "alejar se para en el máximo (%.1f m)" % _p.metros)
	await _foto("zoom-maximo")
	_p.encuadrar(_p.metros_inicio)
	await _tecla(KEY_E, 40)
	await _cuadros(60)
	_ok(_p.giro_extra > 45.0, "mantener E gira la cámara (%.0f°)" % _p.giro_extra)
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_RIGHT
	e.relative = Vector2(100, 0)
	var antes := _p.giro_jugador()
	_p._unhandled_input(e)
	_ok(is_equal_approx(_p.giro_jugador(), antes - 100.0 * _p.giro_raton), "arrastrar con el botón derecho gira")
	# «Arriba» sigue siendo hacia el fondo de la pantalla con la cámara girada.
	for giro: float in [0.0, 90.0, 180.0, 270.0]:
		_p.poner_giro(giro)
		await _cuadros(3)
		_c.global_position.y = _c.suelo_en(_c.global_position)
		var p0 := _c.global_position
		var pantalla := _p.proyectar(p0)
		_pulsar(KEY_W, true)
		await _cuadros(20)
		var va := _c.velocity
		_pulsar(KEY_W, false)
		await _cuadros(20)
		var hacia := _p.proyectar(p0 + va) - _p.proyectar(p0)
		_ok(va.length() < 0.1 or (hacia.y < 0.0 and absf(hacia.x) < absf(hacia.y) * 0.2), "con la cámara a %d°, arriba va hacia arriba (%s, desde %s)" % [giro, hacia, pantalla])
		_c.global_position = p0
		_p.foco = p0
		await _foto("camara-%d" % giro)
	# Una cutscene toma la cámara y al soltarla vuelve al giro de quien juega.
	_p.poner_giro(60.0)
	_p.tomar(self)
	_p.giro_extra = 10.0
	_p.girar(90.0)
	_p.soltar(self)
	await _cuadros(240)
	_ok(absf(_p.giro_extra - 60.0) < 0.1, "tras una cutscene la cámara vuelve a su giro (%.1f°)" % _p.giro_extra)


func _menu() -> void:
	_ok(_m != null and not _m.abierto(), "el menú está en la escena, cerrado")
	await _tecla(KEY_ESCAPE)
	_ok(_m.pantalla() == "pausa" and paused, "Esc abre la pausa y para el juego")
	await _foto("menu-pausa")
	await _tecla(KEY_ESCAPE)
	_ok(not _m.abierto() and not paused, "Esc otra vez la cierra y el juego sigue")
	await _tecla(KEY_I)
	_ok(_m.pantalla() == "bolsa" and (_m._pantalla.nodo("vacia") as Label).text != "", "I abre la bolsa y dice que está vacía")
	await _tecla(KEY_I)
	_ok(not _m.abierto(), "I la cierra")
	var llave := current_scene.get_node("Pueblo/LlaveTorre/Cogible") as Cogible
	llave.usar_accion(0)
	Memoria.coger("moneda-vieja", 3)
	await _tecla(KEY_I)
	var texto := (_m._pantalla.nodo("lista") as Label).text
	_ok(texto.contains(llave.nombre) and texto.contains("Moneda vieja ×3"), "la bolsa enseña los nombres y cuántas hay («%s»)" % texto)
	await _foto("menu-bolsa")
	await _tecla(KEY_ESCAPE)
	_ok(_m.pantalla() == "pausa", "de la bolsa, Esc va a la pausa")
	await _tecla(KEY_ESCAPE)
	_p.tomar(self)
	await _tecla(KEY_ESCAPE)
	_ok(not _m.abierto(), "durante una cutscene no se abre")
	_p.soltar(self)
	await _cuadros(5)


func _partida() -> void:
	var sitio := _c.global_position
	await _tecla(KEY_ESCAPE)
	await _boton("cargar")
	await _boton("ranura1")
	_ok(_nota().contains("no hay"), "cargar una ranura vacía lo dice («%s»)" % _nota())
	await _boton("volver")
	await _boton("guardar")
	await _boton("ranura1")
	_ok(Memoria.hay(1) and _nota() == "Guardada", "guarda en la ranura 1 («%s»)" % _nota())
	await _foto("menu-guardar")
	var fecha := FileAccess.get_modified_time("%s/1.json" % Memoria.carpeta)
	await _boton("ranura1")
	_ok(_nota().contains("otra vez") and FileAccess.get_modified_time("%s/1.json" % Memoria.carpeta) == fecha, "pisar una partida pide confirmarlo")
	await _tecla(KEY_ESCAPE)
	await _tecla(KEY_ESCAPE)
	_ok(not _m.abierto(), "se vuelve al juego")
	# Algo cambia después de guardar; al cargar, se deshace.
	Memoria.soltar("moneda-vieja", 3)
	_c.global_position += Vector3(2.0, 0.0, 0.0)
	await _tecla(KEY_ESCAPE)
	await _boton("cargar")
	await _boton("ranura1")
	_ok(_m.abierto() and Memoria.lleva("moneda-vieja") == 0, "cargar pide confirmarlo")
	await _boton("ranura1")
	await Viaje.avisos.terminado
	await _cuadros(5)
	_buscar()
	_ok(not paused and _m != null and not _m.abierto(), "tras cargar, el juego sigue y el menú está cerrado")
	_ok(Memoria.lleva("moneda-vieja") == 3, "al cargar vuelve lo que se llevaba")
	_ok(Vector2(_c.global_position.x - sitio.x, _c.global_position.z - sitio.z).length() < 0.1, "y se está donde se guardó (%s, era %s)" % [_c.global_position, sitio])
	_ok(not (current_scene.get_node("Pueblo/LlaveTorre") as Node3D).visible, "la llave cogida sigue cogida")
	_ok(not _c.bloqueado, "y se puede andar")
