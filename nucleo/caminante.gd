class_name Caminante
extends CharacterBody3D
## Personaje que se maneja: flechas, WASD o mando. Mayúsculas para ir deprisa.
## Va pegado al suelo, choca con lo que esté en el grupo "solido" y no entra en el agua ni donde el mapa no deja pasar.

@export var paso := 1.5
@export var deprisa := 3.3
## Segundos que tarda en llegar a la velocidad pedida (caminando o deprisa) al arrancar, y en pararse al soltar.
@export_range(0.02, 0.5, 0.01) var arranque := 0.22
@export_range(0.02, 0.5, 0.01) var frenada := 0.16
## Nodo con el modelo y sus animaciones "quieto" y "caminar". Si además tiene "correr", la usa al ir deprisa.
@export var modelo: Node3D

## Ha llegado al destino de `ir_a` (o se ha atascado de camino).
signal llegado

var _suelo: Terreno
var _pintor: Pintor
var _anima: AnimationPlayer
var _pasarelas: Array = []
var _gesto := ""
## No lee mandos y se queda quieto, pero sigue animándose y puede hacer gestos.
var bloqueado := false
## Camino solo en línea recta hacia `_destino`.
var _yendo := false
var _destino := Vector3.ZERO
var _corre := false
var _atasco := 0.0
var _mejor := INF
## La velocidad que lleva (la del cuerpo, no la que se pide) y la que se mide de verdad, suavizada.
var _vel := Vector3.ZERO
var _rapidez := 0.0
## A qué velocidad (m/s) pisa el suelo el pie de apoyo en "caminar" y en "correr": se mide en las animaciones.
var _marcha := {}
var _corriendo := false
## De dónde a dónde fue en el último paso de física. La pantalla dibuja más veces que la física: entre paso y paso se enseña el punto intermedio.
var _desde := Vector3.ZERO
var _hasta := Vector3.ZERO
var _base_modelo := Vector3.ZERO
## Hacia dónde se gira el modelo mientras anda, o NAN si lo gira otro.
var _rumbo := NAN
## Verdadero desde que empieza a sentarse hasta que acaba de levantarse. `Asiento` lo usa; mientras tanto no anda.
var sentado := false
## Animación de fondo en lugar de "quieto" (hoy, "sentado"). Los gestos se hacen con la variante «sentado-gesto».
var postura := ""
## Altura del asiento en el que está sentado, en metros. La animación está hecha para `ASIENTO` y los pies se rehacen para esta.
var altura_asiento := ASIENTO

const ASIENTO := 0.42
## Cuánto se echa atrás la cadera al sentarse: el modelo queda esto por delante del centro del asiento (`persona.js`).
const ATRAS := 0.25


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_suelo = Vista.primero(self, "terreno") as Terreno
	_base_modelo = modelo.position
	_desde = global_position
	_hasta = global_position
	_animar()
	_hacer_solidos.call_deferred()


## Cambia de personaje con el juego en marcha. El modelo necesita las animaciones "quieto" y "caminar".
func cambiar_modelo(nuevo: Node3D) -> void:
	nuevo.transform = modelo.transform
	nuevo.position = _base_modelo # sin lo que se adelanta o atrasa entre dos pasos de física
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
	_anima.animation_finished.connect(_acabo_animacion)
	_gesto = ""
	_anima.play("quieto")
	# Las animaciones de andar se miden una vez: así la velocidad de reproducción sale de la velocidad real, sea cual sea el modelo.
	_marcha = {"caminar": Marcha.velocidad(modelo, _anima, "caminar"), "correr": Marcha.velocidad(modelo, _anima, "correr")}
	_anima.play("quieto")
	_anima.advance(0.0)


## Los gestos que sabe hacer este modelo, además de estar quieto, caminar, correr y sentarse.
func gestos() -> Array[String]:
	var lista: Array[String] = []
	for a in _anima.get_animation_list():
		if a not in ["quieto", "caminar", "correr", "RESET", "sentarse", "sentado", "levantarse"] and not a.begins_with("sentado-"):
			lista.append(a)
	return lista


## Hace un gesto. Los de una vez vuelven solos a "quieto"; los demás siguen hasta que camine o se pida "".
## Sentado, hace su variante «sentado-gesto» (solo la parte de arriba) y sigue sentado.
func gesto(nombre: String) -> void:
	if postura != "":
		_gesto = "%s-%s" % [postura, nombre] if _anima.has_animation("%s-%s" % [postura, nombre]) else ""
		return
	_gesto = nombre if _anima.has_animation(nombre) else ""


## Empieza a sentarse en un asiento de esa altura. El modelo tiene que estar ya en su sitio: `ATRAS` metros por delante del centro del
## asiento y mirando hacia donde mira quien se sienta. No lo bloquea: eso lo decide quien lo llama (`Asiento`).
func sentarse(altura := ASIENTO) -> void:
	if not _anima.has_animation("sentarse"):
		return
	sentado = true
	postura = "sentado"
	altura_asiento = altura
	_gesto = "sentarse"
	_anima.play("sentarse", 0.1)


## Se levanta. Cuando acaba la animación, `sentado` pasa a falso.
func levantarse() -> void:
	if not sentado:
		return
	postura = ""
	_gesto = "levantarse"
	if _anima.has_animation("levantarse"):
		_anima.play("levantarse", 0.1)
	else:
		sentado = false


## Ya está sentado, sin animación de entrada ni de salida en marcha.
func sentado_del_todo() -> bool:
	return sentado and postura == "sentado" and _gesto == ""


## De pie al momento, sin animación: para cuando el asiento desaparece con alguien sentado.
func de_pie() -> void:
	sentado = false
	postura = ""
	_gesto = ""
	if _anima:
		_anima.play("quieto", 0.0)


## La altura a la que se pisa en ese punto (terreno o pasarela).
func suelo_en(p: Vector3) -> float:
	return _altura(p)


func _acabo_animacion(nombre: StringName) -> void:
	_gesto = ""
	if nombre == &"levantarse" or (nombre == &"sentarse" and postura == ""):
		sentado = false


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
	# La velocidad sube y baja en un instante corto, sin saltos: así los pies tienen tiempo de llegar al ritmo.
	var meta := rumbo * (deprisa if corre else paso)
	var tiempo := arranque if meta.length() > _vel.length() else frenada
	_vel = _vel.move_toward(meta, maxf(maxf(meta.length(), _vel.length()), paso) / tiempo * delta)
	velocity = _vel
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
	_desde = antes
	_hasta = global_position
	_vel = Vector3(velocity.x, 0.0, velocity.z)
	var recorrido := Vector2(global_position.x - antes.x, global_position.z - antes.z).length()
	# Lo que avanza de verdad (contra una pared, nada): de ahí salen la animación y su ritmo.
	_rapidez = lerpf(_rapidez, recorrido / maxf(delta, 0.0001), 1.0 - exp(-25.0 * delta))
	# Sentándose o levantándose no anda, aunque algo lo empuje: la animación de una vez no se corta.
	var anda := _rapidez > 0.15 and not sentado
	# Mira hacia donde va de verdad, no hacia donde empuja el mando: así no se desliza de lado.
	_rumbo = atan2(_vel.x, _vel.z) if anda and _vel.length() > 0.3 else NAN
	var tiene_correr := _anima.has_animation("correr")
	if tiene_correr and _marcha.get("caminar", 0.0) > 0.0 and _marcha.get("correr", 0.0) > 0.0:
		# Cambia a correr cuando caminar iría demasiado deprisa para esa persona (con holgura, para que no vaya y venga).
		var cambio := sqrt(float(_marcha.caminar) * float(_marcha.correr)) * 1.15
		_corriendo = _rapidez > cambio * (0.95 if _corriendo else 1.05)
	else:
		_corriendo = corre and tiene_correr
	if not anda:
		_corriendo = false
	if anda:
		_gesto = ""
	var anim := ("correr" if _corriendo else "caminar") if anda else _gesto if _gesto != "" else postura if postura != "" else "quieto"
	var actual := _anima.current_animation
	if actual != anim:
		var fase := 0.0
		var andando := actual == "caminar" or actual == "correr"
		if anda and andando:
			fase = _anima.current_animation_position / maxf(_anima.current_animation_length, 0.01)
		elif anda:
			fase = 0.3 # los pies cruzándose, como al arrancar desde parado
		_anima.play(anim, 0.2 if anda else 0.3 if andando else 0.25)
		if anda and fase > 0.0:
			_anima.seek(fase * _anima.current_animation_length, true)
	if anda:
		var ref: float = _marcha.get(anim, 0.0)
		# Reproducida a (velocidad real / velocidad con que se hizo) el pie de apoyo no patina.
		# Sin «correr» (un animal), una sola animación hace de todo y puede ir mucho más deprisa que como se hizo.
		_anima.speed_scale = clampf(_rapidez / ref, 0.3, 1.7 if tiene_correr else 6.0) if ref > 0.1 else (1.45 if corre and not _corriendo else 1.0)
	else:
		_anima.speed_scale = 1.0


## Dónde se ve ahora: entre los dos últimos pasos de física. La cámara sigue este punto, no `global_position`, que avanza a saltos.
func punto_visto() -> Vector3:
	# Si lo ha movido otro (un salto, una cutscene, un asiento), está donde lo han puesto.
	if not _hasta.is_equal_approx(global_position) or _desde.distance_to(_hasta) > 0.5:
		return global_position
	return _desde.lerp(_hasta, clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0))


func _process(delta: float) -> void:
	if not _pintor:
		_pintor = Pintor.de(self)
		return
	if not is_nan(_rumbo):
		modelo.rotation.y = lerp_angle(modelo.rotation.y, _rumbo, 1.0 - exp(-11.0 * delta))
	# Siempre fluida, aunque el estilo mueva el viento y el agua a saltos (`cuadros`): a 15 cuadros, andar parecía ir a tirones.
	_anima.advance(delta)
	_ajustar_pies()
	modelo.position = _base_modelo + punto_visto() - global_position


## Sentado en un asiento de otra altura, las piernas se rehacen para llegar al suelo (o colgar) como toca. En la animación de sentarse va poco a poco.
func _ajustar_pies() -> void:
	if not sentado:
		return
	var esq := modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	if esq == null:
		return
	var a := _anima.current_animation
	var u := _anima.current_animation_position / maxf(_anima.current_animation_length, 0.01)
	var f := 1.0
	if a == "sentarse":
		f = _suave(u)
	elif a == "levantarse":
		f = _suave(1.0 - u)
	Marcha.mover_cadera(esq, (altura_asiento - ASIENTO) * f)


static func _suave(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (6.0 * x - 15.0) + 10.0)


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
