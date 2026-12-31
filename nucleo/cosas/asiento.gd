class_name Asiento
extends Investigable
## Un sitio donde sentarse: una silla, un banco, un tocón. Ofrece «Sentarse»; el personaje camina hasta delante del asiento, se
## gira, se sienta y queda quieto (`Caminante.bloqueado`; si otro ya lo tenía bloqueado, lo sigue teniendo al levantarse).
## Mientras está sentado se ofrece «Levantarse»: F o A, o pulsar una dirección, en un sitio libre. Se suelta siempre, también
## si el asiento desaparece o cambia la escena. Un asiento ocupado (por el personaje o por un `Npc`) no se ofrece a otro.
## Sentado se puede hablar y mirar: la conversación no lo gira ni lo levanta.
##
## El modelo se sienta `Caminante.ATRAS` metros por delante del punto del asiento, mirando hacia `giro`: la animación de
## sentarse lleva la cadera hacia atrás hasta ese punto. Estado en la memoria: ninguno (nadie se queda sentado al guardar).

## Metros del suelo a la superficie del asiento. Sirve de 0,35 a 0,50: las piernas se ajustan (pies colgando si no llega).
@export_range(0.3, 0.6, 0.01) var altura_asiento := 0.42
## Dónde queda la cadera, en el espacio de este nodo (solo cuentan x y z): el centro del asiento.
@export var punto := Vector3.ZERO
## Hacia dónde mira quien se sienta, en grados respecto a este nodo (0 = hacia su +Z).
@export_range(-180.0, 180.0, 1.0) var giro := 0.0

## Quién lo ocupa ahora: el `Caminante` o un `Npc`. Nulo si está libre.
var ocupante: Node
## Se emite al sentarse alguien (ya sentado, no durante la animación) y al levantarse del todo.
signal sentado
signal levantado

enum { LIBRE, YENDO, GIRANDO, SENTANDO, SENTADO, LEVANTANDO }
## Segundos desde que se sentó del todo hasta que una dirección lo levanta: que soltar la tecla de andar no lo levante.
const ESPERA_DIRECCION := 0.5
## Hasta qué distancia del punto de pie se acepta que se ha llegado (si se atasca, no se sienta).
const LLEGADA := 0.7

var _estado := LIBRE
var _quien: Caminante
var _estaba_bloqueado := false
var _t := 0.0
var _giro_t := 0.0
var _yaw := 0.0
var _salida := Vector3.INF


func _init() -> void:
	accion = "Sentarse"
	altura = 1.0
	alcance = 2.2


# ---------- Dónde ----------

## Hacia dónde mira quien se sienta, en el mundo (radianes; el modelo mira a +Z con 0).
func rumbo_global() -> float:
	return global_rotation.y + deg_to_rad(giro)


## El centro del asiento, en el mundo.
func punto_global() -> Vector3:
	return to_global(punto)


## Donde se pone de pie quien va a sentarse o se levanta: delante del asiento, en el suelo. El suelo es el del terreno si el asiento
## está sobre él; si está en otro piso (dentro de una casa, en un piso alto), es el de este nodo: ahí se queda quien se sienta.
func punto_de_pie() -> Vector3:
	var p := punto_global() + Vector3(sin(rumbo_global()), 0.0, cos(rumbo_global())) * Caminante.ATRAS
	var terreno := Vista.primero(self, "terreno") as Terreno
	var suelo := terreno.mapa.altura(p.x, p.z) + 0.05 if terreno and terreno.mapa else global_position.y
	p.y = suelo if absf(global_position.y - suelo) < 0.35 else global_position.y
	return p


func libre() -> bool:
	return ocupante == null or not is_instance_valid(ocupante)


## ¿Está sentado aquí el personaje que se maneja (del todo)?
func sentado_aqui() -> bool:
	return _estado == SENTADO


## Sienta a un `Npc` sin animación de entrada: lo hace él al empezar. Falso si ya está ocupado.
func ocupar(npc: Node) -> bool:
	if not libre() and ocupante != npc:
		return false
	ocupante = npc
	return true


## Lo contrario: el `Npc` ya no está aquí.
func desocupar(npc: Node) -> void:
	if ocupante == npc:
		ocupante = null


# ---------- Qué se ofrece ----------

func _nombre(i: int) -> String:
	if i != 0:
		return ""
	return "Levantarse" if _estado == SENTADO else "Sentarse"


func ofrecidas() -> Array[int]:
	var r: Array[int] = []
	if _estado == SENTADO:
		r.append(0)
	elif _estado == LIBRE and libre() and Memoria.cumple_todas(_si(0)):
		r.append(0)
	return r


func _hacer(i: int) -> void:
	if i != 0:
		return
	if _estado == SENTADO:
		levantar()
	elif _estado == LIBRE:
		_empezar()


# ---------- Sentarse ----------

func _empezar() -> void:
	var c := _el_personaje()
	if c == null or c.sentado or not libre():
		return
	_quien = c
	ocupante = c
	_estaba_bloqueado = c.bloqueado
	c.bloqueado = true
	c.parar()
	c.ir_a(punto_de_pie())
	if not c.llegado.is_connected(_ha_llegado):
		c.llegado.connect(_ha_llegado, CONNECT_ONE_SHOT)
	_estado = YENDO


func _ha_llegado() -> void:
	if _estado != YENDO or not is_instance_valid(_quien):
		return
	if Vector2(_quien.global_position.x - punto_de_pie().x, _quien.global_position.z - punto_de_pie().z).length() > LLEGADA:
		_soltar() # no ha podido llegar: se queda donde esté
		return
	_yaw = rumbo_global()
	_estado = GIRANDO
	_giro_t = 0.0


func _process(delta: float) -> void:
	if _quien == null or not is_instance_valid(_quien):
		if _estado != LIBRE:
			_soltar()
		return
	match _estado:
		GIRANDO:
			# Se coloca en el sitio y se gira hacia donde mira el asiento, y entonces se sienta.
			_giro_t += delta
			var p := punto_de_pie()
			_quien.global_position = _quien.global_position.move_toward(p, 2.0 * delta)
			_quien.modelo.rotation.y = lerp_angle(_quien.modelo.rotation.y, _yaw, 1.0 - exp(-16.0 * delta))
			var cerca := _quien.global_position.distance_to(p) < 0.03 or _giro_t > 0.6
			if cerca and absf(angle_difference(_quien.modelo.rotation.y, _yaw)) < 0.08 or _giro_t > 0.9:
				_quien.global_position = Vector3(p.x, _quien.global_position.y, p.z)
				_quien.modelo.rotation.y = _yaw
				_quien.sentarse(altura_asiento)
				_estado = SENTANDO
		SENTANDO:
			if _quien.sentado_del_todo():
				_estado = SENTADO
				_t = 0.0
				sentado.emit()
		SENTADO:
			_t += delta
			if _t > ESPERA_DIRECCION and _pide_direccion():
				levantar()
		LEVANTANDO:
			# Si se levanta hacia un lado (algo delante), se desliza hasta allí mientras se levanta: sin saltos.
			if _salida != Vector3.INF:
				var d := Vector3(_salida.x - _quien.global_position.x, 0.0, _salida.z - _quien.global_position.z)
				_quien.global_position += d.limit_length(0.5 * delta)
			if not _quien.sentado:
				_soltar()


func _input(evento: InputEvent) -> void:
	# F o A levantan, salvo que haya una viñeta o una carta abierta, que llevan esas teclas.
	if _estado != SENTADO or _t < ESPERA_DIRECCION:
		return
	var tecla: bool = evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_F
	var pad: bool = evento is InputEventJoypadButton and evento.pressed and evento.button_index == JOY_BUTTON_A
	if not (tecla or pad):
		return
	var vineta := Vista.primero(self, "vineta")
	if vineta and vineta.call("abierta"):
		return
	for lector in Vista.grupo(self, "lector"):
		if lector.call("abierto"):
			return
	get_viewport().set_input_as_handled()
	levantar()


## ¿Hay una dirección pulsada? (flechas, WASD o stick izquierdo)
func _pide_direccion() -> bool:
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if Input.is_action_pressed(a):
			return true
	for k in [KEY_A, KEY_D, KEY_W, KEY_S]:
		if Input.is_physical_key_pressed(k):
			return true
	return Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)).length() > 0.5


## Se levanta, en un sitio libre: delante del asiento o, si hay algo, un poco a un lado. Si no hay ninguno, se queda sentado.
func levantar() -> bool:
	if _estado != SENTADO or not is_instance_valid(_quien):
		return false
	var sitio := _sitio_libre()
	if sitio == Vector3.INF:
		return false
	_salida = sitio if sitio.distance_to(punto_de_pie()) > 0.01 else Vector3.INF
	_quien.levantarse()
	_estado = LEVANTANDO
	return true


func _sitio_libre() -> Vector3:
	var p := punto_de_pie()
	var lado := Vector3(cos(rumbo_global()), 0.0, -sin(rumbo_global()))
	for c in [p, p + lado * 0.55, p - lado * 0.55]:
		if _libre(c):
			return c
	return Vector3.INF


## ¿Cabe una persona ahí? Sin cuerpos de la escena en medio, y en terreno que se pisa.
func _libre(p: Vector3) -> bool:
	var terreno := Vista.primero(self, "terreno") as Terreno
	if terreno and terreno.mapa and not terreno.mapa.se_pasa(p.x, p.z):
		return false
	var forma := CylinderShape3D.new()
	forma.radius = 0.28
	forma.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 0.8, p.z))
	q.exclude = [_quien.get_rid()]
	for dato in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var otro := dato.collider as Node
		# El propio asiento (su cuerpo, si lo tiene) no cuenta: está detrás.
		if otro and not (get_parent() != null and (get_parent() == otro or get_parent().is_ancestor_of(otro))):
			return false
	return true


func _el_personaje() -> Caminante:
	for n in Vista.grupo(self, "destacado"):
		if n is Caminante:
			return n
	return null


# ---------- Soltar ----------

## Deja al personaje libre y de pie, pase lo que pase. Se llama al acabar de levantarse y al salir del árbol.
func _soltar() -> void:
	if is_instance_valid(_quien):
		if _quien.llegado.is_connected(_ha_llegado):
			_quien.llegado.disconnect(_ha_llegado)
		if _quien.sentado and _estado != LEVANTANDO:
			_quien.de_pie() # el asiento se va con alguien sentado: de pie sin animación
		if _estado == YENDO:
			_quien.parar()
		if not _estaba_bloqueado:
			_quien.bloqueado = false
	if _estado != LIBRE:
		levantado.emit()
	if ocupante == _quien:
		ocupante = null
	_quien = null
	_salida = Vector3.INF
	_estado = LIBRE


func _al_salir() -> void:
	if _estado != LIBRE:
		_soltar()
	elif ocupante != null and not is_instance_valid(ocupante):
		ocupante = null
