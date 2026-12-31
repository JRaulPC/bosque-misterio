class_name Probador
extends CanvasLayer
## Cambia de estilo y de personaje con el juego en marcha, con lo que haya en las carpetas del proyecto.
## Solo existe al jugar desde el editor: en el juego exportado se quita solo.
##
## B / N estilo · Z / C personaje · T / G gesto · V pega un estilo copiado del laboratorio · H esconde el panel

const ESTILOS := "res://estilos"
const MODELOS := "res://assets/modelos"

@export var pintor: Pintor
@export var caminante: Caminante

var _personaje := ""
## Qué modelos saben caminar, para no abrirlos todos cada vez.
var _caminan := {}
var _panel: PanelContainer
var _texto_estilo: Label
var _texto_personaje: Label
var _texto_gesto: Label
var _gesto := ""
var _aviso: Label


func _ready() -> void:
	if not OS.has_feature("editor"):
		queue_free()
		return
	_personaje = caminante.modelo.scene_file_path
	_montar()
	_mostrar()


func _unhandled_key_input(evento: InputEvent) -> void:
	if not evento.is_pressed() or evento.is_echo():
		return
	match (evento as InputEventKey).keycode:
		KEY_B: cambiar_estilo(-1)
		KEY_N: cambiar_estilo(1)
		KEY_Z: cambiar_personaje(-1)
		KEY_C: cambiar_personaje(1)
		KEY_T: cambiar_gesto(-1)
		KEY_G: cambiar_gesto(1)
		KEY_V: pegar(DisplayServer.clipboard_get())
		KEY_H: _panel.visible = not _panel.visible


func cambiar_estilo(paso: int) -> void:
	var lista := estilos()
	if lista.is_empty():
		return
	pintor.cargar(_vecino(lista, pintor.archivo_estilo, paso))
	_mostrar()


func cambiar_personaje(paso: int) -> void:
	var lista := personajes()
	if lista.is_empty():
		return
	_personaje = _vecino(lista, _personaje, paso)
	caminante.cambiar_modelo((load(_personaje) as PackedScene).instantiate())
	_gesto = ""
	_mostrar()


func cambiar_gesto(paso: int) -> void:
	var lista: Array[String] = [""]
	lista.append_array(caminante.gestos())
	_gesto = _vecino(lista, _gesto, paso)
	caminante.gesto(_gesto)
	_mostrar()


## Guarda en la carpeta de estilos el texto copiado del laboratorio y lo pone.
func pegar(texto: String) -> void:
	var datos: Variant = Estilo.interpretar(texto)
	if datos == null:
		_mostrar("Lo copiado no es un estilo. En el laboratorio, pulsa Copiar estilo.")
		return
	var limpio := Estilo.sanear(datos)
	for ruta in estilos():
		if Estilo.leer(ruta) == limpio:
			pintor.cargar(ruta)
			_mostrar("Ese estilo ya estaba guardado.")
			return
	var n := 1
	while FileAccess.file_exists("%s/pegado-%d.json" % [ESTILOS, n]):
		n += 1
	var ruta := "%s/pegado-%d.json" % [ESTILOS, n]
	var archivo := FileAccess.open(ruta, FileAccess.WRITE)
	if not archivo:
		_mostrar("No se ha podido guardar en la carpeta estilos.")
		return
	archivo.store_string(JSON.stringify(datos, "  ", false) + "\n")
	archivo.close()
	pintor.cargar(ruta)
	_mostrar("Guardado. Cámbiale el nombre al archivo si te gusta.")


func estilos() -> Array[String]:
	return _archivos(ESTILOS, "json")


## Los modelos que saben estar quietos y caminar.
func personajes() -> Array[String]:
	var lista := _archivos(MODELOS, "glb")
	for id in Personaje.todos():
		lista.append(Personaje.ruta_modelo(id))
	return lista.filter(_camina)


func _camina(ruta: String) -> bool:
	if not _caminan.has(ruta):
		if not ResourceLoader.exists(ruta): # recién copiado: Godot lo importa al volver al editor
			return false
		var nodo: Node = (load(ruta) as PackedScene).instantiate()
		var anima: AnimationPlayer = nodo.find_child("AnimationPlayer", true, false)
		_caminan[ruta] = anima != null and anima.has_animation("quieto") and anima.has_animation("caminar")
		nodo.free()
	return _caminan[ruta]


func _archivos(carpeta: String, extension: String) -> Array[String]:
	var lista: Array[String] = []
	for f in DirAccess.get_files_at(carpeta):
		if f.get_extension() == extension:
			lista.append(carpeta + "/" + f)
	lista.sort()
	return lista


func _vecino(lista: Array[String], actual: String, paso: int) -> String:
	var i := lista.find(actual)
	return lista[0] if i < 0 else lista[posmod(i + paso, lista.size())]


func _mostrar(aviso := "") -> void:
	_texto_estilo.text = Estilo.nombre(pintor.archivo_estilo)
	_texto_estilo.tooltip_text = pintor.archivo_estilo
	var quien := Personaje.leer(_personaje.get_base_dir().get_file())
	_texto_personaje.text = quien.nombre if quien else Estilo.nombre(_personaje)
	_texto_personaje.tooltip_text = _personaje
	_texto_gesto.text = _gesto.capitalize() if _gesto != "" else "Ninguno"
	_aviso.text = aviso
	_aviso.visible = aviso != ""


func _montar() -> void:
	# En pantallas de mucha densidad, como las de Mac, el panel crece para poder leerse.
	var k := maxf(1.0, DisplayServer.screen_get_scale())
	var tema := Theme.new()
	tema.default_font_size = roundi(15 * k)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color(0.05, 0.07, 0.11, 0.82)
	fondo.set_corner_radius_all(roundi(8 * k))
	fondo.set_content_margin_all(12 * k)
	_panel = PanelContainer.new()
	_panel.theme = tema
	_panel.add_theme_stylebox_override("panel", fondo)
	_panel.position = Vector2(14, 14) * k
	var filas := VBoxContainer.new()
	filas.add_theme_constant_override("separation", roundi(6 * k))
	_panel.add_child(filas)
	_texto_estilo = _fila(filas, "Estilo", "B", "N", cambiar_estilo, k)
	_texto_personaje = _fila(filas, "Personaje", "Z", "C", cambiar_personaje, k)
	_texto_gesto = _fila(filas, "Gesto", "T", "G", cambiar_gesto, k)
	var ayuda := Label.new()
	ayuda.text = "Rueda o + / − acerca y aleja · Q / E o arrastrar con el derecho gira\nEsc menú y guardar · I bolsa\nV pega un estilo del laboratorio · H esconde esto"
	ayuda.modulate.a = 0.7
	filas.add_child(ayuda)
	_aviso = Label.new()
	_aviso.add_theme_color_override("font_color", Color("#ffd98a"))
	filas.add_child(_aviso)
	add_child(_panel)


func _fila(padre: Node, titulo: String, antes: String, despues: String, accion: Callable, k: float) -> Label:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", roundi(8 * k))
	var rotulo := Label.new()
	rotulo.text = titulo
	rotulo.custom_minimum_size.x = 82 * k
	rotulo.modulate.a = 0.7
	var valor := Label.new()
	valor.custom_minimum_size.x = 210 * k
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	valor.mouse_filter = Control.MOUSE_FILTER_PASS
	fila.add_child(rotulo)
	fila.add_child(_boton("‹ " + antes, accion.bind(-1)))
	fila.add_child(valor)
	fila.add_child(_boton(despues + " ›", accion.bind(1)))
	padre.add_child(fila)
	return valor


func _boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE # las flechas son para caminar
	b.pressed.connect(accion)
	return b
