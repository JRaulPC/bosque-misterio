@tool
extends ScrollContainer
## Panel «Mapa»: ajustes, vista previa y botón de crear. No toca ningún archivo hasta que se pulsa Crear.

var _valores := GeneradorMapas.sanear({})
var _mandos := {}
var _generado: GeneradorMapas
var _vista := TextureRect.new()
var _aviso := Label.new()
var _nombre := LineEdit.new()
var _recetas := OptionButton.new()
var _espera := Timer.new()


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var filas := VBoxContainer.new()
	filas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(filas)
	_espera.one_shot = true
	_espera.wait_time = 0.25
	_espera.timeout.connect(func() -> void: if is_visible_in_tree(): _previsualizar())
	add_child(_espera)

	_vista.custom_minimum_size = Vector2(0, 260)
	_vista.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_vista.tooltip_text = "Desde arriba, girado como lo ve la cámara. Blanco: donde empiezas. Amarillo: casas con luz. Oscuro: por donde no se camina."
	filas.add_child(_vista)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	filas.add_child(_aviso)

	_nombre.placeholder_text = "Nombre del mapa"
	filas.add_child(_nombre)
	var botones := HBoxContainer.new()
	filas.add_child(botones)
	botones.add_child(_boton("Otra semilla", func() -> void: _mandos.semilla.call(float(randi_range(1, 9999)))))
	botones.add_child(_boton("Crear mapa", _crear))

	var grupo := ""
	for a: Dictionary in GeneradorMapas.AJUSTES:
		if a.grupo != grupo:
			grupo = a.grupo
			filas.add_child(HSeparator.new())
			filas.add_child(_rotulo(grupo, 1.0))
		_mando(filas, a)

	filas.add_child(HSeparator.new())
	filas.add_child(_rotulo("Partir de los ajustes de otro mapa", 1.0))
	_recetas.item_selected.connect(_cargar)
	_recetas.get_popup().about_to_popup.connect(_listar)
	filas.add_child(_recetas)
	_listar()
	visibility_changed.connect(func() -> void: if is_visible_in_tree() and not _generado: _espera.start())
	_espera.start()


## Guarda en _mandos una función que pone el valor.
func _mando(padre: Node, a: Dictionary) -> void:
	var clave: String = a.clave
	padre.add_child(_rotulo(a.titulo, 0.7))
	if a.has("opciones"):
		var o := OptionButton.new()
		for texto: String in a.opciones:
			o.add_item("río" if texto == "rio" else "junto al camino" if texto == "camino" else texto)
		o.item_selected.connect(func(i: int) -> void: _cambiar(clave, a.opciones[i]))
		_mandos[clave] = func(v: String) -> void:
			o.select(a.opciones.find(v))
			_cambiar(clave, v)
		padre.add_child(o)
	elif a.has("varias"):
		var fila := HFlowContainer.new()
		var casillas := {}
		for texto: String in a.varias:
			var c := CheckBox.new()
			c.text = texto
			casillas[texto] = c
			c.toggled.connect(func(_si: bool) -> void: _cambiar(clave, a.varias.filter(func(t: String) -> bool: return casillas[t].button_pressed)))
			fila.add_child(c)
		_mandos[clave] = func(v: Array) -> void:
			for t: String in casillas:
				casillas[t].set_pressed_no_signal(t in v)
			_cambiar(clave, v)
		padre.add_child(fila)
	else:
		var d := EditorSpinSlider.new()
		d.min_value = a.desde
		d.max_value = a.hasta
		d.step = a.paso
		d.value_changed.connect(func(v: float) -> void: _cambiar(clave, v))
		_mandos[clave] = func(v: float) -> void:
			d.set_value_no_signal(v)
			_cambiar(clave, v)
		padre.add_child(d)
	_mandos[clave].call(_valores[clave])


func _cambiar(clave: String, valor: Variant) -> void:
	_valores[clave] = valor
	_generado = null
	_espera.start()


func _previsualizar() -> void:
	_generado = GeneradorMapas.generar(_valores)
	_vista.texture = ImageTexture.create_from_image(_generado.dibujar())
	var faltan := int(_valores.casas) - _generado.casas.size()
	_aviso.text = "No caben todas las casas: faltan %d." % faltan if faltan > 0 else ""


func _crear() -> void:
	if not _generado:
		_previsualizar()
	var ruta := _generado.crear(_nombre.text)
	_generado = null # el mapa ya es de esa escena: el siguiente se genera de nuevo
	if ruta == "":
		_aviso.text = "No se ha podido guardar. Mira la pestaña Salida."
		return
	_aviso.text = "Creado %s. Pulsa F6 para probarlo." % ruta.trim_prefix("res://")
	_listar()
	EditorInterface.get_resource_filesystem().scan()
	EditorInterface.open_scene_from_path(ruta)


func _listar() -> void:
	_recetas.clear()
	_recetas.add_item("Elegir…")
	for f in DirAccess.get_files_at(GeneradorMapas.MAPAS):
		if f.get_extension() == "json":
			_recetas.add_item(f.get_basename())


func _cargar(i: int) -> void:
	if i == 0:
		return
	var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [GeneradorMapas.MAPAS, _recetas.get_item_text(i)]))
	if datos is Dictionary:
		var limpio := GeneradorMapas.sanear(datos)
		for clave: String in limpio:
			_mandos[clave].call(limpio[clave])


func _rotulo(texto: String, opacidad: float) -> Label:
	var l := Label.new()
	l.text = texto
	l.modulate.a = opacidad
	return l


func _boton(texto: String, accion: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(accion)
	return b
