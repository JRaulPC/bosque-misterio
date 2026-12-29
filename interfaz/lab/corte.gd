extends Control
## La textura con sus cuatro líneas de corte, que se arrastran: lo de fuera no se estira.

signal cambiado(corte: Array)

var textura: Texture2D
var corte: Array = [0.0, 0.0, 0.0, 0.0]
var _cual := -1


func _init() -> void:
	custom_minimum_size = Vector2(0, 190)
	mouse_default_cursor_shape = CURSOR_CROSS


func _zona() -> Rect2:
	var t := textura.get_size()
	var e := minf((size.x - 16) / t.x, (size.y - 16) / t.y)
	return Rect2((size - t * e) / 2.0, t * e)


## Dónde se dibuja cada línea: izquierda, arriba, derecha, abajo.
func _lineas() -> Array[float]:
	var z := _zona()
	var e := z.size.x / textura.get_width()
	return [z.position.x + corte[0] * e, z.position.y + corte[1] * e, z.end.x - corte[2] * e, z.end.y - corte[3] * e]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
	if not textura:
		return
	draw_texture_rect(textura, _zona(), false)
	var l := _lineas()
	for i in 4:
		var c := Color("#FF5FA2") if i == _cual else Color("#4DB8FF")
		if i % 2 == 0:
			draw_line(Vector2(l[i], 0), Vector2(l[i], size.y), c, 1.5)
		else:
			draw_line(Vector2(0, l[i]), Vector2(size.x, l[i]), c, 1.5)


func _gui_input(ev: InputEvent) -> void:
	if not textura:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_cual = -1
		if ev.pressed:
			var cerca := 14.0
			var l := _lineas()
			for i in 4:
				var d := absf(ev.position[i % 2] - l[i])
				if d < cerca:
					cerca = d
					_cual = i
		queue_redraw()
	elif ev is InputEventMouseMotion and _cual >= 0:
		var z := _zona()
		var e := z.size.x / textura.get_width()
		var eje := _cual % 2
		var v: float = (ev.position[eje] - z.position[eje]) / e if _cual < 2 else (z.end[eje] - ev.position[eje]) / e
		corte[_cual] = clampf(roundf(v), 0.0, floorf(textura.get_size()[eje] * 0.49))
		cambiado.emit(corte.duplicate())
		queue_redraw()
