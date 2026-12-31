class_name Respuestas
extends CanvasLayer
## Las respuestas de una conversación: una lista encima de la viñeta, con su misma familia (Fraunces, amarillo
## y tinta). No lee el teclado ni el mando: `Conversacion` llama a `mover`, `confirmar` y `elegir_numero`.
## El ratón sí: pasar por encima marca y un clic elige. Cada fila lleva fondo propio y opaco, así que se lee
## igual sobre cualquier fondo: tinta sobre amarillo (11:1), amarillo sobre tinta la marcada (11:1) y tinta
## sobre amarillo apagado la bloqueada (8:1).

## Se elige la fila `i` (de la lista que se pasó a `mostrar`).
signal elegida(i: int)

const AMARILLO := Color("#F2C84B")
const TINTA := Color("#1E1710")
## Una respuesta que todavía no se puede elegir: más apagada, pero con contraste de sobra.
const APAGADO := Color("#B9AD82")
## Medidas a 720 de alto; todo crece con la ventana.
const REFERENCIA := 720.0
const CUERPO := 22
const CUERPO_MINIMO := 17
const NUMERO := 34.0
const RELLENO := Vector2(14.0, 8.0)
const SEPARACION := 7.0
const HUECO := 12.0
const MARGEN_ARRIBA := 14.0
## Lo que tarda una respuesta recién salida en poder elegirse: un doble toque no la elige sin querer.
const GRACIA := 0.25
const ENTRADA := 0.14

var vineta: Vineta

var _raiz: Control
var _filas: Array[Dictionary] = []
var _paneles: Array[Panel] = []
var _marcada := -1
var _desde := 0
var _giro: Tween
var _parrafos: Array[TextParagraph] = []
var _cuerpo := 22


func _ready() -> void:
	layer = 21
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_raiz.visible = false
	get_viewport().size_changed.connect(_colocar_luego)


## Saca estas filas ({texto, disponible}) encima de la viñeta. Marca la primera que se pueda elegir.
func mostrar(filas: Array[Dictionary]) -> void:
	_vaciar()
	_filas = filas.duplicate(true)
	_marcada = -1
	for i in _filas.size():
		if _filas[i].disponible:
			_marcada = i
			break
	for i in _filas.size():
		_paneles.append(_fila(i))
	_desde = Time.get_ticks_msec()
	_raiz.visible = true
	_colocar()
	_marcar()
	if _giro:
		_giro.kill()
	_raiz.modulate.a = 0.0
	_giro = create_tween()
	_giro.tween_property(_raiz, "modulate:a", 1.0, ENTRADA)


func ocultar() -> void:
	_vaciar()
	_raiz.visible = false


func visibles() -> bool:
	return _raiz.visible and not _filas.is_empty()


## Cuántas filas se ven y cuál está marcada (-1 si ninguna se puede elegir).
func marcada() -> int:
	return _marcada


## Ya han pasado los instantes de gracia desde que salieron.
func lista() -> bool:
	return Time.get_ticks_msec() - _desde >= GRACIA * 1000.0


## Marca la anterior (-1) o la siguiente (1) que se pueda elegir, sin dar la vuelta.
func mover(paso: int) -> void:
	var i := _marcada
	while true:
		i += paso
		if i < 0 or i >= _filas.size():
			return
		if _filas[i].disponible:
			_marcada = i
			_marcar()
			return


## Elige la marcada, si ya se puede.
func confirmar() -> bool:
	return _elegir(_marcada)


## Elige la fila de la tecla 1 a 5 (n va de 1 en adelante).
func elegir_numero(n: int) -> bool:
	return _elegir(n - 1)


func _elegir(i: int) -> bool:
	if not visibles() or i < 0 or i >= _filas.size() or not _filas[i].disponible or not lista():
		return false
	elegida.emit(i)
	return true


func _vaciar() -> void:
	for p in _paneles:
		p.queue_free()
	_paneles.clear()
	_filas.clear()
	_marcada = -1


func _colocar_luego() -> void:
	_colocar.call_deferred()


func _fila(i: int) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	# El texto se dibuja a mano con el mismo párrafo con que se mide: lo que se mide es lo que se ve.
	var lienzo := Control.new()
	lienzo.name = "Lienzo"
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.draw.connect(_dibujar.bind(i))
	p.add_child(lienzo)
	p.gui_input.connect(_clic.bind(i))
	p.mouse_entered.connect(_encima.bind(i))
	_raiz.add_child(p)
	return p


func _encima(i: int) -> void:
	if i < _filas.size() and _filas[i].disponible and i != _marcada:
		_marcada = i
		_marcar()


func _clic(evento: InputEvent, i: int) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_elegir(i)


## El estilo de cada fila según esté marcada, apagada o normal.
func _marcar() -> void:
	var k := _k()
	for i in _paneles.size():
		var e := StyleBoxFlat.new()
		var apagada: bool = not _filas[i].disponible
		var marcada := i == _marcada
		e.bg_color = TINTA if marcada else APAGADO if apagada else AMARILLO
		e.border_color = AMARILLO if marcada else TINTA
		e.set_border_width_all(roundi((3.0 if marcada else 2.0) * k))
		e.set_corner_radius_all(roundi(6.0 * k))
		e.shadow_color = Color(0, 0, 0, 0.35)
		e.shadow_size = roundi(5.0 * k)
		e.shadow_offset = Vector2(0, 2.0 * k)
		_paneles[i].add_theme_stylebox_override("panel", e)
		_paneles[i].get_node("Lienzo").queue_redraw()


func _k() -> float:
	return get_viewport().get_visible_rect().size.y / REFERENCIA


## Encima del rectángulo de la viñeta, en su columna de texto y hacia arriba. Si no caben a 22, se achica
## la letra hasta 17 (a 720 de alto).
func _colocar() -> void:
	if _paneles.is_empty() or not vineta:
		return
	var k := _k()
	var marco := vineta.marco()
	var izquierda := marco.position.x + roundf(Vineta.HUECO * k)
	var ancho := marco.end.x - izquierda
	var abajo := marco.position.y - roundf(HUECO * k)
	var libre := abajo - roundf(MARGEN_ARRIBA * k)
	var cuerpo := CUERPO
	var medidas := _medir(ancho, cuerpo, k)
	while medidas.alto > libre and cuerpo > CUERPO_MINIMO:
		cuerpo -= 1
		medidas = _medir(ancho, cuerpo, k)
	var relleno := (RELLENO * k).round()
	var y: float = abajo - medidas.alto
	_cuerpo = roundi(cuerpo * k)
	_parrafos = medidas.parrafos
	for i in _paneles.size():
		var p := _paneles[i]
		var alto: float = medidas.altos[i]
		p.position = Vector2(izquierda, y)
		p.size = Vector2(ancho, alto)
		p.get_node("Lienzo").queue_redraw()
		y += alto + roundf(SEPARACION * k)


## Pinta el número y el texto de una fila con el color que le toca.
func _dibujar(i: int) -> void:
	if i >= _paneles.size() or i >= _parrafos.size():
		return
	var k := _k()
	var lienzo: Control = _paneles[i].get_node("Lienzo")
	var apagada: bool = not _filas[i].disponible
	var color := AMARILLO if i == _marcada else TINTA
	var relleno := (RELLENO * k).round()
	var alto := lienzo.size.y
	var numero: Font = vineta.fuente_nombre
	var alto_n := numero.get_height(_cuerpo)
	numero.draw_string(lienzo.get_canvas_item(), Vector2(relleno.x * 0.5, (alto - alto_n) / 2.0 + numero.get_ascent(_cuerpo)),
		"–" if apagada else str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, roundf(NUMERO * k), _cuerpo, color)
	var parrafo: TextParagraph = _parrafos[i]
	parrafo.draw(lienzo.get_canvas_item(), Vector2(relleno.x + roundf(NUMERO * k), (alto - parrafo.get_size().y) / 2.0), color)


## Alto de cada fila y de todas juntas con esa letra.
func _medir(ancho: float, cuerpo: int, k: float) -> Dictionary:
	var fs := roundi(cuerpo * k)
	var relleno := (RELLENO * k).round()
	var texto := ancho - relleno.x * 2.0 - roundf(NUMERO * k)
	var altos: Array[float] = []
	var parrafos: Array[TextParagraph] = []
	var total := 0.0
	for i in _filas.size():
		var fuente: Font = vineta.fuente if _filas[i].disponible else vineta.fuente_nombre
		var parrafo := TextParagraph.new()
		parrafo.width = texto
		parrafo.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		parrafo.add_string(_filas[i].texto, fuente, fs)
		parrafo.line_spacing = roundi(2.0 * k)
		var h := parrafo.get_size().y + relleno.y * 2.0
		parrafos.append(parrafo)
		altos.append(ceilf(h))
		total += ceilf(h)
	total += maxi(0, _filas.size() - 1) * roundf(SEPARACION * k)
	return {"altos": altos, "alto": total, "parrafos": parrafos}


## Razón de contraste de WCAG entre dos colores opacos.
static func contraste(a: Color, b: Color) -> float:
	var la := _luminancia(a)
	var lb := _luminancia(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminancia(c: Color) -> float:
	var f := func(v: float) -> float: return v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * f.call(c.r) + 0.7152 * f.call(c.g) + 0.0722 * f.call(c.b)
