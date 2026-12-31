class_name Conversacion
extends Node
## Junta un `Dialogo`, la `Vineta` y las `Respuestas`: quien juega elige qué contestar. Un nodo en la escena
## (el `Npc` lo crea solo si falta). No pausa el juego: mientras dura, el personaje se queda quieto mirando
## al NPC (`Caminante.bloqueado`, y el botón del Interactor se apaga) para que las flechas elijan; al acabar,
## sea como sea, vuelve todo a como estaba.
##
## Teclas: F o Intro avanzan y eligen la marcada; 1 a 5 eligen; arriba y abajo marcan; Esc o B (mando) cortan.
## Mando: cruceta o stick para marcar, A elige. La pulsación que completa el texto no elige nunca, y las
## respuestas tardan un instante en poder elegirse (`Respuestas.GRACIA`). Se capturan en `_input`, antes
## que el Interactor, y solo mientras hay conversación.

signal empezada(quien: String)
## Ha elegido una respuesta: {texto, id, indice, nodo}.
signal elegida(respuesta: Dictionary)
signal terminada(quien: String)

## Quien juega. Si no se pone: el del Interactor, o el que sigue el Pintor.
@export var caminante: Caminante

const _UMBRAL_STICK := 0.6

var _dialogo: Dialogo
var _npc: Npc
var _vineta: Vineta
var _respuestas: Respuestas
var _interactor: Node
var _activa := false
var _cerrando := false
var _bloqueo_antes := false
var _interactor_antes := true
var _ancho_antes := false
var _tandas: Array[Dictionary] = []
var _tanda := 0
var _linea := 0
var _propios: Array[Node] = []
var _stick_arriba := false
var _stick_abajo := false


func _ready() -> void:
	add_to_group("conversacion")
	_respuestas = Respuestas.new()
	_respuestas.name = "Respuestas"
	add_child(_respuestas)
	_respuestas.elegida.connect(_al_elegir)


func _exit_tree() -> void:
	if _activa:
		terminar()


## Hay una conversación en marcha.
func esta_activa() -> bool:
	return _activa


## Con quién se habla; nulo si no hay conversación.
func interlocutor() -> Npc:
	return _npc if _activa else null


## Empieza a hablar con este NPC. Falso, sin cambiar nada, si ya hay una conversación, si algo más tiene la
## cámara (una cutscene), si no hay nadie que hable o si el diálogo no tiene entrada que se cumpla.
func hablar(npc: Npc, dialogo: Dialogo) -> bool:
	if _activa or not is_instance_valid(npc) or not npc.is_inside_tree() or dialogo == null:
		return false
	if caminante == null:
		caminante = _buscar_caminante()
	if caminante == null:
		push_warning("Conversacion: no hay a quién dejar quieto (falta el Caminante)")
		return false
	var pintor := Pintor.de(self)
	if pintor and pintor.mando_de != null and is_instance_valid(pintor.mando_de) and not pintor.mando_de is PrimeraPersona:
		return false
	_vineta = Vista.primero(self, "vineta") as Vineta
	if _vineta == null:
		_vineta = Vineta.new()
		get_parent().add_child(_vineta)
	if _vineta.abierta() or not dialogo.empezar():
		return false
	_respuestas.vineta = _vineta
	_npc = npc
	_dialogo = dialogo
	_activa = true
	_cerrando = false
	_bloqueo_antes = caminante.bloqueado
	caminante.bloqueado = true
	_interactor = _buscar_interactor()
	if _interactor:
		_interactor_antes = _interactor.activo
		_interactor.activo = false
	_ancho_antes = _vineta.ancho_completo
	_vineta.ancho_completo = true
	if not _vineta.cerrada.is_connected(_al_cerrar_vineta):
		_vineta.cerrada.connect(_al_cerrar_vineta)
	if not _vineta.escrita.is_connected(_al_escribir):
		_vineta.escrita.connect(_al_escribir)
	_mirarse(pintor)
	empezada.emit(npc.personaje)
	_mostrar_nodo()
	return _activa


## Corta la conversación aquí. Lo que ya se hubiera aplicado a la Memoria se queda.
func terminar() -> void:
	if not _activa:
		return
	_activa = false
	var quien := _npc.personaje if is_instance_valid(_npc) else ""
	if is_instance_valid(_respuestas):
		_respuestas.ocultar()
	if is_instance_valid(_vineta):
		_vineta.ancho_completo = _ancho_antes
		if _vineta.abierta():
			_cerrando = true
			_vineta.cerrar()
			_cerrando = false
	if is_instance_valid(caminante):
		caminante.bloqueado = _bloqueo_antes
	if is_instance_valid(_interactor):
		_interactor.activo = _interactor_antes
	if is_instance_valid(_npc):
		_npc.dejar_de_hablar()
	for m in _propios:
		if is_instance_valid(m):
			m.free()
	_propios.clear()
	_tandas.clear()
	if _dialogo:
		_dialogo.terminar()
	_npc = null
	terminada.emit(quien)


func _process(_delta: float) -> void:
	if not _activa:
		return
	var pintor := Pintor.de(self)
	if not is_instance_valid(_npc) or not _npc.is_inside_tree() or not is_instance_valid(caminante) or not is_instance_valid(_vineta):
		terminar()
	elif pintor and pintor.mando_de != null and is_instance_valid(pintor.mando_de) and not pintor.mando_de is PrimeraPersona:
		terminar() # una cutscene se lleva la cámara y la viñeta
	elif not caminante.bloqueado:
		caminante.bloqueado = true # otro lo soltó por su cuenta: la conversación sigue


# ---------- Qué se enseña ----------

## Las líneas del nodo, de una en una en la viñeta, y al acabar la última salen las respuestas.
func _mostrar_nodo() -> void:
	_respuestas.ocultar()
	var lineas := _dialogo.lineas()
	if lineas.is_empty():
		if not _dialogo.hay_respuestas():
			_siguiente_nodo()
			return
		if not _vineta.abierta() or _tandas.is_empty():
			lineas = [{"texto": "…", "animo": "", "gesto": "", "quien": ""}]
	_tandas.clear()
	for l in lineas:
		var quien: String = l.quien if l.quien != "" else _npc.personaje
		if _tandas.is_empty() or _tandas[-1].quien != quien:
			_tandas.append({"quien": quien, "lineas": [], "gestos": []})
		_tandas[-1].lineas.append(("[%s] " % l.animo if l.animo != "" else "") + l.texto)
		_tandas[-1].gestos.append(l.gesto)
	_tanda = 0
	if _tandas.is_empty():
		_mostrar_respuestas()
	else:
		_decir_tanda()


func _decir_tanda() -> void:
	var t := _tandas[_tanda]
	_linea = 0
	_vineta.decir(_modelo_de(t.quien), _nombre_de(t.quien), PackedStringArray(t.lineas))
	_gesto(t.quien, t.gestos[0])


func _al_escribir() -> void:
	if not _activa or _tandas.is_empty() or _tanda < _tandas.size() - 1 or not _vineta.en_ultima():
		return
	_mostrar_respuestas()


func _mostrar_respuestas() -> void:
	if _dialogo.hay_respuestas():
		_respuestas.mostrar(_dialogo.respuestas())


func _siguiente_nodo() -> void:
	_dialogo.seguir()
	if _dialogo.acabado():
		terminar()
	else:
		_mostrar_nodo()


func _al_elegir(i: int) -> void:
	if not _activa:
		return
	var fila := _dialogo.respuestas()[i]
	var dicho := {"texto": fila.texto, "id": fila.id, "indice": fila.indice, "nodo": _dialogo.nodo}
	if not _dialogo.elegir(i):
		return
	elegida.emit(dicho)
	if not _activa:
		return
	if _dialogo.acabado():
		terminar()
	else:
		_tandas.clear()
		_mostrar_nodo()


func _al_cerrar_vineta() -> void:
	if _activa and not _cerrando:
		terminar() # otro la cerró (una cutscene, por ejemplo)


# ---------- Teclas y mando ----------

func _input(evento: InputEvent) -> void:
	if not _activa:
		return
	if evento is InputEventKey:
		_tecla(evento)
	elif evento is InputEventJoypadButton:
		_boton(evento)
	elif evento is InputEventJoypadMotion and evento.axis == JOY_AXIS_LEFT_Y:
		var arriba: bool = evento.axis_value < -_UMBRAL_STICK
		var abajo: bool = evento.axis_value > _UMBRAL_STICK
		if arriba and not _stick_arriba and _respuestas.visibles():
			_respuestas.mover(-1)
		if abajo and not _stick_abajo and _respuestas.visibles():
			_respuestas.mover(1)
		_stick_arriba = arriba
		_stick_abajo = abajo


func _tecla(evento: InputEventKey) -> void:
	var clave := evento.keycode
	if clave == KEY_ESCAPE or evento.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if evento.pressed and not evento.echo:
			terminar()
		return
	var confirma := clave == KEY_F or clave == KEY_ENTER or clave == KEY_KP_ENTER
	var abajo := clave == KEY_DOWN
	var arriba := clave == KEY_UP
	var numero := -1
	if clave >= KEY_1 and clave <= KEY_5:
		numero = clave - KEY_1 + 1
	elif clave >= KEY_KP_1 and clave <= KEY_KP_5:
		numero = clave - KEY_KP_1 + 1
	if not (confirma or ((abajo or arriba or numero > 0) and _respuestas.visibles())):
		return
	get_viewport().set_input_as_handled()
	if not evento.pressed or (evento.echo and not abajo and not arriba):
		return
	if confirma:
		_confirmar()
	elif numero > 0:
		_respuestas.elegir_numero(numero)
	elif abajo:
		_respuestas.mover(1)
	else:
		_respuestas.mover(-1)


func _boton(evento: InputEventJoypadButton) -> void:
	var b := evento.button_index
	if b not in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		return
	if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN] and not _respuestas.visibles():
		return
	get_viewport().set_input_as_handled()
	if not evento.pressed:
		return
	match b:
		JOY_BUTTON_A: _confirmar()
		JOY_BUTTON_B: terminar()
		JOY_BUTTON_DPAD_UP: _respuestas.mover(-1)
		JOY_BUTTON_DPAD_DOWN: _respuestas.mover(1)


## Lo que hace «aceptar»: completar el texto (y nada más), pasar de línea, de tanda, elegir o seguir.
func _confirmar() -> void:
	if _vineta.escribiendo():
		_vineta.avanzar()
	elif not _vineta.en_ultima():
		_vineta.avanzar()
		_linea += 1
		_gesto(_tandas[_tanda].quien, _tandas[_tanda].gestos[_linea])
	elif _tanda + 1 < _tandas.size():
		_tanda += 1
		_decir_tanda()
	elif _respuestas.visibles():
		_respuestas.confirmar()
	elif not _dialogo.hay_respuestas():
		_siguiente_nodo()


# ---------- Quién es quién ----------

func _buscar_caminante() -> Caminante:
	var i := _buscar_interactor()
	if i and i.caminante:
		return i.caminante
	var p := Pintor.de(self)
	return p.seguir as Caminante if p else null


func _buscar_interactor() -> Node:
	for n in get_tree().root.find_children("*", "Interactor", true, false):
		if n.get_viewport() == get_viewport():
			return n
	return null


## El id del personaje que lleva este modelo, o «».
func _id_de(modelo: Node) -> String:
	var ruta := modelo.scene_file_path if modelo else ""
	return ruta.get_base_dir().get_file() if ruta.begins_with(Personaje.CARPETA + "/") else ""


func _modelo_de(quien: String) -> Node3D:
	if quien == _npc.personaje:
		return _npc.modelo
	if quien == _id_de(caminante.modelo):
		return caminante.modelo
	var ruta := Personaje.ruta_modelo(quien)
	if not ResourceLoader.exists(ruta):
		return null
	var m := (load(ruta) as PackedScene).instantiate() as Node3D
	_propios.append(m)
	return m


func _nombre_de(quien: String) -> String:
	var p := Personaje.leer(quien)
	return p.nombre.split(",")[0].strip_edges() if p else quien.capitalize()


func _gesto(quien: String, gesto: String) -> void:
	if gesto == "":
		return
	if quien == _npc.personaje:
		_npc.gesto(gesto)
	elif quien == _id_de(caminante.modelo):
		caminante.gesto(gesto)


## Cada uno mira al otro. En primera persona la vista es de quien juega y no se le gira el modelo.
func _mirarse(pintor: Pintor) -> void:
	_npc.mirar_a(caminante.global_position)
	var hacia := _npc.global_position - caminante.global_position
	var en_primera := pintor != null and pintor.mando_de is PrimeraPersona
	# Sentado, no se gira el cuerpo entero hacia el otro: se queda en su asiento.
	if not en_primera and not caminante.sentado and Vector2(hacia.x, hacia.z).length() > 0.05:
		caminante.modelo.rotation.y = atan2(hacia.x, hacia.z)
