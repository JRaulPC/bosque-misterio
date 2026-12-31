class_name Lector
extends CanvasLayer
## Una carta, un libro o un cuadro a pantalla grande, con una o varias páginas de texto o de imagen.
## No pausa nada y no sabe de personajes: quien lo abre se ocupa de dejar quieto al personaje (ver Legible).
##
## F o A pasan de página (y cierran tras la última), ← y → o la cruceta van y vuelven, Esc, B o la ✕ cierran,
## y un clic en la página pasa. Una página que empieza por `imagen:` es una imagen: `imagen:res://x.png | pie`.

signal cerrado

const PAPEL := Color("#F4EAD5")
const TINTA := Color("#1E1710")
const FUENTE := "res://assets/fuentes/Fraunces.ttf"
const FUENTE_CURSIVA := "res://assets/fuentes/Fraunces-Italic.ttf"
## Medidas a 720 de alto; todo crece con la ventana.
const PAGINA := Vector2(580, 620)
const TEXTO := 26
const TITULO := 20
const PIE := 18

var titulo := ""
var paginas := PackedStringArray()
var indice := 0

var _abierto := false
var _mando := false
var _raiz: Control
var _fondo: ColorRect
var _hoja: Panel
var _pie: HBoxContainer
var _estilo: StyleBoxFlat
var _titulo: Label
var _texto: Label
var _imagen: TextureRect
var _pie_imagen: Label
var _cuenta: Label
var _ayuda: Label
var _atras: Button
var _delante: Button
var _cerrar: Button
var _letra: Font
var _cursiva: Font


func _ready() -> void:
	add_to_group("lector")
	layer = 25
	_letra = _fuente(FUENTE, 450.0)
	_cursiva = _fuente(FUENTE_CURSIVA, 500.0)
	_montar()
	_raiz.visible = false
	_medir()
	get_viewport().size_changed.connect(_medir)


func abierto() -> bool:
	return _abierto


## Abre con estas páginas, o sustituye lo que hubiera.
func abrir(nuevo_titulo: String, nuevas: PackedStringArray) -> void:
	if nuevas.is_empty():
		return
	titulo = nuevo_titulo
	paginas = nuevas
	indice = 0
	_abierto = true
	_raiz.visible = true
	_mostrar()


func cerrar() -> void:
	if not _abierto:
		return
	_abierto = false
	_raiz.visible = false
	cerrado.emit()


## Pasa de página; tras la última, cierra.
func pasar(delta: int) -> void:
	if not _abierto:
		return
	var nuevo := indice + delta
	if nuevo >= paginas.size():
		cerrar()
	elif nuevo >= 0:
		indice = nuevo
		_mostrar()


func _input(evento: InputEvent) -> void:
	if evento is InputEventJoypadButton or evento is InputEventJoypadMotion:
		_mando = true
	elif evento is InputEventKey or evento is InputEventMouseButton:
		_mando = false
	if not _abierto:
		return
	var tecla := evento as InputEventKey
	var pad := evento as InputEventJoypadButton
	if tecla and tecla.pressed and not tecla.echo:
		match tecla.keycode:
			KEY_F, KEY_RIGHT: pasar(1)
			KEY_LEFT: pasar(-1)
			KEY_ESCAPE: cerrar()
			_: return
	elif pad and pad.pressed:
		match pad.button_index:
			JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT: pasar(1)
			JOY_BUTTON_DPAD_LEFT: pasar(-1)
			JOY_BUTTON_B: cerrar()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _mostrar() -> void:
	var p := paginas[indice]
	var es_imagen := p.begins_with("imagen:")
	_texto.visible = not es_imagen
	_imagen.visible = es_imagen
	_pie_imagen.visible = es_imagen
	if es_imagen:
		var partes := p.substr(7).split("|", true, 1)
		_imagen.texture = load(partes[0].strip_edges()) as Texture2D
		_pie_imagen.text = partes[1].strip_edges() if partes.size() > 1 else ""
	else:
		_texto.text = p
	_titulo.text = titulo
	_titulo.visible = titulo != ""
	_cuenta.text = "%d / %d" % [indice + 1, paginas.size()]
	_cuenta.visible = paginas.size() > 1
	_atras.visible = paginas.size() > 1
	_delante.visible = paginas.size() > 1
	# En la primera página «atrás» no se ve (y no se deshabilita: un gris apagado no se lee a 7:1).
	_atras.modulate.a = 0.0 if indice == 0 else 1.0
	_atras.mouse_filter = Control.MOUSE_FILTER_IGNORE if indice == 0 else Control.MOUSE_FILTER_STOP
	var ultima := indice == paginas.size() - 1
	var seguir := "A" if _mando else "F"
	_ayuda.text = "%s  cerrar" % seguir if ultima else "%s  seguir     %s  cerrar" % [seguir, "B" if _mando else "Esc"]
	_medir()


func _fuente(ruta: String, grosor: float) -> Font:
	var v := FontVariation.new()
	v.base_font = load(ruta)
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): grosor, ts.name_to_tag("opsz"): 36.0, ts.name_to_tag("SOFT"): 0.0, ts.name_to_tag("WONK"): 0.0}
	return v


func _montar() -> void:
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_fondo = ColorRect.new()
	_fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fondo.color = Color(0.04, 0.03, 0.02, 0.6)
	_fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	_fondo.gui_input.connect(_clic.bind(true))
	_raiz.add_child(_fondo)
	_hoja = Panel.new()
	_hoja.mouse_filter = Control.MOUSE_FILTER_STOP
	_hoja.gui_input.connect(_clic.bind(false))
	_estilo = StyleBoxFlat.new()
	_estilo.bg_color = PAPEL
	_estilo.border_color = TINTA
	_hoja.add_theme_stylebox_override("panel", _estilo)
	_raiz.add_child(_hoja)
	_titulo = _etiqueta(_hoja)
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto = _etiqueta(_hoja)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_imagen = TextureRect.new()
	_imagen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hoja.add_child(_imagen)
	_pie_imagen = _etiqueta(_hoja)
	_pie_imagen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pie_imagen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pie = HBoxContainer.new()
	_pie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hoja.add_child(_pie)
	_atras = _boton(_pie, "‹", -1)
	_cuenta = _etiqueta(_pie)
	_delante = _boton(_pie, "›", 1)
	_ayuda = _etiqueta(_pie)
	_ayuda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ayuda.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cerrar = _boton(_pie, "✕", 0)


func _etiqueta(padre: Control) -> Label:
	var e := Label.new()
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.add_theme_color_override("font_color", TINTA)
	padre.add_child(e)
	return e


## Un botón del pie: `salto` -1 atrás, 1 delante, 0 cerrar.
func _boton(padre: Control, rotulo: String, salto: int) -> Button:
	var b := Button.new()
	b.text = rotulo
	b.focus_mode = Control.FOCUS_NONE
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, TINTA)
	b.pressed.connect(pasar.bind(salto) if salto != 0 else cerrar)
	padre.add_child(b)
	return b


## Clic en la página: pasa. Clic fuera de ella: cierra.
func _clic(evento: InputEvent, fuera: bool) -> void:
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		if fuera:
			cerrar()
		else:
			pasar(1)
		get_viewport().set_input_as_handled()


## Todo se coloca a mano dentro de la página: un contenedor encogería o estiraría el texto según lo que cupiera.
func _medir() -> void:
	if _raiz == null:
		return
	var v := Vector2(get_viewport().get_visible_rect().size)
	var k := v.y / 720.0
	var tam := (PAGINA * k).round()
	_hoja.size = tam
	_hoja.position = ((v - tam) / 2.0).round()
	_estilo.set_corner_radius_all(roundi(10 * k))
	_estilo.set_border_width_all(maxi(1, roundi(2 * k)))
	_titulo.add_theme_font_override("font", _cursiva)
	_titulo.add_theme_font_size_override("font_size", roundi(TITULO * k))
	_texto.add_theme_font_override("font", _letra)
	_texto.add_theme_font_size_override("font_size", roundi(TEXTO * k))
	_texto.add_theme_constant_override("line_spacing", roundi(8 * k))
	for e: Label in [_pie_imagen, _cuenta, _ayuda]:
		e.add_theme_font_override("font", _cursiva)
		e.add_theme_font_size_override("font_size", roundi(PIE * k))
	for b: Button in [_atras, _delante, _cerrar]:
		b.add_theme_font_override("font", _letra)
		b.add_theme_font_size_override("font_size", roundi(24 * k))
		b.custom_minimum_size = Vector2(40, 40) * k
		for estado: String in ["normal", "hover", "pressed", "focus"]:
			var fondo := StyleBoxFlat.new()
			fondo.bg_color = PAPEL.darkened(0.1 if estado == "hover" else 0.06)
			fondo.set_corner_radius_all(roundi(8 * k))
			b.add_theme_stylebox_override(estado, fondo)
	var margen := roundf(44 * k)
	var ancho := tam.x - margen * 2.0
	var arriba := roundf(34 * k)
	var alto_titulo := _cursiva.get_height(roundi(TITULO * k)) if titulo != "" else 0.0
	_titulo.position = Vector2(margen, arriba)
	_titulo.size = Vector2(ancho, alto_titulo)
	var inicio := arriba + (alto_titulo + roundf(18 * k) if titulo != "" else 0.0)
	var alto_pie := roundf(40 * k)
	var pie_y := tam.y - roundf(22 * k) - alto_pie
	_pie.position = Vector2(margen, pie_y)
	_pie.size = Vector2(ancho, alto_pie)
	var libre := Rect2(margen, inicio, ancho, pie_y - roundf(14 * k) - inicio)
	_texto.position = libre.position
	_texto.size = libre.size
	var alto_leyenda := _cursiva.get_height(roundi(PIE * k)) * 2.0 + 8 * k if _pie_imagen.text != "" else 0.0
	_imagen.position = libre.position
	_imagen.size = Vector2(libre.size.x, libre.size.y - alto_leyenda)
	_pie_imagen.position = Vector2(libre.position.x, libre.end.y - alto_leyenda + 8 * k)
	_pie_imagen.size = Vector2(libre.size.x, alto_leyenda)
