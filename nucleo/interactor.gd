class_name Interactor
extends CanvasLayer
## Botón para interactuar con las cosas del mundo (los Investigable). Nunca pausa: se sigue caminando.
##
## F, botón A del mando, o clic/toque en el botón. Con la viñeta abierta, la misma tecla pasa a la línea siguiente.

@export var caminante: Caminante
@export var nombre := "Marga"

## Cuánto más cerca tiene que estar otra cosa para quitarle el botón a la actual, en metros.
const HISTERESIS := 0.5
## Distancia extra, pasado el alcance, a la que se cierra la viñeta.
const MARGEN_CIERRE := 2.5
const AMARILLO := Color("#F2C84B")
const OSCURO := Color("#1E1710")

var _boton: Button
var _k := 1.0
var _mando := false
var _elegido: Investigable
## La cosa con la que se abrió la viñeta.
var _en_uso: Investigable
var _pintor: Pintor


func _ready() -> void:
	_boton = Button.new()
	_boton.focus_mode = Control.FOCUS_NONE # las flechas son para caminar
	var letra := FontVariation.new()
	letra.base_font = preload("res://assets/fuentes/Fraunces.ttf")
	letra.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 550.0}
	_boton.add_theme_font_override("font", letra)
	_boton.add_theme_color_override("font_color", OSCURO)
	_boton.add_theme_color_override("font_hover_color", OSCURO)
	_boton.add_theme_color_override("font_pressed_color", OSCURO)
	_boton.add_theme_color_override("font_focus_color", OSCURO)
	_boton.pressed.connect(usar)
	# El botón se come los gestos: el zoom del Pintor se le pasa a mano para que siga funcionando encima.
	_boton.gui_input.connect(_zoom_encima)
	_boton.modulate.a = 0.0
	_boton.visible = false
	add_child(_boton)
	_medir()
	get_viewport().size_changed.connect(_medir)


## El botón crece con la ventana, igual que la viñeta: las medidas son a 720 de alto.
func _medir() -> void:
	_k = get_viewport().get_visible_rect().size.y / 720.0
	_boton.add_theme_font_size_override("font_size", roundi(20 * _k))
	for estado: String in ["normal", "hover", "pressed", "focus"]:
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = AMARILLO.lightened(0.15) if estado == "hover" else AMARILLO
		fondo.set_corner_radius_all(roundi(22 * _k))
		fondo.content_margin_left = 16 * _k
		fondo.content_margin_right = 16 * _k
		_boton.add_theme_stylebox_override(estado, fondo)
	_boton.custom_minimum_size = Vector2(44, 44) * _k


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
	if tecla or pad:
		usar()
		get_viewport().set_input_as_handled()


## Lo que hace F: avanza la viñeta si está abierta; si no, usa la cosa elegida.
func usar() -> void:
	var vineta := _vineta()
	if vineta and vineta.call("abierta"):
		vineta.call("avanzar")
		return
	if not _elegido or not caminante:
		return
	_en_uso = _elegido
	var cosa := _elegido
	var hacia := cosa.global_position - caminante.global_position
	if Vector2(hacia.x, hacia.z).length() > 0.05:
		caminante.modelo.rotation.y = atan2(hacia.x, hacia.z)
	if "mirar" in caminante.gestos():
		caminante.gesto("mirar")
	cosa.usado.emit()
	if vineta and not cosa.lineas.is_empty():
		vineta.call("decir", caminante.modelo, nombre, cosa.lineas)


func _process(delta: float) -> void:
	if not caminante:
		return
	if not _pintor:
		_pintor = get_tree().get_first_node_in_group("pintor")
	var vineta := _vineta()
	var abierta: bool = vineta != null and vineta.call("abierta")
	if abierta and _en_uso:
		if _planta(_en_uso) > _en_uso.alcance + MARGEN_CIERRE:
			vineta.call("cerrar")
			abierta = false
	if not abierta:
		_en_uso = null
	_elegido = null if abierta else _elegir()
	var ver := _elegido != null and _pintor != null
	if ver:
		_boton.text = "%s   %s" % ["A" if _mando else "F", _elegido.accion]
		_boton.reset_size()
		_poner(_elegido)
	# Aparece y desaparece en unos 0,15 s.
	_boton.modulate.a = move_toward(_boton.modulate.a, 1.0 if ver else 0.0, delta / 0.15)
	_boton.visible = _boton.modulate.a > 0.0
	_boton.mouse_filter = Control.MOUSE_FILTER_STOP if ver else Control.MOUSE_FILTER_IGNORE


## Distancia en planta entre el personaje y una cosa.
func _planta(cosa: Node3D) -> float:
	var d := cosa.global_position - caminante.global_position
	return Vector2(d.x, d.z).length()


## La cosa más cercana a su alcance. La actual se conserva salvo que otra esté claramente más cerca.
func _elegir() -> Investigable:
	var mejor: Investigable = null
	var mejor_d := INF
	for n in get_tree().get_nodes_in_group("investigable"):
		var cosa := n as Investigable
		if not cosa or not cosa.is_visible_in_tree():
			continue
		var d := _planta(cosa)
		if d <= cosa.alcance and d < mejor_d:
			mejor = cosa
			mejor_d = d
	if is_instance_valid(_elegido) and _elegido != mejor and _planta(_elegido) <= _elegido.alcance:
		if mejor == null or _planta(_elegido) <= mejor_d + HISTERESIS:
			return _elegido
	return mejor


## Dónde cae un punto del mundo en la ventana, con la misma cámara que dibuja el Pintor.
func _proyectar(p: Vector3) -> Vector2:
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	var inc := deg_to_rad(_pintor.estilo.inclinacion)
	var giro := deg_to_rad(_pintor.estilo.giro)
	var adelante := Vector3(-sin(giro) * cos(inc), -sin(inc), -cos(giro) * cos(inc))
	var arriba := _pintor.derecha.cross(adelante)
	var d := p - (_pintor.foco + Vector3.UP * 0.8)
	var px := pantalla.y / _pintor.metros # píxeles por metro
	return pantalla / 2.0 + Vector2(d.dot(_pintor.derecha), -d.dot(arriba)) * px


func _poner(cosa: Investigable) -> void:
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	var p := _proyectar(cosa.global_position + Vector3.UP * cosa.altura)
	var tam := _boton.size
	var pos := p - Vector2(tam.x / 2.0, tam.y)
	_boton.position = pos.clamp(Vector2(8, 8) * _k, (pantalla - tam - Vector2(8, 8) * _k).max(Vector2.ZERO))


func _zoom_encima(evento: InputEvent) -> void:
	if _pintor and (evento is InputEventMouseButton or evento is InputEventMagnifyGesture or evento is InputEventPanGesture):
		if not (evento is InputEventMouseButton and evento.button_index == MOUSE_BUTTON_LEFT):
			_pintor._unhandled_input(evento)


func _vineta() -> Node:
	return get_tree().get_first_node_in_group("vineta")
