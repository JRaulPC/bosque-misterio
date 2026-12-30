class_name Caminante
extends CharacterBody3D
## Personaje que se maneja: flechas, WASD o mando. Mayúsculas para ir deprisa.
## Va pegado al suelo, choca con lo que esté en el grupo "solido" y no entra en el agua ni donde el mapa no deja pasar.

@export var paso := 2.4
@export var deprisa := 4.6
## Nodo con el modelo y sus animaciones "quieto" y "caminar". Si además tiene "correr", la usa al ir deprisa.
@export var modelo: Node3D

## Ha llegado al destino de `ir_a` (o se ha atascado de camino).
signal llegado

var _suelo: Terreno
var _pintor: Pintor
var _anima: AnimationPlayer
var _pasarelas: Array = []
var _tiempo := 0.0
var _gesto := ""
## No lee mandos y se queda quieto, pero sigue animándose y puede hacer gestos.
var bloqueado := false
## Camino solo en línea recta hacia `_destino`.
var _yendo := false
var _destino := Vector3.ZERO
var _corre := false
var _atasco := 0.0
var _mejor := INF


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_suelo = Vista.primero(self, "terreno") as Terreno
	_animar()
	_hacer_solidos.call_deferred()


## Cambia de personaje con el juego en marcha. El modelo necesita las animaciones "quieto" y "caminar".
func cambiar_modelo(nuevo: Node3D) -> void:
	nuevo.transform = modelo.transform
	remove_child(modelo)
	modelo.queue_free()
	modelo = nuevo
	add_child(modelo)
	_animar()
	if _pintor:
		_pintor.vestir(modelo)


func _animar() -> void:
	_anima = modelo.find_child("AnimationPlayer", true, false)
	_anima.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Lo que una animación no mueve vuelve a su sitio: sin esto quedarían restos del gesto anterior.
	_anima.deterministic = true
	_anima.animation_finished.connect(func(_nombre: StringName) -> void: _gesto = "")
	_gesto = ""
	_anima.play("quieto")


## Los gestos que sabe hacer este modelo, además de estar quieto, caminar y correr.
func gestos() -> Array[String]:
	var lista: Array[String] = []
	for a in _anima.get_animation_list():
		if a not in ["quieto", "caminar", "correr", "RESET"]:
			lista.append(a)
	return lista


## Hace un gesto. Los de una vez vuelven solos a "quieto"; los demás siguen hasta que camine o se pida "".
func gesto(nombre: String) -> void:
	_gesto = nombre if _anima.has_animation(nombre) else ""


## Camina en línea recta hasta el destino, aunque esté bloqueado. Si se atasca más de 1,5 s, para y emite `llegado` igualmente.
func ir_a(destino: Vector3, corre := false) -> void:
	_destino = destino
	_corre = corre
	_atasco = 0.0
	_mejor = INF
	_yendo = true


## Deja de caminar hacia el destino, sin emitir `llegado`.
func parar() -> void:
	_yendo = false


func _physics_process(delta: float) -> void:
	if _yendo:
		_seguir_destino(delta)
		return
	if bloqueado:
		mover(Vector2.ZERO, false, delta)
		return
	var x := Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var y := Input.get_axis("ui_up", "ui_down") + float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	mover(Vector2(x, y).limit_length(), Input.is_physical_key_pressed(KEY_SHIFT), delta)


func _seguir_destino(delta: float) -> void:
	var falta := _destino - global_position
	falta.y = 0.0
	var velocidad := deprisa if _corre else paso
	if falta.length() <= maxf(0.1, velocidad * delta):
		_yendo = false
		mover(Vector2.ZERO, false, delta)
		llegado.emit()
		return
	_andar(falta.normalized(), _corre, delta)
	# Atasco: que no se acerque al destino, aunque se menee un poco (resbalar en la orilla no es avanzar).
	var d := falta.length()
	if d < _mejor - 0.05:
		_mejor = d
		_atasco = 0.0
	else:
		_atasco += delta
	if _atasco > 1.5:
		_yendo = false
		llegado.emit()


## `mando` es la dirección en pantalla: x a la derecha, y hacia abajo.
func mover(mando: Vector2, corre: bool, delta: float) -> void:
	var derecha := _pintor.derecha if _pintor else Vector3.RIGHT
	_andar(derecha * mando.x + derecha.cross(Vector3.UP) * mando.y, corre, delta)


## `rumbo` es la dirección en el mundo; su largo (0 a 1) es cuánto empuja.
func _andar(rumbo: Vector3, corre: bool, delta: float) -> void:
	velocity = rumbo * (deprisa if corre else paso)
	# Si el paso siguiente no se puede pisar, se resbala por el eje que sí.
	if not _pisable(global_position + velocity * delta * 3.0):
		if _pisable(global_position + Vector3(velocity.x, 0, 0) * delta * 3.0):
			velocity.z = 0.0
		elif _pisable(global_position + Vector3(0, 0, velocity.z) * delta * 3.0):
			velocity.x = 0.0
		else:
			velocity = Vector3.ZERO
	var antes := global_position
	move_and_slide()
	global_position.y = _altura(global_position)
	var recorrido := Vector2(global_position.x - antes.x, global_position.z - antes.z).length()
	var anda := recorrido > 0.2 * delta and rumbo.length() > 0.05
	if anda:
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(rumbo.x, rumbo.z), 1.0 - exp(-12.0 * delta))
	var corriendo := anda and corre and _anima.has_animation("correr")
	if anda:
		_gesto = ""
	var anim := "correr" if corriendo else "caminar" if anda else _gesto if _gesto != "" else "quieto"
	if _anima.current_animation != anim:
		_anima.play(anim, 0.15 if anda else 0.25)
	_anima.speed_scale = 1.45 if anda and corre and not corriendo else 1.0


func _process(_delta: float) -> void:
	if not _pintor:
		_pintor = Pintor.de(self)
		return
	# Las animaciones van a los mismos saltos que el resto del cuadro.
	_anima.advance(_pintor.tiempo - _tiempo)
	_tiempo = _pintor.tiempo


## Altura de la pasarela que haya en ese punto, o NAN.
func _pasarela(p: Vector3) -> float:
	for t: Array in _pasarelas:
		var l: Vector3 = (t[0] as Transform3D) * p
		if (t[1] as AABB).has_point(Vector3(l.x, (t[1] as AABB).get_center().y, l.z)):
			return t[2]
	return NAN


func _altura(p: Vector3) -> float:
	var y := _pasarela(p)
	return _suelo.mapa.altura(p.x, p.z) + 0.05 if is_nan(y) else y


func _pisable(p: Vector3) -> bool:
	return not is_nan(_pasarela(p)) or _suelo.mapa.se_pasa(p.x, p.z)


## Da cuerpo a las cosas colocadas a mano a partir del tamaño de su modelo.
func _hacer_solidos() -> void:
	# Una pasarela se pisa a la altura de su metadato "paso", medida desde su base.
	for n: Node3D in Vista.grupo(self, "pasarela"):
		var caja := _caja(n)
		_pasarelas.append([n.global_transform.affine_inverse(), caja, n.global_position.y + float(n.get_meta("paso", caja.end.y))])
	for n: Node3D in Vista.grupo(self, "solido"):
		var caja := _caja(n)
		var forma := BoxShape3D.new()
		# Los aleros sobresalen: el cuerpo es algo menor que el modelo.
		forma.size = Vector3(maxf(0.3, caja.size.x - 0.6), 8.0, maxf(0.3, caja.size.z - 0.6))
		var c := CollisionShape3D.new()
		c.shape = forma
		c.position = caja.get_center()
		var cuerpo := StaticBody3D.new()
		cuerpo.add_child(c)
		n.add_child(cuerpo)


func _caja(n: Node3D) -> AABB:
	var total := AABB()
	var primera := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var a := n.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		total = a if primera else total.merge(a)
		primera = false
	return total
