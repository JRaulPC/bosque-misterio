extends Node3D
## Prueba de las piezas de cámara (Recuadro, Cinematica y PrimeraPersona) sobre el claro.
## Tres cosas con F: el recuadro del mismo mundo, el recuadro de otra escena y la cutscene.
## Los recuadros se cierran al volver a usar la cosa o al alejarse de ella.

const ESCENA_AJENA := "res://mundo/mapa-3.tscn"
const FUENTE := "res://assets/fuentes/Fraunces.ttf"
## Metros extra, pasado el alcance de la cosa, a los que se cierra el recuadro.
const MARGEN := 2.5

@export var caminante: Caminante
@export var recuadro: Recuadro
@export var cosa_punto: Investigable
@export var cosa_escena: Investigable
@export var cosa_cutscene: Investigable
@export var cutscene: Cinematica
## Lo que enseña el recuadro del mundo en vivo.
@export var mira_punto: Node3D

var _abierta: Investigable
var _cartel: CanvasLayer
var _texto: Label


func _ready() -> void:
	cosa_punto.usado.connect(_alternar.bind(cosa_punto))
	cosa_escena.usado.connect(_alternar.bind(cosa_escena))
	cutscene.empezada.connect(_en_cutscene.bind(true))
	cutscene.terminada.connect(func(_saltada: bool) -> void: _en_cutscene(false))
	_montar_cartel()


func _process(_delta: float) -> void:
	if _abierta and _planta(_abierta) > _abierta.alcance + MARGEN:
		_cerrar()


func _alternar(cosa: Investigable) -> void:
	if _abierta == cosa:
		_cerrar()
		return
	_cerrar()
	_abierta = cosa
	cosa.accion = "Cerrar el recuadro"
	if cosa == cosa_punto:
		recuadro.titulo = "Otro punto del claro"
		recuadro.mostrar_punto(mira_punto, {"metros": 14})
		_vaiven(cosa)
	else:
		recuadro.titulo = "Otra escena"
		recuadro.mostrar_escena(ESCENA_AJENA, {"mira": "Caminante", "metros": 14})


func _cerrar() -> void:
	if _abierta == null:
		return
	_abierta.accion = "Ver el recuadro" if _abierta == cosa_punto else "Ver otra escena"
	_abierta = null
	recuadro.cerrar()


## Mientras siga abierto, la vista se acerca y gira, y luego se aleja y vuelve.
func _vaiven(cosa: Investigable) -> void:
	while _abierta == cosa:
		await get_tree().create_timer(1.0).timeout
		if _abierta != cosa:
			return
		recuadro.mover_vista({"metros": 6, "giro": 35}, 3.5)
		await get_tree().create_timer(4.5).timeout
		if _abierta != cosa:
			return
		recuadro.mover_vista({"metros": 14, "giro": 0}, 3.5)
		await get_tree().create_timer(3.5).timeout


func _planta(cosa: Node3D) -> float:
	var d := cosa.global_position - caminante.global_position
	return Vector2(d.x, d.z).length()


## Sin el cartel, y con el recuadro por encima de las franjas de cine (19), que si no le tapan el título.
func _en_cutscene(si: bool) -> void:
	_cartel.visible = not si
	recuadro.layer = 20 if si else 18


## Un texto pequeño abajo a la izquierda: no tapa el Probador (arriba), el recuadro (arriba a la derecha) ni la viñeta (abajo a la derecha).
func _montar_cartel() -> void:
	_cartel = CanvasLayer.new()
	_cartel.layer = 6
	_texto = Label.new()
	_texto.text = "P primera persona   ·   F usar   ·   mantener Esc salta la cutscene"
	_texto.add_theme_font_override("font", load(FUENTE))
	_texto.add_theme_color_override("font_color", Color(1, 1, 1, 0.82))
	_texto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_texto.add_theme_constant_override("outline_size", 4)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 0)
	_cartel.add_child(_texto)
	add_child(_cartel)
	get_viewport().size_changed.connect(_medir)
	_medir()


func _medir() -> void:
	var k := get_viewport().get_visible_rect().size.y / 720.0
	_texto.add_theme_font_size_override("font_size", roundi(14 * k))
	_texto.position = Vector2(16 * k, get_viewport().get_visible_rect().size.y - 36 * k)
