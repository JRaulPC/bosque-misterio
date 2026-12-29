extends Control
## Lo que va encima de la pantalla en modo Diseñar: elegir, mover, estirar y girar elementos, con guías que se imantan.

const COLOR := Color("#4DB8FF")
const GUIA := Color("#FF5FA2")
const TIRADOR := 9.0
const IMAN := 6.0
## Los ocho tiradores, en fracciones del rectángulo.
const LADOS: Array[Vector2] = [Vector2(0, 0), Vector2(0.5, 0), Vector2(1, 0), Vector2(1, 0.5), Vector2(1, 1), Vector2(0.5, 1), Vector2(0, 1), Vector2(0, 0.5)]

signal elegido(ids: Array[String])
signal movido(cambios: Dictionary, final: bool)

var pantalla: Pantalla
var ids: Array[String] = []
var rejilla := 0.0
var iman := true
var zona_segura := false

enum { NADA, MOVER, ESTIRAR, GIRAR, MARCO }
var _haciendo := NADA
var _lado := Vector2.ZERO
var _inicio := Vector2.ZERO
var _antes := {}
var _guias: Array[Array] = []
var _marco := Rect2()
var _hubo := false


func _ready() -> void:
	focus_mode = FOCUS_ALL
	mouse_filter = MOUSE_FILTER_STOP


func _elemento(id: String) -> Dictionary:
	for e in pantalla.elementos():
		if e.id == id:
			return e
	return {}


func _rect(e: Dictionary) -> Rect2:
	var r := Pantalla.rect_de(e, pantalla.medida())
	return Rect2(r.position * pantalla.k, r.size * pantalla.k)


## Un punto del rectángulo, ya girado.
func _girado(r: Rect2, giro: float, f: Vector2) -> Vector2:
	return r.get_center() + (r.size * (f - Vector2(0.5, 0.5))).rotated(deg_to_rad(giro))


func _dentro(e: Dictionary, p: Vector2) -> bool:
	var r := _rect(e)
	return r.has_point(r.get_center() + (p - r.get_center()).rotated(-deg_to_rad(e.giro)))


func en(p: Vector2) -> String:
	var l := pantalla.elementos()
	l.reverse()
	for e in l:
		if e.visible and not e.fijo and _dentro(e, p):
			return e.id
	return ""


func _solo() -> Dictionary:
	if ids.size() != 1:
		return {}
	var e := _elemento(ids[0])
	return {} if e.is_empty() or e.fijo or e.ancla == "todo" else e


func _punto_giro(e: Dictionary) -> Vector2:
	var r := _rect(e)
	return _girado(r, e.giro, Vector2(0.5, 0)) + Vector2(0, -24).rotated(deg_to_rad(e.giro))


## El tirador más cercano al ratón, o -1. En elementos pequeños hay varios a mano.
func _tirador(e: Dictionary, p: Vector2) -> int:
	var cual := -1
	var cerca := TIRADOR
	for i in LADOS.size():
		var d := p.distance_to(_girado(_rect(e), e.giro, LADOS[i]))
		if d < cerca:
			cerca = d
			cual = i
	return cual


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			grab_focus()
			_pulsar(ev.position, ev.shift_pressed)
		else:
			_soltar()
		accept_event()
	elif ev is InputEventMouseMotion:
		if _haciendo != NADA:
			_arrastrar(ev.position, ev.shift_pressed)
			accept_event()
		else:
			_cursor(ev.position)
	elif ev is InputEventKey and ev.pressed:
		var paso := 10.0 if ev.shift_pressed else 1.0
		var d: Vector2 = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}.get(ev.keycode, Vector2.ZERO)
		if d != Vector2.ZERO and not ids.is_empty():
			var cambios := {}
			for id in ids:
				var e := _elemento(id)
				if not e.is_empty() and not e.fijo and e.ancla != "todo":
					cambios[id] = {"x": e.x + d.x * paso, "y": e.y + d.y * paso}
			movido.emit(cambios, true)
			accept_event()


func _pulsar(p: Vector2, sumar: bool) -> void:
	_inicio = p
	_hubo = false
	var solo := _solo()
	if not solo.is_empty():
		if p.distance_to(_punto_giro(solo)) < TIRADOR + 3:
			_empezar(GIRAR)
			return
		var cual := _tirador(solo, p)
		if cual >= 0:
			_lado = LADOS[cual]
			_empezar(ESTIRAR)
			return
	var id := en(p)
	if id == "":
		if not sumar:
			ids.clear()
		_haciendo = MARCO
		_marco = Rect2(p, Vector2.ZERO)
		elegido.emit(ids)
	elif sumar:
		if id in ids:
			ids.erase(id)
		else:
			ids.append(id)
		elegido.emit(ids)
	else:
		if id not in ids:
			ids.assign([id])
			elegido.emit(ids)
		_empezar(MOVER)
	queue_redraw()


func _empezar(que: int) -> void:
	_haciendo = que
	_antes.clear()
	for id in ids:
		var e := _elemento(id)
		if not e.is_empty() and not e.fijo and e.ancla != "todo":
			_antes[id] = e


func _arrastrar(p: Vector2, recto: bool) -> void:
	var k := pantalla.k
	var d := (p - _inicio) / k
	_guias.clear()
	match _haciendo:
		MARCO:
			_marco = Rect2(_inicio, p - _inicio).abs()
			queue_redraw()
			return
		MOVER:
			if not _hubo and (p - _inicio).length() < 3.0: # un clic no es un arrastre
				return
			if recto:
				d = Vector2(d.x, 0) if absf(d.x) > absf(d.y) else Vector2(0, d.y)
			if _antes.is_empty():
				return
			var total := Rect2()
			for id: String in _antes:
				var r := Pantalla.rect_de(_antes[id], pantalla.medida())
				total = r if total.size == Vector2.ZERO else total.merge(r)
			d += _imantar(Rect2(total.position + d, total.size), Vector2(0.5, 0.5), true)
			var cambios := {}
			for id: String in _antes:
				cambios[id] = {"x": roundf(_antes[id].x + d.x), "y": roundf(_antes[id].y + d.y)}
			movido.emit(cambios, false)
		ESTIRAR:
			var id := ids[0]
			var e: Dictionary = _antes[id]
			var r := Pantalla.rect_de(e, pantalla.medida())
			var giro := deg_to_rad(e.giro)
			var l := d.rotated(-giro)
			if e.giro == 0.0:
				l += _imantar(Rect2(r.position + l, r.size), _lado, false)
			var signo := (_lado - Vector2(0.5, 0.5)) * 2.0
			var tam := r.size + l * signo
			if recto and signo.x != 0 and signo.y != 0: # con mayúsculas, conserva la proporción
				var escala := maxf(tam.x / r.size.x, tam.y / r.size.y)
				tam = r.size * escala
			tam = Vector2(maxf(4, tam.x if signo.x != 0 else r.size.x), maxf(4, tam.y if signo.y != 0 else r.size.y))
			var centro := r.get_center() + ((tam - r.size) * signo / 2.0).rotated(giro)
			movido.emit({id: Pantalla.medidas(Rect2(centro - tam / 2.0, tam), e.ancla, pantalla.medida())}, false)
		GIRAR:
			var id := ids[0]
			var a := rad_to_deg((p - _rect(_antes[id]).get_center()).angle()) + 90.0
			a = snappedf(a, 15.0 if recto else 1.0)
			movido.emit({id: {"giro": wrapf(a, -180.0, 180.0)}}, false)
	_hubo = true
	queue_redraw()


## Cuánto corregir para que el borde o el centro caiga en la rejilla, en la pantalla o en otro elemento.
func _imantar(r: Rect2, lado: Vector2, entero: bool) -> Vector2:
	var salto := Vector2.ZERO
	var m := pantalla.medida()
	var fs: Array[float] = [0.0, 0.5, 1.0]
	var otros: Array[Rect2] = [Rect2(Vector2.ZERO, m)]
	for e in pantalla.elementos():
		if e.visible and e.id not in ids and e.ancla != "todo":
			otros.append(Pantalla.rect_de(e, m))
	for eje in 2:
		if not entero and lado[eje] == 0.5:
			continue
		if rejilla > 0.0:
			var f := 0.0 if entero else lado[eje]
			var v := r.position[eje] + r.size[eje] * f
			salto[eje] = snappedf(v, rejilla) - v
		elif iman:
			var mejor := IMAN / pantalla.k
			var linea := NAN
			for f: float in (fs if entero else [lado[eje]]):
				var v := r.position[eje] + r.size[eje] * f
				for o in otros:
					for g in fs:
						var t := o.position[eje] + o.size[eje] * g
						if absf(t - v) < mejor:
							mejor = absf(t - v)
							salto[eje] = t - v
							linea = t
			if not is_nan(linea):
				_guias.append([eje, linea * pantalla.k])
	return salto


func _soltar() -> void:
	if _haciendo == MARCO and _marco.size.length() > 4.0:
		for e in pantalla.elementos():
			if e.visible and not e.fijo and _marco.intersects(_rect(e)) and e.id not in ids:
				ids.append(e.id)
		elegido.emit(ids)
	elif _hubo:
		movido.emit({}, true)
	_haciendo = NADA
	_guias.clear()
	queue_redraw()


func _cursor(p: Vector2) -> void:
	var forma := CURSOR_ARROW
	var solo := _solo()
	if not solo.is_empty():
		if p.distance_to(_punto_giro(solo)) < TIRADOR + 3:
			forma = CURSOR_POINTING_HAND
		else:
			var cual := _tirador(solo, p)
			if cual >= 0:
				forma = [CURSOR_FDIAGSIZE, CURSOR_VSIZE, CURSOR_BDIAGSIZE, CURSOR_HSIZE][cual % 4]
	if forma == CURSOR_ARROW and en(p) != "":
		forma = CURSOR_MOVE
	mouse_default_cursor_shape = forma


func _draw() -> void:
	if not pantalla:
		return
	if rejilla > 0.0:
		var paso := rejilla * pantalla.k
		if paso >= 4.0:
			for i in int(size.x / paso) + 1:
				draw_line(Vector2(i * paso, 0), Vector2(i * paso, size.y), Color(1, 1, 1, 0.1))
			for i in int(size.y / paso) + 1:
				draw_line(Vector2(0, i * paso), Vector2(size.x, i * paso), Color(1, 1, 1, 0.1))
	if zona_segura:
		draw_rect(Rect2(size * 0.05, size * 0.9), Color(1, 1, 1, 0.5), false, 1.0)
	for e in pantalla.elementos():
		if e.tipo == "imagen" and e.textura == "" and e.visible: # sin imagen no se vería que está ahí
			var r := _rect(e)
			draw_rect(r, Color(COLOR, 0.12))
			draw_rect(r, Color(COLOR, 0.5), false, 1.0)
			draw_string(get_theme_default_font(), r.position + Vector2(8, 20), "Imagen: " + e.id, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 16, 13)
	for id in ids:
		var e := _elemento(id)
		if e.is_empty():
			continue
		var r := _rect(e)
		var esquinas := PackedVector2Array()
		for f: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
			esquinas.append(_girado(r, e.giro, f))
		draw_polyline(esquinas, COLOR, 1.5)
	var solo := _solo()
	if not solo.is_empty():
		var r := _rect(solo)
		draw_line(_girado(r, solo.giro, Vector2(0.5, 0)), _punto_giro(solo), COLOR, 1.0)
		draw_circle(_punto_giro(solo), 5.0, Color.WHITE)
		draw_arc(_punto_giro(solo), 5.0, 0, TAU, 20, COLOR, 1.5)
		for f in LADOS:
			var p := _girado(r, solo.giro, f)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color.WHITE)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), COLOR, false, 1.5)
		# De dónde cuelga.
		var ancla := pantalla.medida() * (Pantalla.ANCLAS[solo.ancla][1] as Vector2) * pantalla.k
		draw_dashed_line(ancla, _girado(r, 0, Pantalla.ANCLAS[solo.ancla][1]), Color(COLOR, 0.6), 1.0, 5.0)
	for g in _guias:
		if g[0] == 0:
			draw_line(Vector2(g[1], 0), Vector2(g[1], size.y), GUIA)
		else:
			draw_line(Vector2(0, g[1]), Vector2(size.x, g[1]), GUIA)
	if _haciendo == MARCO:
		draw_rect(_marco, Color(COLOR, 0.15))
		draw_rect(_marco, COLOR, false, 1.0)
