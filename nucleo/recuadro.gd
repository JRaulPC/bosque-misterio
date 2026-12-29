class_name Recuadro
extends CanvasLayer
## Un recuadro en la pantalla, sin pausar el juego, que enseña otra cosa: una escena entera (`mostrar_escena`)
## o el mismo mundo visto desde otro punto (`mostrar_punto`). No captura ratón ni foco.
## Se construye por código; basta un nodo en la escena (o `Recuadro.new()` colgado de otro).
##
##   $Recuadro.mostrar_punto($Pista, {"metros": 6})
##   $Recuadro.mostrar_escena("res://mundo/pueblo.tscn", {"mira": "Embarcadero", "metros": 14})
##   $Recuadro.mover_vista({"metros": 4, "giro": 30}, 1.5)
##   $Recuadro.cerrar()
##
## Opciones de vista (las de mostrar_* y mover_vista): `mira` (nodo, nombre de nodo de la escena o Vector3), `metros`
## (alto que se ve), `giro` e `inclinacion` (grados que se suman a los del estilo), y `ojo` (Transform3D global) con `campo`
## (grados) para ver en perspectiva. `cuadros` limita los cuadros por segundo del recuadro (con una escena, 15 por defecto: es lo que
## más abarata; 0 los dibuja todos).

signal abierto_del_todo
signal cerrado

enum Sitio { ARRIBA_IZQUIERDA, ARRIBA_DERECHA, ABAJO_IZQUIERDA, ABAJO_DERECHA, CENTRO }
enum Modo { NADA, PUNTO, ESCENA, ESCENA_CAMARA }

const FUENTE_CURSIVA := "res://assets/fuentes/Fraunces-Italic.ttf"
const TINTA := Color("#1E1710")
## Medidas a 720 de alto; todo crece con la ventana.
const REFERENCIA := 720.0
const MARGEN := 28.0
const BORDE := 9.0
const CABECERA := 26.0
const TITULO := 17
## Todas las capas: una escena sin Pintor no usa las del mundo.
const TODAS := 1048575
const ENTRADA := 0.25
const FONDO := preload("res://nucleo/sombreadores/recuadro_marco.gdshader")
const IMAGEN := preload("res://nucleo/sombreadores/recuadro.gdshader")
const AEROGRAFO := preload("res://nucleo/sombreadores/aerografo.gdshader")
const LIENZO := preload("res://nucleo/sombreadores/lienzo.gdshader")

@export var sitio := Sitio.ARRIBA_DERECHA:
	set(v):
		sitio = v
		_colocar()
## Alto del hueco de la imagen, como fracción del alto de la ventana.
@export_range(0.1, 0.9, 0.01) var tamano := 0.3:
	set(v):
		tamano = v
		_colocar()
@export var proporcion := 16.0 / 9.0:
	set(v):
		proporcion = maxf(v, 0.2)
		_colocar()
@export var titulo := "":
	set(v):
		titulo = v
		if _titulo:
			_titulo.text = v.to_upper()
		_colocar()

var _modo := Modo.NADA
var _abierto := false
var _raiz: Control
var _marco: ColorRect
var _imagen: TextureRect
var _titulo: Label
var _fuente: Font
## La vista que se cuelga del recuadro (con la cadena del aerógrafo es `_tope`; sin ella, `_vista`).
var _tope: SubViewport
## El color del mundo, y con la cadena del aerógrafo también los datos (qué es nítido), la pulverización y el lienzo.
var _vista: SubViewport
var _datos: SubViewport
var _aero: SubViewport
var _camara: Camera3D
var _camara_datos: Camera3D
var _mat_aero := ShaderMaterial.new()
var _mat_lienzo := ShaderMaterial.new()
var _estilo_visto: Dictionary
## Vistas que se pueden dibujar a menos cuadros, y cuántos por segundo (0 = todos).
var _sub: Array[SubViewport] = []
var _cuadros := 0.0
var _acum := 0.0
var _px := 1.0
var _lineas := 1.0
var _escena: Node
var _dentro: Pintor
var _fuera: Pintor
var _objetivo: Node3D
## La vista de ahora: foco, metros, giro e inclinacion (extra, en grados), ojo y campo (perspectiva) y persp.
var _e := {}
var _escala := 1.0
var _aparicion: Tween
var _movimiento: Tween
var _mueve_foco := false


func _ready() -> void:
	layer = 18
	_fuente = _fuente_de(FUENTE_CURSIVA, 500.0)
	_montar()
	_raiz.visible = false
	set_process(false)
	get_viewport().size_changed.connect(_colocar)


## Otra escena entera dentro del recuadro, con su propio mundo y su propio Pintor si lo trae.
func mostrar_escena(ruta: String, opciones := {}) -> void:
	var paquete := load(ruta) as PackedScene
	if paquete == null or not is_inside_tree():
		push_warning("Recuadro: no se puede abrir %s" % ruta)
		return
	_vaciar()
	_crear_vista(true)
	_cuadros = float(opciones.get("cuadros", 15.0))
	_escena = paquete.instantiate()
	_apagar(_escena)
	_vista.add_child(_escena)
	_dentro = Vista.primero(_escena, "pintor") as Pintor
	_fuera = Pintor.de(self)
	var foco := Vector3.ZERO
	if _dentro:
		_modo = Modo.ESCENA
		_dentro.tomar(self)
		foco = _dentro.seguir.global_position if _dentro.seguir else _dentro.foco
		_e = _vista_base(foco, _dentro.metros)
		_e.giro = _dentro.giro_extra
		_e.inclinacion = _dentro.inclinacion_extra
	else:
		_modo = Modo.ESCENA_CAMARA
		var c := _escena.find_children("*", "Caminante", true, false)
		_montar_camara(TODAS, Color(_estilo().nieblaColor))
		if _escena.find_children("*", "DirectionalLight3D", true, false).is_empty():
			var sol := DirectionalLight3D.new()
			sol.rotation_degrees = Vector3(-50, -30, 0)
			_vista.add_child(sol)
		_camara.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_camara.environment.ambient_light_color = Color("#9a94a8")
		_camara.environment.ambient_light_energy = 1.0
		_e = _vista_base((c[0] as Node3D).global_position if not c.is_empty() else Vector3.ZERO, 12.0)
	_fijar(_leer(opciones))
	_listar_sub()
	_abrir()


## El mundo en vivo visto desde otro punto. `objetivo` es un Node3D (lo sigue) o un Vector3.
func mostrar_punto(objetivo: Variant, opciones := {}) -> void:
	if not is_inside_tree():
		push_warning("Recuadro: hay que colgarlo del árbol antes de usarlo")
		return
	_vaciar()
	_modo = Modo.PUNTO
	_fuera = Pintor.de(self)
	_cuadros = float(opciones.get("cuadros", 0.0))
	_crear_cadena()
	_e = _vista_base(Vector3.ZERO, 10.0)
	var o: Dictionary = opciones.duplicate()
	o["mira"] = objetivo
	_fijar(_leer(o))
	_aplicar_estilo()
	_abrir()


## Acerca, gira o desplaza la vista con suavidad (con 0 segundos, de golpe). Admite las mismas opciones que al abrir.
func mover_vista(opciones: Dictionary, segundos: float) -> void:
	if _modo == Modo.NADA:
		return
	if _movimiento:
		_movimiento.kill()
	var d := _leer(opciones)
	if segundos <= 0.0:
		_fijar(d)
		return
	var desde := _e.duplicate()
	if d.get("persp", false) and not desde.persp:
		desde.ojo = _ojo_actual()
	_mueve_foco = d.has("foco")
	_movimiento = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_movimiento.tween_method(_mezclar.bind(desde, d), 0.0, 1.0, segundos)
	_movimiento.finished.connect(_fin_movimiento.bind(d))


func cerrar() -> void:
	if not _abierto:
		return
	_abierto = false
	_animar(false)


func abierto() -> bool:
	return _abierto


func _process(delta: float) -> void:
	if not _vista:
		return
	if _objetivo and not _mueve_foco:
		if is_instance_valid(_objetivo):
			_e.foco = _objetivo.global_position
		else:
			_objetivo = null
	if _modo == Modo.PUNTO and _fuera and not is_same(_fuera.estilo, _estilo_visto):
		_aplicar_estilo()
	_aplicar()
	if _modo == Modo.PUNTO and _fuera:
		_fuera.foco_recuadro = _e.foco
	if _cuadros > 0.0:
		_acum += delta
		var toca := _acum >= 1.0 / _cuadros
		if toca:
			_acum = fmod(_acum, 1.0 / _cuadros)
		_poner_modo(SubViewport.UPDATE_ONCE if toca else SubViewport.UPDATE_DISABLED)


# ---------- Vista ----------

func _vista_base(foco: Vector3, metros: float) -> Dictionary:
	return {"foco": foco, "metros": metros, "giro": 0.0, "inclinacion": 0.0, "ojo": Transform3D(), "campo": 60.0, "persp": false}


## Lo que piden las opciones, solo lo que traen. `nodo` es a quién seguir (null si se mira un punto fijo).
func _leer(opciones: Dictionary) -> Dictionary:
	var d := {}
	if opciones.has("mira"):
		var m: Variant = opciones.mira
		if m is String and _escena:
			m = _escena.find_child(m, true, false)
			if m == null:
				push_warning("Recuadro: no hay ningún nodo «%s» en la escena" % opciones.mira)
		if m is Node3D:
			d.foco = (m as Node3D).global_position
			d.nodo = m
		elif m is Vector3:
			d.foco = m
			d.nodo = null
	for k in ["metros", "giro", "inclinacion", "campo"]:
		if opciones.has(k):
			d[k] = float(opciones[k])
	if opciones.has("cuadros"):
		_cuadros = float(opciones.cuadros)
		if _cuadros <= 0.0:
			_poner_modo(SubViewport.UPDATE_ALWAYS)
	if opciones.has("ojo") and opciones.ojo is Transform3D:
		d.ojo = opciones.ojo
		d.persp = true
	return d


func _fijar(d: Dictionary) -> void:
	for k: String in d:
		if k != "nodo":
			_e[k] = d[k]
	if d.has("nodo"):
		_objetivo = d.nodo
	_aplicar()


func _mezclar(t: float, desde: Dictionary, d: Dictionary) -> void:
	for k: String in d:
		match k:
			"foco": _e.foco = (desde.foco as Vector3).lerp(d.foco, t)
			"ojo": _e.ojo = (desde.ojo as Transform3D).interpolate_with(d.ojo, t)
			"persp": _e.persp = d.persp or (desde.persp and t < 1.0)
			"nodo": pass
			_: _e[k] = lerpf(desde[k], d[k], t)
	_aplicar()


func _fin_movimiento(d: Dictionary) -> void:
	_mueve_foco = false
	if d.has("nodo"):
		_objetivo = d.nodo


func _ojo_actual() -> Transform3D:
	if _camara:
		return _camara.global_transform
	return _dentro.vista_iso() if _dentro else Transform3D()


func _aplicar() -> void:
	if _modo == Modo.ESCENA:
		var p := _dentro
		p.foco = _e.foco
		p.metros = _e.metros
		p.giro_extra = _e.giro
		p.inclinacion_extra = _e.inclinacion
		p.perspectiva = _e.persp
		if _e.persp:
			p.ojo = _e.ojo
			p.campo = _e.campo
	elif _camara and _camara.is_inside_tree():
		_aplicar_camara()


func _aplicar_camara() -> void:
	var est := _estilo()
	# Con la cadena, la vista lleva 3 líneas de margen que el lienzo recorta: la cámara las incluye.
	var margen := float(_vista.size.y) / maxf(_lineas, 1.0) if _modo == Modo.PUNTO else 1.0
	var cuerpo: Transform3D
	var u := 1.0
	if _e.persp:
		cuerpo = (_e.ojo as Transform3D).orthonormalized()
		for c: Camera3D in _camaras():
			c.projection = Camera3D.PROJECTION_PERSPECTIVE
			c.near = Pintor.NEAR_PERSP
			c.fov = _e.campo
			c.global_transform = cuerpo
	else:
		var inc := deg_to_rad(est.inclinacion + _e.inclinacion)
		var giro := deg_to_rad(est.giro + _e.giro)
		var adelante := Vector3(-sin(giro) * cos(inc), -sin(inc), -cos(giro) * cos(inc))
		var centro: Vector3 = _e.foco + Vector3.UP * 0.8
		for c: Camera3D in _camaras():
			c.projection = Camera3D.PROJECTION_ORTHOGONAL
			c.near = 1.0
			c.size = _e.metros * margen
			c.look_at_from_position(centro - adelante * 60.0, centro)
		cuerpo = _camara.global_transform
		u = _e.metros / maxf(_lineas, 1.0)
	if _modo == Modo.PUNTO:
		_pasar_aerografo(est, cuerpo, u)


## Los datos del aerógrafo y del lienzo que cambian con la cámara: dónde cae el grano, cuántos píxeles tiene un metro, el difuminado.
func _pasar_aerografo(est: Dictionary, cuerpo: Transform3D, u: float) -> void:
	var origen: Vector2
	var pm: float
	var difuso: float = est.difuso
	var estela: float = est.estela
	if _e.persp:
		# Como el Pintor: sin zoom, con los metros por píxel del zoom del estilo, y el grano viaja con los giros.
		var adelante := -cuerpo.basis.z
		var lado := Vector3(cuerpo.basis.x.x, 0, cuerpo.basis.x.z)
		var derecha := lado.normalized() if lado.length() > 0.001 else Vector3(adelante.z, 0, -adelante.x).normalized()
		var angular := 2.0 * tan(deg_to_rad(_e.campo) * 0.5) / maxf(float(_vista.size.y), 1.0)
		var f := 1.0 / angular
		var m: float = est.zoom / maxf(_lineas, 1.0)
		pm = 1.0 / m
		origen = Vector2(roundf(-atan2(-adelante.x, -adelante.z) * f + cuerpo.origin.dot(derecha) / m), roundf(-asin(clampf(adelante.y, -1.0, 1.0)) * f - cuerpo.origin.y / m))
	else:
		pm = 1.0 / u
		var centro: Vector3 = _e.foco + Vector3.UP * 0.8
		origen = Vector2(roundf(centro.dot(cuerpo.basis.x) * pm), -roundf(centro.dot(cuerpo.basis.y) * pm))
		# El difuminado crece y mengua con el zoom, como en el Pintor.
		var cerca: float = _e.metros / est.zoom
		difuso *= cerca
		estela *= cerca
	_mat_aero.set_shader_parameter("origen", origen)
	_mat_aero.set_shader_parameter("pm", pm)
	_mat_aero.set_shader_parameter("difuso", difuso)
	_mat_aero.set_shader_parameter("estela", estela)
	_mat_lienzo.set_shader_parameter("ancla", Vector2(fposmod(origen.x, 64.0), fposmod(origen.y, 64.0)))


func _camaras() -> Array[Camera3D]:
	var l: Array[Camera3D] = [_camara]
	if _camara_datos:
		l.append(_camara_datos)
	return l


## El estilo del Pintor del mundo principal, o el de base si no hay.
func _estilo() -> Dictionary:
	return _fuera.estilo if _fuera and not _fuera.estilo.is_empty() else Estilo.BASE


# ---------- Montaje de la vista ----------

func _crear_vista(propio: bool) -> void:
	_vista = SubViewport.new()
	if propio:
		_vista.own_world_3d = true
	else:
		_vista.world_3d = get_viewport().find_world_3d()
	_vista.handle_input_locally = false
	_vista.gui_disable_input = true
	_vista.physics_object_picking = false
	_vista.positional_shadow_atlas_size = 0
	_vista.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_tope = _vista
	add_child(_vista)
	_imagen.texture = _vista.get_texture()
	_colocar()


## El mundo compartido visto por una cámara de color y otra de datos, pasado por el aerógrafo y el lienzo del Pintor.
## Cada vista cuelga de la que la usa, para que Godot las dibuje en orden.
func _crear_cadena() -> void:
	var mundo := get_viewport().find_world_3d()
	_tope = _nueva_vista(null)
	_aero = _nueva_vista(null)
	_tope.add_child(_aero)
	_vista = _nueva_vista(mundo)
	_datos = _nueva_vista(mundo)
	_aero.add_child(_vista)
	_aero.add_child(_datos)
	add_child(_tope)
	var estilo := _estilo()
	_montar_camara(Pintor.MUNDO | Pintor.CAM_RECUADRO, Color(estilo.nieblaColor))
	_camara_datos = Camera3D.new()
	_camara_datos.cull_mask = Pintor.MUNDO | Pintor.CAM_DATOS | Pintor.CAM_RECUADRO
	_camara_datos.far = 190.0
	_camara_datos.environment = Environment.new()
	_camara_datos.environment.background_mode = Environment.BG_COLOR
	_camara_datos.environment.background_color = Color.BLACK
	_datos.add_child(_camara_datos)
	_mat_aero.shader = AEROGRAFO
	_mat_lienzo.shader = LIENZO
	for v: Array in [[_aero, _mat_aero], [_tope, _mat_lienzo]]:
		var rect := ColorRect.new()
		rect.material = v[1]
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v[0].add_child(rect)
	_mat_aero.set_shader_parameter("cuadro", _vista.get_texture())
	_mat_aero.set_shader_parameter("datos", _datos.get_texture())
	_mat_lienzo.set_shader_parameter("datos", _datos.get_texture())
	_imagen.texture = _tope.get_texture()
	_estilo_visto = {}
	_colocar()


func _nueva_vista(mundo: World3D) -> SubViewport:
	var v := SubViewport.new()
	if mundo:
		v.world_3d = mundo
	else:
		v.disable_3d = true
	v.handle_input_locally = false
	v.gui_disable_input = true
	v.physics_object_picking = false
	v.positional_shadow_atlas_size = 0
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return v


## Pasa al aerógrafo y al lienzo lo que dice el estilo de ahora (se repite si el Pintor cambia de estilo).
func _aplicar_estilo() -> void:
	if not _aero:
		return
	var e := _estilo()
	_estilo_visto = _fuera.estilo if _fuera else Estilo.BASE
	var nitidez: float = e.nitidez if e.pincel > 0.0 or e.aero > 0.0 else 0.0
	_mat_aero.set_shader_parameter("aero", e.aero)
	_mat_aero.set_shader_parameter("grano", e.grano)
	_mat_aero.set_shader_parameter("nitidez", nitidez)
	_mat_lienzo.set_shader_parameter("nitidez", nitidez)
	_mat_lienzo.set_shader_parameter("aero", e.aero)
	for k in ["tramado", "niveles", "saturacion", "contraste", "tinte"]:
		_mat_lienzo.set_shader_parameter(k, e[k])
	_mat_lienzo.set_shader_parameter("tinte_color", _crudo(e.tinteColor))
	var paleta := PackedVector3Array()
	for c: String in e.colores:
		paleta.append(_crudo(c))
	paleta.resize(32)
	_mat_lienzo.set_shader_parameter("paleta", paleta)
	_mat_lienzo.set_shader_parameter("colores", mini(e.colores.size(), 32))
	# Sin aerógrafo, el lienzo toma la imagen directamente.
	_mat_lienzo.set_shader_parameter("cuadro", (_aero if e.aero > 0.0 else _vista).get_texture())
	_camara.environment.background_color = Color(e.nieblaColor)
	_aero.render_target_update_mode = SubViewport.UPDATE_ALWAYS if e.aero > 0.0 else SubViewport.UPDATE_DISABLED
	_listar_sub()
	_colocar()


func _crudo(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)


## Las vistas que se están dibujando: son las que se pueden dibujar a menos cuadros.
func _listar_sub() -> void:
	_sub.clear()
	if _modo == Modo.PUNTO:
		_sub.append_array([_tope, _vista, _datos])
		if _estilo().aero > 0.0:
			_sub.append(_aero)
	elif _vista:
		_sub.append(_vista)
		if _dentro:
			for v: SubViewport in _dentro.find_children("*", "SubViewport", true, false):
				if v.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
					_sub.append(v)
	_acum = 1e9


func _poner_modo(modo: SubViewport.UpdateMode) -> void:
	for v in _sub:
		if is_instance_valid(v):
			v.render_target_update_mode = modo


func _montar_camara(capas: int, fondo: Color) -> void:
	_camara = Camera3D.new()
	_camara.cull_mask = capas
	_camara.far = 190.0
	_camara.environment = Environment.new()
	_camara.environment.background_mode = Environment.BG_COLOR
	_camara.environment.background_color = fondo
	_vista.add_child(_camara)
	_camara.make_current()


## Lo que no debe estar dentro de un recuadro: el probador, el botón de investigar, la viñeta, y el personaje quieto.
func _apagar(escena: Node) -> void:
	var sobran: Array[Node] = []
	for n in [escena] + escena.find_children("*", "", true, false):
		if n is Probador or n is Interactor or n is Vineta:
			sobran.append(n)
		elif n is Caminante:
			n.bloqueado = true
	for n in sobran:
		if is_instance_valid(n) and n != escena:
			n.free()


## Suelta lo que hubiera dentro del recuadro, sin esperar al cuadro siguiente.
func _vaciar() -> void:
	if _movimiento:
		_movimiento.kill()
	_mueve_foco = false
	_modo = Modo.NADA
	if _tope:
		remove_child(_tope)
		_tope.queue_free()
	_tope = null
	_vista = null
	_datos = null
	_aero = null
	_camara = null
	_camara_datos = null
	_sub.clear()
	_cuadros = 0.0
	_escena = null
	_dentro = null
	_fuera = null
	_objetivo = null
	_e = {}
	if _imagen:
		_imagen.texture = null


# ---------- Aparecer y desaparecer ----------

func _abrir() -> void:
	var estaba := _abierto
	_abierto = true
	_raiz.visible = true
	set_process(true)
	_colocar()
	_aplicar()
	if estaba:
		abierto_del_todo.emit.call_deferred()
	else:
		_animar(true)


func _animar(entra: bool) -> void:
	if _aparicion:
		_aparicion.kill()
	if entra and not _raiz.visible:
		_raiz.visible = true
	if entra and _raiz.modulate.a >= 1.0:
		_raiz.position = _desvio()
		_raiz.modulate.a = 0.0
	_aparicion = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_aparicion.tween_property(_raiz, "position", Vector2.ZERO if entra else _desvio(), ENTRADA)
	_aparicion.tween_property(_raiz, "modulate:a", 1.0 if entra else 0.0, ENTRADA)
	_aparicion.finished.connect(_acabar.bind(entra))


func _acabar(entra: bool) -> void:
	if entra:
		abierto_del_todo.emit()
		return
	_vaciar()
	_raiz.visible = false
	set_process(false)
	cerrado.emit()


## De dónde viene al aparecer: del borde de la pantalla más cercano.
func _desvio() -> Vector2:
	var k := 14.0 * _escala
	match sitio:
		Sitio.ARRIBA_IZQUIERDA, Sitio.ARRIBA_DERECHA: return Vector2(0, -k)
		Sitio.CENTRO: return Vector2(0, k * 0.7)
	return Vector2(0, k)


# ---------- Dibujo ----------

func _fuente_de(ruta: String, grosor: float) -> Font:
	var v := FontVariation.new()
	v.base_font = load(ruta)
	var ts := TextServerManager.get_primary_interface()
	v.variation_opentype = {ts.name_to_tag("wght"): grosor, ts.name_to_tag("opsz"): 36.0, ts.name_to_tag("SOFT"): 0.0, ts.name_to_tag("WONK"): 0.0}
	return v


func _montar() -> void:
	_raiz = Control.new()
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.focus_mode = Control.FOCUS_NONE
	add_child(_raiz)
	_marco = ColorRect.new()
	_marco.material = ShaderMaterial.new()
	(_marco.material as ShaderMaterial).shader = FONDO
	_raiz.add_child(_marco)
	_imagen = TextureRect.new()
	_imagen.material = ShaderMaterial.new()
	(_imagen.material as ShaderMaterial).shader = IMAGEN
	_imagen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_raiz.add_child(_imagen)
	_titulo = Label.new()
	_titulo.text = titulo.to_upper()
	_titulo.add_theme_color_override("font_color", TINTA)
	_titulo.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	_titulo.add_theme_font_override("font", _fuente)
	_titulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_raiz.add_child(_titulo)
	for nodo: Control in [_marco, _imagen, _titulo]:
		nodo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nodo.focus_mode = Control.FOCUS_NONE
	_colocar()


## En su sitio, a la escala de la ventana, con el tamaño de la imagen pedido.
func _colocar() -> void:
	if not _raiz:
		return
	var ventana := Vector2(get_viewport().get_visible_rect().size)
	var k := ventana.y / REFERENCIA
	_escala = k
	var celda := maxf(1.0, roundf(k))
	var alto := maxf(roundf(ventana.y * tamano), 24.0)
	var hueco := Vector2(roundf(alto * proporcion), alto)
	var borde := roundf(BORDE * k)
	var cabecera := roundf(CABECERA * k) if titulo != "" else 0.0
	var placa := hueco + Vector2(borde * 2.0, borde * 2.0 + cabecera)
	var margen := roundf(MARGEN * k)
	var pos := Vector2(margen, margen)
	match sitio:
		Sitio.ARRIBA_DERECHA: pos.x = ventana.x - margen - placa.x
		Sitio.ABAJO_IZQUIERDA: pos.y = ventana.y - margen - placa.y
		Sitio.ABAJO_DERECHA: pos = ventana - Vector2(margen, margen) - placa
		Sitio.CENTRO: pos = ((ventana - placa) / 2.0).round()
	_marco.position = pos
	_marco.size = placa
	var m := _marco.material as ShaderMaterial
	m.set_shader_parameter("tam", placa)
	m.set_shader_parameter("hueco", Vector4(borde, borde + cabecera, hueco.x, hueco.y))
	m.set_shader_parameter("radio", 10.0 * k)
	m.set_shader_parameter("radio_hueco", 5.0 * k)
	m.set_shader_parameter("linea", maxf(1.0, roundf(2.0 * k)))
	m.set_shader_parameter("filete", maxf(1.0, roundf(k)))
	m.set_shader_parameter("celda", celda)
	_imagen.position = pos + Vector2(borde, borde + cabecera)
	_imagen.size = hueco
	var i := _imagen.material as ShaderMaterial
	i.set_shader_parameter("tam", hueco)
	i.set_shader_parameter("radio", 5.0 * k)
	i.set_shader_parameter("suave", maxf(1.5, 2.0 * k))
	i.set_shader_parameter("celda", celda)
	_titulo.add_theme_font_size_override("font_size", roundi(TITULO * k))
	_titulo.position = pos + Vector2(borde + 4.0 * k, borde * 0.5)
	_titulo.size = Vector2(hueco.x - 8.0 * k, cabecera + borde * 0.5)
	_titulo.visible = titulo != ""
	if _vista:
		_dimensionar(hueco, ventana)


## Tamaño de las vistas. Con la cadena del aerógrafo, el lienzo amplía a píxeles enteros del estilo; con una escena propia
## manda su Pintor, que ya pinta al tamaño que le toca.
func _dimensionar(hueco: Vector2, ventana: Vector2) -> void:
	# El aerógrafo ya difumina y da grano en el punto; la escena solo trae el suyo, que aquí se refuerza un poco.
	var i := _imagen.material as ShaderMaterial
	i.set_shader_parameter("desenfoque", 0.4 if _modo == Modo.PUNTO else 1.1)
	i.set_shader_parameter("grano", 0.025 if _modo == Modo.PUNTO else 0.07)
	if _modo != Modo.PUNTO:
		_vista.size = Vector2i(maxf(8.0, ceilf(hueco.x)), maxf(8.0, ceilf(hueco.y)))
		_imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return
	_px = maxf(1.0, roundf(ventana.y / float(_estilo().alto)))
	_lineas = maxf(hueco.y / _px, 8.0)
	var v := Vector2i(ceili(hueco.x / _px) + 3, ceili(_lineas) + 3)
	for vista: SubViewport in [_vista, _datos, _aero]:
		vista.size = v
	_tope.size = Vector2i(hueco)
	_imagen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mat_aero.set_shader_parameter("res", Vector2(v))
	_mat_lienzo.set_shader_parameter("res", Vector2(v))
	_mat_lienzo.set_shader_parameter("pantalla", hueco)
	_mat_lienzo.set_shader_parameter("escala", _px)
	_mat_lienzo.set_shader_parameter("resto", Vector2.ZERO)
