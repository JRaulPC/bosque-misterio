class_name Vineta
extends CanvasLayer
## Viñeta de las interacciones que no pausan el juego: abajo a la derecha, la imagen del personaje
## con el ánimo de cada línea (o un busto en vivo si no tiene imágenes) y su texto sobre un rectángulo amarillo. No lee teclas ni pausa nada: quien la use llama a `avanzar()`.
## Se construye por código; basta un nodo en la escena.

signal cerrada
## Ha acabado de escribirse una línea (la conversación espera a la última para sacar las respuestas).
signal escrita

const FUENTE := "res://assets/fuentes/Fraunces.ttf"
const FUENTE_CURSIVA := "res://assets/fuentes/Fraunces-Italic.ttf"
const TINTA := Color("#1E1710")
## Letras por segundo al escribir.
const VELOCIDAD := 45.0
## Un renglón de unos 45 caracteres: lo más ancho que llega a ser el texto. Con líneas cortas se encoge.
const MUESTRA := "El cable está cortado, y aun así alguien cuelga"
const MUESTRA_MINIMA := "El cable está cortado."
## Medidas a 720 de alto; todo crece con la ventana.
const REFERENCIA := 720.0
const TEXTO := 26
const NOMBRE := 18
const RETRATO := Vector2(286, 320)
## Lo que ocupa el retrato dentro del rectángulo; el resto sobresale por la izquierda.
const HUECO := 232.0
const MARGEN := 28.0
const RELLENO := Vector2(26, 18)
const ENTRADA := 0.25

## La tecla que enseña la marca de «hay más». La cambia quien lee el mando o el teclado.
var tecla := "F":
	set(v):
		tecla = v
		if _marca:
			_marca.text = tecla + " »"

## Verdadero: el rectángulo usa siempre el ancho máximo, para que debajo de él quepan las respuestas.
var ancho_completo := false

var fuente: Font
var fuente_nombre: Font

var _raiz: Control
var _placa: ColorRect
var _imagen: TextureRect
var _nombre: Label
var _marca: Label
var _texto: Label
var _vista: SubViewport
var _camara: Camera3D
var _copia: Node3D
var _anima: AnimationPlayer
var _lineas := PackedStringArray()
## El ánimo de cada línea; vacío es neutro.
var _animos := PackedStringArray()
## De qué modelo se está hablando: junto a él están sus imágenes.
var _ruta := ""
## Las imágenes de esta conversación, ya preparadas para verse pequeñas.
var _imagenes := {}
var _indice := 0
var _abierta := false
var _escribiendo := false
var _letras := 0.0
var _escala := 1.0
var _renglones := 1
var _giro: Tween


func _ready() -> void:
	add_to_group("vineta")
	layer = 20
	if not fuente:
		fuente = _fuente(FUENTE, 450.0)
	if not fuente_nombre:
		fuente_nombre = _fuente(FUENTE_CURSIVA, 500.0)
	_montar()
	_raiz.visible = false
	get_viewport().size_changed.connect(_colocar)


## Abre la viñeta con este personaje y estas líneas, o sustituye lo que hubiera.
## Una línea puede empezar por su ánimo entre corchetes, que elige la imagen: «[triste] No vuelvas.»
func decir(modelo: Node3D, nombre: String, lineas: PackedStringArray) -> void:
	if lineas.is_empty():
		cerrar()
		return
	_lineas = PackedStringArray()
	_animos = PackedStringArray()
	var con_animo := RegEx.create_from_string("^\\[([a-z0-9-]+)\\]\\s*")
	for linea in lineas:
		var m := con_animo.search(linea)
		_animos.append(m.get_string(1) if m else "")
		_lineas.append(linea.substr(m.get_end()) if m else linea)
	_indice = 0
	_ruta = modelo.scene_file_path if modelo else ""
	_imagenes.clear()
	_nombre.text = nombre.to_upper() if nombre != "" else ""
	_poner_modelo(modelo)
	var estaba := _abierta
	_abierta = true
	_raiz.visible = true # oculto, el texto no se maqueta
	_mostrar_linea()
	if not estaba:
		_entrar()


## Completa el texto si se está escribiendo; si no, pasa a la línea siguiente y, tras la última, cierra.
func avanzar() -> void:
	if not _abierta:
		return
	if _escribiendo:
		_letras = _texto.text.length()
		_texto.visible_characters = -1
		_acabar_de_escribir()
	elif _indice + 1 < _lineas.size():
		_indice += 1
		_mostrar_linea()
	else:
		cerrar()


func cerrar() -> void:
	if not _abierta:
		return
	_abierta = false
	_escribiendo = false
	_mover(Vector2(0, 14) * _escala, 0.0, ENTRADA).finished.connect(_ocultar)
	cerrada.emit()


func abierta() -> bool:
	return _abierta


## Se está escribiendo la línea de ahora.
func escribiendo() -> bool:
	return _escribiendo


## La línea de ahora es la última.
func en_ultima() -> bool:
	return _indice + 1 >= _lineas.size()


## El rectángulo amarillo, en píxeles de ventana.
func marco() -> Rect2:
	return Rect2(_placa.position, _placa.size)


func _process(delta: float) -> void:
	if not _escribiendo:
		return
	_letras += delta * VELOCIDAD
	if _letras >= _texto.text.length():
		_texto.visible_characters = -1
		_acabar_de_escribir()
	else:
		_texto.visible_characters = int(_letras)


func _mostrar_linea() -> void:
	_texto.text = _lineas[_indice]
	_texto.visible_characters = 0
	_letras = 0.0
	_escribiendo = true
	_marca.visible = _indice + 1 < _lineas.size()
	_hablar("hablar")
	_poner_imagen(_animos[_indice])
	_colocar()


func _acabar_de_escribir() -> void:
	_escribiendo = false
	_hablar("quieto")
	escrita.emit()


func _hablar(animacion: String) -> void:
	if _anima and _anima.has_animation(animacion) and _anima.current_animation != animacion:
		_anima.play(animacion, 0.25)


func _entrar() -> void:
	_raiz.position = Vector2(0, 18) * _escala
	_raiz.modulate.a = 0.0
	_mover(Vector2.ZERO, 1.0, ENTRADA)


func _mover(destino: Vector2, opacidad: float, tiempo: float) -> Tween:
	if _giro:
		_giro.kill()
	_giro = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_giro.tween_property(_raiz, "position", destino, tiempo)
	_giro.tween_property(_raiz, "modulate:a", opacidad, tiempo)
	return _giro


func _ocultar() -> void:
	if _abierta:
		return
	_raiz.visible = false
	_vista.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_quitar_copia()


## La fuente de un .ttf, con el grosor pedido si es variable.
func _fuente(ruta: String, grosor: float) -> Font:
	var v := FontVariation.new()
	v.base_font = load(ruta)
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): grosor, ts.name_to_tag("opsz"): 36.0, ts.name_to_tag("SOFT"): 0.0, ts.name_to_tag("WONK"): 0.0}
	return v


func _montar() -> void:
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_placa = ColorRect.new()
	_placa.material = ShaderMaterial.new()
	(_placa.material as ShaderMaterial).shader = preload("res://nucleo/sombreadores/vineta.gdshader")
	_raiz.add_child(_placa)
	_imagen = TextureRect.new()
	_imagen.material = ShaderMaterial.new()
	(_imagen.material as ShaderMaterial).shader = preload("res://nucleo/sombreadores/retrato.gdshader")
	_imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_raiz.add_child(_imagen)
	_nombre = _etiqueta()
	_marca = _etiqueta()
	_marca.text = tecla + " »"
	_marca.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_texto = _etiqueta()
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_montar_vista()
	for nodo: Control in [_placa, _imagen]:
		nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_colocar()


func _etiqueta() -> Label:
	var e := Label.new()
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.add_theme_color_override("font_color", TINTA)
	e.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_raiz.add_child(e)
	return e


## Un mundo aparte para el busto: fondo transparente, luz cálida de frente y fría de lado.
func _montar_vista() -> void:
	_vista = SubViewport.new()
	_vista.own_world_3d = true
	_vista.transparent_bg = true
	_vista.msaa_3d = Viewport.MSAA_4X
	_vista.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vista)
	_camara = Camera3D.new()
	_camara.fov = 24.0
	_camara.environment = Environment.new()
	_camara.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camara.environment.ambient_light_color = Color("#9a94a8")
	_camara.environment.ambient_light_energy = 1.15
	_vista.add_child(_camara)
	_luz(Color("#ffd9a3"), 0.95, Vector3(-28, 28, 0))
	_luz(Color("#8fb0ff"), 0.55, Vector3(-12, -115, 0))
	_imagen.texture = _vista.get_texture()


func _luz(color: Color, fuerza: float, giro: Vector3) -> void:
	var l := DirectionalLight3D.new()
	l.light_color = color
	l.light_energy = fuerza
	l.rotation_degrees = giro
	_vista.add_child(l)


# ---------- Retrato ----------

## La imagen de ese ánimo; si el personaje no tiene ninguna, el busto en vivo.
func _poner_imagen(animo: String) -> void:
	if not _imagenes.has(animo):
		var original := Personaje.imagen_habla(_ruta, animo)
		if original:
			# Se ve mucho más pequeña de lo que es: sin mipmaps saldría dentada.
			var img := original.get_image()
			if img.is_compressed():
				img.decompress()
			img.generate_mipmaps()
			_imagenes[animo] = ImageTexture.create_from_image(img)
		else:
			_imagenes[animo] = null
	var suya: Texture2D = _imagenes[animo]
	_imagen.texture = suya if suya else _vista.get_texture()
	_vista.render_target_update_mode = SubViewport.UPDATE_DISABLED if suya else SubViewport.UPDATE_ALWAYS


func _poner_modelo(modelo: Node3D) -> void:
	_quitar_copia()
	if not modelo:
		return
	# Una copia limpia: los materiales del mundo dependen de sus cámaras y su niebla, y aquí no sirven.
	_copia = (load(Personaje.ruta_habla(modelo.scene_file_path)) as PackedScene).instantiate() if modelo.scene_file_path != "" else modelo.duplicate()
	for m: MeshInstance3D in _copia.find_children("*", "MeshInstance3D", true, false):
		var original := m.mesh.surface_get_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://nucleo/sombreadores/busto.gdshader")
		mat.set_shader_parameter("brillo", 1.0 if original and original.resource_name == "brillo" else 0.0)
		m.material_override = mat
	_copia.transform = Transform3D(Basis(Vector3.UP, 0.32), Vector3.ZERO)
	_vista.add_child(_copia)
	_anima = _copia.find_child("AnimationPlayer", true, false)
	if _anima:
		_anima.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		_anima.deterministic = true
		if _anima.has_animation("quieto"):
			_anima.play("quieto")
			_anima.advance(0.0)
	_encuadrar()


func _quitar_copia() -> void:
	if _copia:
		_copia.queue_free()
	_copia = null
	_anima = null


## Cabeza y hombros a partir de los huesos; si no hay esqueleto, por la caja del modelo.
func _encuadrar() -> void:
	var caja := _caja(_copia)
	var cabeza := Vector3(0, caja.end.y * 0.8, 0)
	var altura := caja.end.y * 0.2
	var esq: Skeleton3D = _copia.find_children("*", "Skeleton3D", true, false).front() if not _copia.find_children("*", "Skeleton3D", true, false).is_empty() else null
	if esq and esq.find_bone("cabeza") >= 0:
		cabeza = esq.global_transform * esq.get_bone_global_pose(esq.find_bone("cabeza")).origin
		altura = maxf(caja.end.y - cabeza.y, 0.2)
	# De la altura de la cabeza sale todo: abajo, un poco de pecho; arriba, aire sobre el sombrero o el pelo.
	var abajo := cabeza.y - altura * 0.7
	var arriba := cabeza.y + altura * 1.3
	var centro := Vector3(cabeza.x, (abajo + arriba) / 2.0, cabeza.z)
	var distancia := (arriba - abajo) / 2.0 / tan(deg_to_rad(_camara.fov / 2.0))
	_camara.keep_aspect = Camera3D.KEEP_HEIGHT
	_camara.position = centro + Vector3(0, 0, distancia)
	_camara.rotation = Vector3.ZERO


func _caja(nodo: Node3D) -> AABB:
	var total := AABB()
	var primera := true
	for m: MeshInstance3D in nodo.find_children("*", "MeshInstance3D", true, false):
		var a := nodo.transform * m.transform * m.get_aabb()
		total = a if primera else total.merge(a)
		primera = false
	return total


# ---------- Colocación ----------

## Abajo a la derecha, a la escala de la ventana. El rectángulo crece hacia arriba con los renglones.
func _colocar() -> void:
	if not _raiz:
		return
	var ventana := get_viewport().get_visible_rect().size
	_escala = ventana.y / REFERENCIA
	var k := _escala
	var retrato := (RETRATO * k).round()
	var fs := roundi(TEXTO * k)
	var interlinea := roundi(7 * k)
	_texto.add_theme_font_override("font", fuente)
	_texto.add_theme_font_size_override("font_size", fs)
	_texto.add_theme_constant_override("line_spacing", interlinea)
	_nombre.add_theme_font_override("font", fuente_nombre)
	_nombre.add_theme_font_size_override("font_size", roundi(NOMBRE * k))
	_marca.add_theme_font_override("font", fuente_nombre)
	_marca.add_theme_font_size_override("font_size", roundi(NOMBRE * k))
	# El tamaño sale de todas las líneas de la conversación, para que el rectángulo no salte al pasar de una a otra.
	var maximo := _largo(MUESTRA, fs)
	var ancho := maximo if ancho_completo else _largo(MUESTRA_MINIMA, fs)
	for linea in _lineas:
		ancho = clampf(_largo(linea, fs), ancho, maximo)
	_renglones = 1
	for linea in _lineas:
		var parrafo := TextParagraph.new()
		parrafo.width = ancho
		parrafo.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		parrafo.add_string(linea, fuente, fs)
		_renglones = maxi(_renglones, parrafo.get_line_count())
	_texto.custom_minimum_size = Vector2(ancho, 0)
	var alto_texto := _renglones * (fuente.get_height(fs) + interlinea)
	var alto_nombre := fuente_nombre.get_height(roundi(NOMBRE * k))
	var relleno := (RELLENO * k).round()
	var hueco := roundf(HUECO * k)
	var placa := Vector2(hueco + ancho + relleno.x * 1.4, relleno.y + alto_nombre + 6 * k + alto_texto + relleno.y * 1.15).round()
	var margen := roundf(MARGEN * k)
	var abajo_derecha := ventana - Vector2(margen, margen)
	_placa.size = placa
	_placa.position = abajo_derecha - placa
	(_placa.material as ShaderMaterial).set_shader_parameter("celda", maxf(1.0, roundf(k)))
	# Una imagen propia conserva su proporción: cabe en el sitio del retrato, centrada y apoyada abajo.
	var cabe := retrato
	var aumento := 1.0
	if _imagen.texture is ImageTexture:
		var tam := _imagen.texture.get_size()
		aumento = maxf(tam.x / retrato.x, tam.y / retrato.y)
		cabe = (tam / aumento).round()
	(_imagen.material as ShaderMaterial).set_shader_parameter("radio", 1.4 * aumento)
	_imagen.size = cabe
	_imagen.position = Vector2(_placa.position.x + hueco - (retrato.x + cabe.x) / 2.0, abajo_derecha.y - cabe.y).round()
	_vista.size = Vector2i(retrato)
	var x := _placa.position.x + hueco
	_nombre.position = Vector2(x, _placa.position.y + relleno.y)
	_nombre.size = Vector2(ancho, alto_nombre)
	_marca.position = Vector2(x, _nombre.position.y)
	_marca.size = Vector2(ancho, alto_nombre)
	_texto.position = Vector2(x, _nombre.position.y + alto_nombre + 6 * k)
	_texto.size = Vector2(ancho, alto_texto)


func _largo(texto: String, cuerpo: int) -> float:
	return ceilf(fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, cuerpo).x) + 2.0
