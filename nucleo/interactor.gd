class_name Interactor
extends CanvasLayer
## Botón para interactuar con las cosas del mundo (los Investigable). Nunca pausa: se sigue caminando.
##
## F, botón A del mando, o clic/toque en el botón. Con la viñeta abierta, la misma tecla pasa a la línea siguiente.
## Si la cosa ofrece una segunda acción, su botón va al lado: R, botón X del mando, o clic.
##
## Elige la cosa con tres cosas a la vez: cercanía, hacia dónde mira el personaje (o la cámara, en primera persona)
## y altura; y no la elige si hay una pared entre las dos.

@export var caminante: Caminante
@export var nombre := "Marga"
## Falso: no enseña el botón ni responde a F para usar cosas, pero la viñeta abierta sigue avanzando.
var activo := true

## Otra cosa le quita el botón a la actual si puntúa menos de esta fracción de lo que puntúa ella...
const RELEVO := 0.85
## ...y lo hace así durante este tiempo, en segundos: moviéndose poco a poco el botón no parpadea.
const ESPERA := 0.25
## Hasta dónde se puede mirar de lado para elegir una cosa (la actual aguanta un poco más), en grados.
const CONO := 100.0
const CONO_ACTUAL := 120.0
const CONO_PRIMERA := 50.0
const CONO_PRIMERA_ACTUAL := 62.0
## Y hasta dónde se puede mirar por encima o por debajo de la cosa en primera persona.
const ALTO_PRIMERA := 65.0
const ALTO_PRIMERA_ACTUAL := 75.0
## A menos de esta distancia no importa hacia dónde se mire: se está encima.
const PEGADO := 0.6
## Cuánto cuenta el ángulo en la puntuación: a 180° la distancia se multiplica por esto más uno.
const PESO_GIRO := 3.0
## Cuánto se puede bajar por debajo de los pies, y cuánto se perdona de pared pegada a la cosa.
const BAJADA := 1.2
const PARED_PEGADA := 0.25
## Distancia extra, pasado el alcance, a la que se cierra la viñeta.
const MARGEN_CIERRE := 2.5
const AMARILLO := Color("#F2C84B")
const OSCURO := Color("#1E1710")
## La segunda acción, más pálida para que se note cuál es la principal.
const CREMA := Color("#EADFC0")

var _boton: Button
var _boton2: Button
var _k := 1.0
var _mando := false
var _elegido: Investigable
## Qué acciones ofrece la elegida (0 principal, 1 segunda), en el orden de los botones.
var _acciones: Array[int] = []
var _con_segunda := false
var _rival: Investigable
var _rival_t := 0.0
## La cosa con la que se abrió la viñeta.
var _en_uso: Investigable
var _pintor: Pintor


func _ready() -> void:
	var letra := FontVariation.new()
	letra.base_font = preload("res://assets/fuentes/Fraunces.ttf")
	letra.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 550.0}
	_boton = _nuevo_boton(letra)
	_boton.pressed.connect(usar.bind(0))
	_boton2 = _nuevo_boton(letra)
	_boton2.pressed.connect(usar.bind(1))
	_medir()
	get_viewport().size_changed.connect(_medir)
	# El menú va con quien se maneja, y solo en la escena que se juega (no en las de un recuadro).
	if get_viewport() == get_tree().root and Vista.primero(self, "menu") == null:
		add_child(Menu.new())


func _nuevo_boton(letra: Font) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE # las flechas son para caminar
	b.add_theme_font_override("font", letra)
	for color: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(color, OSCURO)
	# El botón se come los gestos: el zoom del Pintor se le pasa a mano para que siga funcionando encima.
	b.gui_input.connect(_zoom_encima)
	b.modulate.a = 0.0
	b.visible = false
	add_child(b)
	return b


## El botón crece con la ventana, igual que la viñeta: las medidas son a 720 de alto.
func _medir() -> void:
	_k = get_viewport().get_visible_rect().size.y / 720.0
	for b: Button in [_boton, _boton2]:
		b.add_theme_font_size_override("font_size", roundi(20 * _k))
		for estado: String in ["normal", "hover", "pressed", "focus"]:
			var fondo := StyleBoxFlat.new()
			var color := AMARILLO if b == _boton else CREMA
			fondo.bg_color = color.lightened(0.15) if estado == "hover" else color
			fondo.set_corner_radius_all(roundi(22 * _k))
			fondo.content_margin_left = 16 * _k
			fondo.content_margin_right = 16 * _k
			b.add_theme_stylebox_override(estado, fondo)
		b.custom_minimum_size = Vector2(44, 44) * _k


func _input(evento: InputEvent) -> void:
	if evento is InputEventJoypadButton or evento is InputEventJoypadMotion:
		_mando = true
	elif evento is InputEventKey or evento is InputEventMouseButton:
		_mando = false
	else:
		return
	var vineta := _vineta()
	if vineta:
		vineta.set("tecla", "A" if _mando else "F")


func _unhandled_input(evento: InputEvent) -> void:
	var tecla: bool = evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_F
	var pad: bool = evento is InputEventJoypadButton and evento.pressed and evento.button_index == JOY_BUTTON_A
	var tecla2: bool = evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_R
	var pad2: bool = evento is InputEventJoypadButton and evento.pressed and evento.button_index == JOY_BUTTON_X
	if tecla or pad:
		usar(0)
		get_viewport().set_input_as_handled()
	elif tecla2 or pad2:
		usar(1)
		get_viewport().set_input_as_handled()


## Lo que hace F (`cual` 0) o R (`cual` 1): avanza la viñeta si está abierta; si no, hace esa acción de la cosa elegida.
func usar(cual := 0) -> void:
	if _lector_abierto():
		return
	var vineta := _vineta()
	if vineta and vineta.call("abierta"):
		if cual == 0:
			vineta.call("avanzar")
		return
	if not activo or not _elegido or not caminante or cual >= _acciones.size():
		return
	_en_uso = _elegido
	var cosa := _elegido
	var accion := _acciones[cual]
	var hacia := cosa.global_position - caminante.global_position
	# En primera persona el modelo sigue a la vista: girarlo daría tirones.
	if not _en_primera() and not caminante.sentado and Vector2(hacia.x, hacia.z).length() > 0.05:
		caminante.modelo.rotation.y = atan2(hacia.x, hacia.z)
	if not caminante.sentado and "mirar" in caminante.gestos():
		caminante.gesto("mirar")
	var dicho := cosa.usar_accion(accion)
	if vineta and not dicho.is_empty():
		vineta.call("decir", caminante.modelo, nombre, dicho)


func _en_primera() -> bool:
	return _pintor != null and _pintor.mando_de is PrimeraPersona


## Hay algo grande en pantalla (una carta, un libro) que lleva las teclas.
func _lector_abierto() -> bool:
	for n in Vista.grupo(self, "lector"):
		if n.call("abierto"):
			return true
	return false


func _process(delta: float) -> void:
	if not caminante:
		return
	if not _pintor:
		_pintor = Pintor.de(self)
	var vineta := _vineta()
	var abierta: bool = vineta != null and vineta.call("abierta")
	if abierta and _en_uso:
		if _planta(_en_uso) > _en_uso.alcance + MARGEN_CIERRE:
			vineta.call("cerrar")
			abierta = false
	if not abierta:
		_en_uso = null
	if abierta or not activo or _lector_abierto():
		_elegido = null
		_rival = null
	else:
		_elegido = _elegir(delta)
	_acciones = []
	if _elegido:
		_acciones = _elegido.ofrecidas()
	var ver := _elegido != null and _pintor != null and _pintor.delante(_punto(_elegido))
	if ver:
		var teclas := ["A", "X"] if _mando else ["F", "R"]
		_boton.text = "%s   %s" % [teclas[0], _elegido.texto(_acciones[0])]
		_boton.reset_size()
		_con_segunda = _acciones.size() > 1
		if _con_segunda:
			_boton2.text = "%s   %s" % [teclas[1], _elegido.texto(_acciones[1])]
			_boton2.reset_size()
		_poner(_elegido)
	# Aparece y desaparece en unos 0,15 s.
	var alfa := move_toward(_boton.modulate.a, 1.0 if ver else 0.0, delta / 0.15)
	_boton.modulate.a = alfa
	_boton2.modulate.a = alfa
	_boton.visible = alfa > 0.0
	_boton2.visible = alfa > 0.0 and _con_segunda
	var filtro := Control.MOUSE_FILTER_STOP if ver else Control.MOUSE_FILTER_IGNORE
	_boton.mouse_filter = filtro
	_boton2.mouse_filter = filtro


## Distancia en planta entre el personaje y una cosa.
func _planta(cosa: Node3D) -> float:
	var d := cosa.global_position - caminante.global_position
	return Vector2(d.x, d.z).length()


## El punto de la cosa que se mira y hacia el que se traza la línea de las paredes.
func _centro(cosa: Investigable) -> Vector3:
	return cosa.global_position + Vector3.UP * clampf(cosa.altura * 0.4, 0.2, 1.2)


## Cuánto se aparta de la mirada, en radianes: (de lado, de alto). La del personaje en planta, o la de la cámara
## en primera persona, donde mirar un poco más arriba o abajo importa menos que mirar de lado.
func _angulos(cosa: Investigable) -> Vector2:
	if _en_primera():
		var mira := -_pintor.ojo.basis.z
		var hacia := _centro(cosa) - _pintor.ojo.origin
		var lado := absf(Vector2(mira.x, mira.z).angle_to(Vector2(hacia.x, hacia.z)))
		return Vector2(lado, absf(asin(clampf(mira.y, -1.0, 1.0)) - asin(clampf(hacia.normalized().y, -1.0, 1.0))))
	var delante := caminante.modelo.global_basis.z
	var hacia := cosa.global_position - caminante.global_position
	return Vector2(absf(Vector2(delante.x, delante.z).angle_to(Vector2(hacia.x, hacia.z))), 0.0)


## Falso si hay algo sólido entre el personaje y la cosa (que no sea ella misma ni gente).
func _tapada(cosa: Investigable) -> bool:
	var espacio := caminante.get_world_3d().direct_space_state
	var hasta := _centro(cosa)
	var consulta := PhysicsRayQueryParameters3D.create(caminante.global_position + Vector3.UP * 1.1, hasta)
	consulta.exclude = [caminante.get_rid()]
	var propio := cosa.get_parent()
	for i in 4:
		var golpe := espacio.intersect_ray(consulta)
		if golpe.is_empty():
			return false
		var otro := golpe.collider as Node
		if otro is CharacterBody3D:
			consulta.exclude = consulta.exclude + [golpe.rid] # la lista que devuelve es una copia
			continue
		# El cuerpo de un mueble no tapa lo que hay dentro de él ni encima (una llave en el armario).
		if otro.is_in_group("mueble") and _dentro_de(otro, hasta):
			consulta.exclude = consulta.exclude + [golpe.rid]
			continue
		# Lo suyo no cuenta. Tampoco una pared pegada a la cosa: un cuadro cuelga de ella.
		return not (propio != null and (otro == propio or propio.is_ancestor_of(otro))) and (golpe.position as Vector3).distance_to(hasta) > PARED_PEGADA
	return false


## ¿Está el punto dentro de la caja de choque del cuerpo, o a menos de `PARED_PEGADA` de ella?
func _dentro_de(cuerpo: Node, p: Vector3) -> bool:
	for f in cuerpo.find_children("*", "CollisionShape3D", false, false):
		var caja := (f as CollisionShape3D).shape as BoxShape3D
		if caja:
			var l := (f as Node3D).to_local(p).abs()
			if l.x <= caja.size.x / 2 + PARED_PEGADA and l.y <= caja.size.y / 2 + PARED_PEGADA and l.z <= caja.size.z / 2 + PARED_PEGADA:
				return true
	return false


## Cuánto cuesta elegir esa cosa (menos es mejor), o INF si no se puede. La actual aguanta un poco más.
func _puntuar(cosa: Investigable, actual: bool) -> float:
	if cosa == null or not cosa.is_visible_in_tree():
		return INF
	var d := _planta(cosa)
	if d > cosa.alcance * (1.12 if actual else 1.0):
		return INF
	var sube := cosa.global_position.y - caminante.global_position.y
	if sube > cosa.alcance_alto * (1.1 if actual else 1.0) or sube < -BAJADA:
		return INF
	var giro := 0.0
	if d > PEGADO or _en_primera():
		var a := _angulos(cosa)
		var tope := (CONO_PRIMERA_ACTUAL if actual else CONO_PRIMERA) if _en_primera() else (CONO_ACTUAL if actual else CONO)
		if a.x > deg_to_rad(tope) or a.y > deg_to_rad(ALTO_PRIMERA_ACTUAL if actual else ALTO_PRIMERA):
			return INF
		giro = a.x + a.y * 0.1
	if cosa.ofrecidas().is_empty() or _tapada(cosa):
		return INF
	return d * (1.0 + PESO_GIRO * giro / PI) + absf(sube) * 0.5


## La mejor cosa. La actual se conserva salvo que otra puntúe claramente mejor durante un rato.
func _elegir(delta: float) -> Investigable:
	var mejor: Investigable = null
	var mejor_p := INF
	var actual_p := INF
	for n in Vista.grupo(self, "investigable"):
		var cosa := n as Investigable
		var p := _puntuar(cosa, cosa == _elegido)
		if cosa == _elegido:
			actual_p = p
		if p < mejor_p:
			mejor = cosa
			mejor_p = p
	if not is_instance_valid(_elegido) or actual_p == INF:
		_rival = null
		return mejor
	if mejor == _elegido or mejor_p > actual_p * RELEVO:
		_rival = null
		_rival_t = 0.0
		return _elegido
	if mejor != _rival:
		_rival = mejor
		_rival_t = 0.0
	_rival_t += delta
	return mejor if _rival_t >= ESPERA else _elegido


## El punto del mundo sobre el que cuelga el botón.
func _punto(cosa: Investigable) -> Vector3:
	return cosa.global_position + Vector3.UP * cosa.altura


func _poner(cosa: Investigable) -> void:
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	var p := _pintor.proyectar(_punto(cosa))
	var hueco := 8.0 * _k if _con_segunda else 0.0
	var tam := Vector2(_boton.size.x + (hueco + _boton2.size.x if _con_segunda else 0.0), _boton.size.y)
	var pos := p - Vector2(tam.x / 2.0, tam.y)
	pos = pos.clamp(Vector2(8, 8) * _k, (pantalla - tam - Vector2(8, 8) * _k).max(Vector2.ZERO))
	_boton.position = pos
	_boton2.position = pos + Vector2(_boton.size.x + hueco, 0)


func _zoom_encima(evento: InputEvent) -> void:
	if _pintor and (evento is InputEventMouseButton or evento is InputEventMagnifyGesture or evento is InputEventPanGesture):
		if not (evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT):
			_pintor._unhandled_input(evento)


func _vineta() -> Node:
	return Vista.primero(self, "vineta")
