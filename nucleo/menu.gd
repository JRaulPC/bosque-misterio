class_name Menu
extends CanvasLayer
## Menú de pausa, partidas guardadas y bolsa. Lo pone `Interactor` en la escena que se juega; no hay que colocarlo.
##
## Esc o Start abren y cierran la pausa; I o Select, la bolsa. Mientras está abierto, el juego se para.
## Las pantallas salen de `interfaz/pantalla.gd` y su aspecto, de la skin: aquí solo está lo que hace cada botón.

const RANURAS := 3
const POR_COLUMNA := 8
const SKIN := "noche"

var _pantalla: Pantalla
## Falso, la pantalla de partidas carga; verdadero, guarda.
var _guardando := true
## Lo que pide una segunda pulsación para hacerse (salir, cargar encima, pisar una partida).
var _confirma := ""
var _raton := Input.MOUSE_MODE_VISIBLE
var _pausado_por_mi := false


func _ready() -> void:
	add_to_group("menu")
	layer = 40 # por encima de la viñeta, la carta y las cutscenes; por debajo del fundido de Viaje
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pantalla = Pantalla.new()
	add_child(_pantalla)
	_pantalla.pulsado.connect(_pulsado)
	_pantalla.cambiado.connect(_cambiado)
	_pantalla.visible = false


func _exit_tree() -> void:
	# Si la escena se va con el menú abierto, la siguiente no puede empezar parada.
	if _pausado_por_mi:
		get_tree().paused = false


func abierto() -> bool:
	return _pantalla.visible


## La pantalla que se ve («pausa», «partidas», «bolsa», «ajustes»), o vacío.
func pantalla() -> String:
	return _pantalla.clave if abierto() else ""


## Abre una pantalla. Falso si ahora no se puede: se viaja, hay una cutscene, una conversación o una carta abierta.
func abrir(cual := "pausa") -> bool:
	if not abierto():
		if not _se_puede():
			return false
		_raton = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
		_pausado_por_mi = true
	_pantalla.visible = true
	_mostrar(cual)
	_pantalla.entrar()
	return true


func cerrar() -> void:
	if not abierto():
		return
	_pantalla.visible = false
	_confirma = ""
	get_tree().paused = false
	_pausado_por_mi = false
	Input.mouse_mode = _raton


func _se_puede() -> bool:
	if Viaje.viajando() or get_tree().paused:
		return false
	var p := Pintor.de(self)
	if p == null or not Viaje._libre_camara(p):
		return false
	for n in Vista.grupo(self, "lector"):
		if n.call("abierto"):
			return false
	var c := Vista.primero(self, "conversacion") as Conversacion
	return c == null or not c.esta_activa()


# Abierto, manda antes que nadie; cerrado, solo recoge lo que nadie ha querido (Esc también cierra cartas y conversaciones).
func _input(evento: InputEvent) -> void:
	if abierto() and _atajo(evento):
		get_viewport().set_input_as_handled()


func _unhandled_input(evento: InputEvent) -> void:
	if not abierto() and _atajo(evento):
		get_viewport().set_input_as_handled()


func _atajo(evento: InputEvent) -> bool:
	if not evento.is_pressed() or evento.is_echo():
		return false
	var tecla := (evento as InputEventKey).keycode if evento is InputEventKey else KEY_NONE
	var boton := (evento as InputEventJoypadButton).button_index if evento is InputEventJoypadButton else JOY_BUTTON_INVALID
	if tecla == KEY_I or boton == JOY_BUTTON_BACK:
		if pantalla() == "bolsa":
			cerrar()
			return true
		return abrir("bolsa")
	if tecla == KEY_ESCAPE or boton == JOY_BUTTON_START:
		if not abierto():
			return abrir("pausa")
		_atras()
		return true
	if boton == JOY_BUTTON_B and abierto():
		_atras()
		return true
	return false


## De una pantalla de dentro a la pausa, y de la pausa al juego.
func _atras() -> void:
	if pantalla() == "pausa":
		cerrar()
	else:
		_mostrar("pausa")


# ---------- Pantallas ----------

func _mostrar(cual: String) -> void:
	_confirma = ""
	_pantalla.montar(cual, SkinUI.abrir(SKIN))
	match cual:
		"partidas": _pintar_partidas()
		"bolsa": _pintar_bolsa()
		"ajustes":
			# Todavía no hay música ni sonidos que regular.
			for id: String in ["rotulo_musica", "musica", "rotulo_sonidos", "sonidos"]:
				_pantalla.nodo(id).visible = false
			_pantalla.poner("completa", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	_pantalla.enfocar()


func _pintar_partidas() -> void:
	_pantalla.poner("titulo", "Guardar" if _guardando else "Cargar")
	_pantalla.poner("nota", "Elige dónde guardar" if _guardando else "Elige qué partida cargar")
	for i in range(1, RANURAS + 1):
		_pantalla.poner("ranura%d" % i, _rotulo(i))


func _rotulo(ranura: int) -> String:
	var r := Memoria.resumen(ranura)
	if r.is_empty():
		return "%d · %s" % [ranura, "No se puede leer" if Memoria.hay(ranura) else "Vacía"]
	# La fecha se guarda «2026-12-30 22:50:30».
	var f := (r.fecha as String).split(" ")
	var dia := f[0].split("-")
	var cuando := "%s/%s %s" % [dia[2], dia[1], f[1].left(5)] if f.size() == 2 and dia.size() == 3 else ""
	var lugar := (r.escena as String).get_file().get_basename().trim_prefix("prueba-").replace("-", " ").replace("_", " ")
	return " · ".join(PackedStringArray([str(ranura), lugar.left(1).to_upper() + lugar.substr(1), cuando]))


func _pintar_bolsa() -> void:
	var lineas := PackedStringArray()
	var bolsa := Memoria.bolsa()
	for cosa: String in bolsa:
		lineas.append(Memoria.nombre_de(cosa) + (" ×%d" % bolsa[cosa] if bolsa[cosa] > 1 else ""))
	if lineas.size() > POR_COLUMNA * 2:
		var sobran := lineas.size() - POR_COLUMNA * 2 + 1
		lineas.resize(POR_COLUMNA * 2 - 1)
		lineas.append("y %d cosas más" % sobran)
	_pantalla.poner("lista", "\n".join(lineas.slice(0, POR_COLUMNA)))
	_pantalla.poner("lista2", "\n".join(lineas.slice(POR_COLUMNA)))
	_pantalla.poner("vacia", "No llevas nada" if lineas.is_empty() else "")


# ---------- Botones ----------

func _pulsado(id: String) -> void:
	if id != _confirma and not id.begins_with("ranura"):
		_confirma = ""
	match id:
		"continuar": cerrar()
		"bolsa", "ajustes": _mostrar(id)
		"volver": _mostrar("pausa")
		"guardar":
			var motivo := _por_que_no_guardar()
			if motivo != "":
				_pantalla.poner("nota", motivo)
				return
			_guardando = true
			_mostrar("partidas")
		"cargar":
			_guardando = false
			_mostrar("partidas")
		"salir":
			if _confirmado(id, "Se pierde lo que no hayas guardado. Pulsa otra vez para salir"):
				get_tree().quit()
		"ranura1", "ranura2", "ranura3":
			var n := id.trim_prefix("ranura").to_int()
			if _guardando:
				_guardar(n)
			else:
				_cargar(n)


## Verdadero a la segunda pulsación seguida; a la primera, avisa.
func _confirmado(que: String, aviso: String) -> bool:
	if _confirma == que:
		_confirma = ""
		return true
	_confirma = que
	_pantalla.poner("nota", aviso)
	return false


func _por_que_no_guardar() -> String:
	var p := Pintor.de(self)
	var c: Caminante = p.seguir as Caminante if p else null
	if c == null:
		return "Aquí no se puede guardar"
	return "Levántate para poder guardar" if c.sentado else ""


func _guardar(n: int) -> void:
	if Memoria.hay(n) and not _confirmado("ranura%d" % n, "Ahí ya hay una partida. Pulsa otra vez para sustituirla"):
		return
	var bien := Viaje.anotar_sitio(get_tree()) and Memoria.guardar(n)
	_pantalla.poner("ranura%d" % n, _rotulo(n))
	_pantalla.poner("nota", "Guardada" if bien else "No se ha podido guardar")


func _cargar(n: int) -> void:
	var r := Memoria.resumen(n)
	if r.is_empty():
		_confirma = ""
		_pantalla.poner("nota", "No se puede leer esa partida" if Memoria.hay(n) else "Ahí no hay ninguna partida")
		return
	if not ResourceLoader.exists(r.escena):
		_confirma = ""
		_pantalla.poner("nota", "El lugar de esa partida ya no existe")
		return
	if not _confirmado("ranura%d" % n, "Se pierde lo que no hayas guardado. Pulsa otra vez para cargar"):
		return
	if not Memoria.cargar(n):
		_pantalla.poner("nota", "No se puede leer esa partida")
		return
	cerrar()
	Viaje.reanudar(get_tree())


func _cambiado(id: String, valor: Variant) -> void:
	if id == "completa":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if valor else DisplayServer.WINDOW_MODE_WINDOWED)
