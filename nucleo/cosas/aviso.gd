class_name AvisoBolsa
extends CanvasLayer
## El aviso breve y discreto de que se ha cogido algo, abajo a la izquierda. Sin inventario: solo el nombre.
## Se pide con `AvisoBolsa.mostrar(nodo, "Llave oxidada")`; vive en la escena, no en la cosa que desaparece.

const PAPEL := Color("#F4EAD5")
const TINTA := Color("#1E1710")
## Segundos que se queda a la vista.
const DURACION := 2.2
const FUENTE := "res://assets/fuentes/Fraunces.ttf"

var texto := ""
var _etiqueta: Label
var _fondo: StyleBoxFlat
var _giro: Tween


static func mostrar(desde: Node, que: String) -> void:
	var aviso := Vista.primero(desde, "aviso_bolsa") as AvisoBolsa
	if aviso == null:
		aviso = AvisoBolsa.new()
		var raiz := desde
		while raiz.get_parent() != null and not raiz.get_parent() is Viewport:
			raiz = raiz.get_parent()
		raiz.add_child(aviso)
	aviso.decir(que)


func _ready() -> void:
	add_to_group("aviso_bolsa")
	layer = 15
	_etiqueta = Label.new()
	_etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var letra := FontVariation.new()
	letra.base_font = load(FUENTE)
	letra.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 500.0}
	_etiqueta.add_theme_font_override("font", letra)
	_etiqueta.add_theme_color_override("font_color", TINTA)
	_fondo = StyleBoxFlat.new()
	_fondo.bg_color = PAPEL
	_etiqueta.add_theme_stylebox_override("normal", _fondo)
	_etiqueta.modulate.a = 0.0
	add_child(_etiqueta)
	_medir()
	get_viewport().size_changed.connect(_medir)


func _medir() -> void:
	var k := get_viewport().get_visible_rect().size.y / 720.0
	_etiqueta.add_theme_font_size_override("font_size", roundi(19 * k))
	_fondo.set_corner_radius_all(roundi(16 * k))
	_fondo.content_margin_left = 16 * k
	_fondo.content_margin_right = 16 * k
	_fondo.content_margin_top = 6 * k
	_fondo.content_margin_bottom = 7 * k
	_poner()


func decir(que: String) -> void:
	texto = que
	_etiqueta.text = "+ " + que
	_etiqueta.reset_size()
	_poner()
	if _giro:
		_giro.kill()
	_giro = create_tween()
	_giro.tween_property(_etiqueta, "modulate:a", 1.0, 0.2)
	_giro.tween_interval(DURACION)
	_giro.tween_property(_etiqueta, "modulate:a", 0.0, 0.5)


## Visible ahora (para las pruebas).
func visto() -> bool:
	return _etiqueta.modulate.a > 0.0


func _poner() -> void:
	if _etiqueta == null:
		return
	var v := get_viewport().get_visible_rect().size
	var k := v.y / 720.0
	_etiqueta.position = Vector2(28 * k, v.y - 28 * k - _etiqueta.size.y)
