class_name Pintor
extends Node
## Dibuja la escena con un estilo del laboratorio.
##
## La escena se dibuja, se repinta con pinceladas o con aerógrafo, según el estilo, y se lleva a la ventana.
## En el editor todo se ve sin pintar, para poder colocar las cosas con comodidad.
## Grupos que entiende: "destacado" (personaje y pistas, más nítidos), "agua" y "foco" (luces con halo).

const CAPA_AGUA := 1 << 1
const CAM_NORMAL := 1 << 17
const CAM_REFLEJO := 1 << 18
const CAM_DATOS := 1 << 19
const MUNDO := (1 << 17) - 1
## Grosor de cada capa de pinceladas, cuántas veces cubre el lienzo y a partir de qué detalle aparece.
const PINCELADAS := [[1.5, 3.0, 0.0], [0.85, 2.2, 0.07], [0.42, 2.4, 0.16], [0.2, 1.7, 0.0]]
const MAX_PINCELADAS := 60000

@export_file("*.json") var archivo_estilo := "res://estilos/aerografo.json"
## A quién sigue la cámara.
@export var seguir: Node3D
## Punto que se mira si no se sigue a nadie.
@export var foco := Vector3(-1.5, 0, 3)
@export_group("Zoom")
## Lo más cerca: metros de alto que se ven.
@export_range(4.0, 60.0, 0.5) var metros_min := 4.0
## Lo más lejos: metros de alto que se ven.
@export_range(4.0, 60.0, 0.5) var metros_max := 28.0

var estilo: Dictionary
var derecha := Vector3.RIGHT
## Tiempo a saltos, según los cuadros por segundo del estilo. Lo usan las animaciones.
var tiempo := 0.0
## Metros de alto que se ven ahora. Empieza en el zoom del estilo.
var metros := 0.0

var _metros_meta := 0.0
var _reloj := 0.0
var _mundo: SubViewport
var _datos: SubViewport
var _normales: SubViewport
var _linea: SubViewport
var _reflejo: SubViewport
var _pintura: SubViewport
var _aero: SubViewport
var _camaras: Array[Camera3D] = []
var _sol: DirectionalLight3D
var _agua: MeshInstance3D
var _materiales: Dictionary = {}
var _mat_agua := ShaderMaterial.new()
var _mat_linea := ShaderMaterial.new()
var _mat_lienzo := ShaderMaterial.new()
var _mat_aero := ShaderMaterial.new()
var _capas: Array[MultiMeshInstance3D] = []
var _focos: Array[OmniLight3D] = []
var _res := Vector2i.ZERO


func _ready() -> void:
	add_to_group("pintor")
	estilo = Estilo.leer(archivo_estilo)
	metros = clampf(estilo.zoom, metros_min, metros_max)
	_metros_meta = metros
	if seguir:
		foco = seguir.global_position
	var mundo := get_viewport().find_world_3d()
	get_viewport().disable_3d = true

	# Cada vista cuelga de la que la usa, para que Godot las dibuje en orden.
	_aero = _vista(null, self)
	_aero.disable_3d = true
	_pintura = _vista(null, _aero)
	_linea = _vista(null, _pintura)
	_linea.disable_3d = true
	_datos = _vista(mundo, _linea)
	_normales = _vista(mundo, _linea)
	_mundo = _vista(mundo, _linea)
	_reflejo = _vista(mundo, _mundo)
	_camaras = [
		_camara(_mundo, MUNDO, _color("nieblaColor")),
		_camara(_datos, MUNDO | CAM_DATOS, Color.BLACK),
		_camara(_reflejo, (MUNDO & ~CAPA_AGUA) | CAM_REFLEJO, Color.BLACK),
		_camara(_normales, MUNDO | CAM_NORMAL, Color.BLACK),
	]
	_montar_lienzo()
	_mat_agua.shader = preload("res://nucleo/sombreadores/agua.gdshader")
	_sol = DirectionalLight3D.new()
	_sol.shadow_enabled = true
	_sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sol.directional_shadow_max_distance = 150.0
	_sol.shadow_normal_bias = 1.0
	add_child(_sol)
	vestir(get_parent())


## Cambia de estilo con el juego en marcha.
func cargar(ruta: String) -> void:
	var antes: float = estilo.zoom
	archivo_estilo = ruta
	estilo = Estilo.leer(ruta)
	# Cada estilo trae su encuadre; se respeta lo que se haya acercado o alejado.
	acercar(antes / estilo.zoom)
	aplicar()


## Acerca (más de 1) o aleja (menos de 1), sin pasar de los límites.
func acercar(factor: float) -> void:
	_metros_meta = clampf(_metros_meta / factor, metros_min, metros_max)


## Rueda, panel táctil (dos dedos o pellizco), teclas + y −, y botones superiores del mando.
func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMagnifyGesture:
		acercar(maxf(evento.factor, 0.1))
	elif evento is InputEventPanGesture:
		acercar(exp(-evento.delta.y * 0.04))
	elif evento is InputEventMouseButton and evento.pressed:
		match evento.button_index:
			MOUSE_BUTTON_WHEEL_UP: acercar(1.1)
			MOUSE_BUTTON_WHEEL_DOWN: acercar(1.0 / 1.1)
	elif evento is InputEventKey and evento.pressed:
		match evento.keycode:
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD: acercar(1.1)
			KEY_MINUS, KEY_KP_SUBTRACT: acercar(1.0 / 1.1)
	elif evento is InputEventJoypadButton and evento.pressed:
		match evento.button_index:
			JOY_BUTTON_RIGHT_SHOULDER: acercar(1.25)
			JOY_BUTTON_LEFT_SHOULDER: acercar(1.0 / 1.25)


## Pone los materiales del mundo a un nodo y a todo lo que cuelga de él.
func vestir(nodo: Node) -> void:
	var destacado := false
	var padre := nodo.get_parent()
	while padre:
		destacado = destacado or padre.is_in_group("destacado")
		padre = padre.get_parent()
	_vestir(nodo, destacado, 0.0)
	aplicar()


func _vestir(nodo: Node, destacado: bool, mece: float) -> void:
	if nodo == self:
		return
	destacado = destacado or nodo.is_in_group("destacado")
	mece = nodo.get_meta("mece", mece)
	if nodo.is_in_group("agua"):
		_agua = nodo
		_agua.layers = CAPA_AGUA
		_agua.material_override = _mat_agua
	elif nodo is MeshInstance3D and nodo.mesh:
		var original: Material = nodo.mesh.surface_get_material(0)
		nodo.material_override = _material(destacado, mece, original != null and original.resource_name == "brillo")
	elif nodo is MultiMeshInstance3D:
		nodo.material_override = _material(destacado, mece, false)
	elif nodo is OmniLight3D and not nodo in _focos:
		nodo.set_meta("fuerza", nodo.light_energy)
		if not nodo is Lampara: # viene dentro de un modelo: un farol, unas astas...
			nodo.set_meta("halo", 0.4)
		nodo.omni_attenuation = 1.4
		_focos.append(nodo)
		nodo.tree_exiting.connect(_focos.erase.bind(nodo))
	for hijo in nodo.get_children(true):
		_vestir(hijo, destacado, mece)


func aplicar() -> void:
	var e := estilo
	var a := deg_to_rad(e.luzGiro)
	_sol.look_at_from_position(Vector3(sin(a) * 34, 40, cos(a) * 34), Vector3.ZERO)
	_sol.light_color = _color("luzColor")
	_sol.light_energy = e.luzFuerza / PI
	for m: ShaderMaterial in _materiales.values() + [_mat_agua, _mat_linea]:
		m.set_shader_parameter("niebla_color", _lineal("nieblaColor"))
		m.set_shader_parameter("niebla_altura", e.nieblaAltura)
		m.set_shader_parameter("nitidez", _nitidez())
		for k in ["niebla", "cierre", "capas", "halo", "viento", "pasos", "reflejo", "ondas"]:
			m.set_shader_parameter(k, e[k])
		m.set_shader_parameter("ambiente_color", _lineal("ambienteColor"))
		m.set_shader_parameter("ambiente", e.ambienteFuerza)
	_mat_agua.set_shader_parameter("agua_color", _lineal("aguaColor"))
	_mat_agua.set_shader_parameter("destello", _lineal("luzColor") * minf(1.0, e.luzFuerza / 3.0))
	_mat_linea.set_shader_parameter("contorno", e.contorno)
	_mat_linea.set_shader_parameter("arista", e.arista)
	# Las normales solo hacen falta para trazar.
	_normales.render_target_update_mode = SubViewport.UPDATE_ALWAYS if e.contorno + e.arista > 0.0 else SubViewport.UPDATE_DISABLED
	_camaras[0].environment.background_color = _color("nieblaColor")
	var cielo := _color("nieblaColor").srgb_to_linear().lerp(_color("luzColor").srgb_to_linear(), 0.25) * 0.78
	cielo.a = 1.0
	_camaras[2].environment.background_color = cielo.linear_to_srgb()
	for capa in _capas:
		var m: ShaderMaterial = capa.material_override
		for k in ["pincel", "largo", "fundir", "vibra", "relieve"]:
			m.set_shader_parameter(k, e[k])
		m.set_shader_parameter("nitidez", _nitidez())
		capa.visible = e.pincel > 0.0
	_mat_lienzo.set_shader_parameter("nitidez", _nitidez())
	_mat_lienzo.set_shader_parameter("aero", e.aero)
	_mat_aero.set_shader_parameter("nitidez", _nitidez())
	_mat_aero.set_shader_parameter("aero", e.aero)
	_mat_aero.set_shader_parameter("grano", e.grano)
	# Sin aerógrafo, el lienzo toma la pintura directamente.
	_aero.render_target_update_mode = SubViewport.UPDATE_ALWAYS if e.aero > 0.0 else SubViewport.UPDATE_DISABLED
	_mat_lienzo.set_shader_parameter("cuadro", (_aero if e.aero > 0.0 else _pintura).get_texture())
	for k in ["tramado", "niveles", "saturacion", "contraste", "tinte"]:
		_mat_lienzo.set_shader_parameter(k, e[k])
	_mat_lienzo.set_shader_parameter("tinte_color", _crudo(e.tinteColor))
	var paleta := PackedVector3Array()
	for c: String in e.colores:
		paleta.append(_crudo(c))
	paleta.resize(32)
	_mat_lienzo.set_shader_parameter("paleta", paleta)
	_mat_lienzo.set_shader_parameter("colores", mini(e.colores.size(), 32))


func _process(delta: float) -> void:
	_reloj += delta
	tiempo = floorf(_reloj * estilo.cuadros) / estilo.cuadros if estilo.cuadros > 0 else _reloj
	if seguir:
		foco = foco.lerp(seguir.global_position, 1.0 - exp(-3.0 * delta))
	metros = lerpf(metros, _metros_meta, 1.0 - exp(-10.0 * delta))
	if absf(metros - _metros_meta) < 0.01:
		metros = _metros_meta
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	# El tamaño del píxel es siempre entero; si el hueco es pequeño se ve menos mundo, no otro píxel.
	var escala := maxf(1.0, roundf(pantalla.y / estilo.alto))
	_medir(Vector2i(ceili(pantalla.x / escala) + 3, ceili(pantalla.y / escala) + 3))

	var inc := deg_to_rad(estilo.inclinacion)
	var giro := deg_to_rad(estilo.giro)
	# Desde 1080 líneas ya no hay píxel gordo: el lienzo es la ventana y se ven los metros justos.
	var lineas: float = estilo.alto if estilo.alto < 1080.0 else pantalla.y / escala
	var u: float = metros / lineas # metros por píxel
	var adelante := Vector3(-sin(giro) * cos(inc), -sin(inc), -cos(giro) * cos(inc))
	derecha = Vector3(cos(giro), 0, -sin(giro))
	var arriba := derecha.cross(adelante)
	# La cámara avanza de píxel en píxel y la fracción que falta se desplaza al ampliar.
	var centro := foco + Vector3.UP * 0.8
	var a := centro.dot(derecha) / u
	var b := centro.dot(arriba) / u
	var ra := a - roundf(a)
	var rb := b - roundf(b)
	if not estilo.estable:
		ra = 0.0
		rb = 0.0
	centro += -derecha * ra * u - arriba * rb * u
	for i in [0, 1, 3]:
		_camaras[i].size = _res.y * u
		_camaras[i].look_at_from_position(centro - adelante * 60.0, centro)
	_mat_linea.set_shader_parameter("ojo", centro - adelante * 60.0)
	_mat_linea.set_shader_parameter("derecha", derecha)
	_mat_linea.set_shader_parameter("arriba", arriba)
	_mat_linea.set_shader_parameter("metros", u)
	_reflejar(centro, adelante)

	var origen := Vector2(roundf(a), -roundf(b))
	var ancla := Vector2(fposmod(origen.x, 64), fposmod(origen.y, 64))
	_pasar_luces(adelante, ancla)
	_mat_lienzo.set_shader_parameter("resto", Vector2(ra, -rb))
	_mat_lienzo.set_shader_parameter("ancla", ancla)
	_mat_lienzo.set_shader_parameter("escala", escala)
	_mat_lienzo.set_shader_parameter("pantalla", pantalla)
	# El difuminado crece y mengua con el zoom: de cerca se tiene que ver la cara.
	var cerca: float = metros / estilo.zoom
	_mat_aero.set_shader_parameter("origen", origen)
	_mat_aero.set_shader_parameter("pm", 1.0 / u)
	_mat_aero.set_shader_parameter("difuso", estilo.difuso * cerca)
	_mat_aero.set_shader_parameter("estela", estilo.estela * cerca)
	_pintar(origen, u)


func _pintar(origen: Vector2, u: float) -> void:
	for i in _capas.size():
		var m: ShaderMaterial = _capas[i].material_override
		var ancho: float = estilo.trazo * PINCELADAS[i][0] / u
		var borde: float = ancho * estilo.largo
		var hueco := Vector2(_res) + Vector2.ONE * borde * 2.0
		var celda := maxf(ancho * sqrt(estilo.largo * 0.8 / PINCELADAS[i][1]), sqrt(hueco.x * hueco.y / (MAX_PINCELADAS * 0.97)))
		var cols := ceili(hueco.x / celda) + 1
		var filas := ceili(hueco.y / celda) + 1
		m.set_shader_parameter("origen", origen)
		m.set_shader_parameter("celda", celda)
		m.set_shader_parameter("ancho", ancho)
		m.set_shader_parameter("cols", float(cols))
		m.set_shader_parameter("base", ((origen - Vector2.ONE * borde) / celda).floor())
		_capas[i].multimesh.visible_instance_count = mini(cols * filas, MAX_PINCELADAS)


func _reflejar(centro: Vector3, adelante: Vector3) -> void:
	if not _agua:
		return
	var y := _agua.global_position.y
	var ojo := centro - adelante * 60.0
	var c := _camaras[2]
	c.size = _camaras[0].size
	c.look_at_from_position(Vector3(ojo.x, 2 * y - ojo.y, ojo.z), Vector3(centro.x, 2 * y - centro.y, centro.z))
	_mat_agua.set_shader_parameter("reflejo_mat", c.get_camera_projection() * Projection(c.global_transform.affine_inverse()))
	_mat_agua.set_shader_parameter("vista", c.size)
	_mat_agua.set_shader_parameter("derecha", derecha)


func _pasar_luces(adelante: Vector3, ancla: Vector2) -> void:
	var pos := PackedVector3Array()
	var col := PackedVector3Array()
	for f in _focos:
		# Las lámparas pueden parpadear: basta con cambiar su metadato "parpadeo".
		var k: float = f.get_meta("parpadeo", 1.0)
		f.light_energy = f.get_meta("fuerza") * estilo.lamparas * k / PI
		if pos.size() < 8 and f.is_visible_in_tree():
			var c := f.light_color.srgb_to_linear() * minf(1.5, estilo.lamparas) * k * float(f.get_meta("halo", 1.0))
			pos.append(f.global_position)
			col.append(Vector3(c.r, c.g, c.b))
	var n := pos.size()
	pos.resize(8)
	col.resize(8)
	for m: ShaderMaterial in _materiales.values() + [_mat_agua, _mat_linea]:
		m.set_shader_parameter("ancla", ancla)
		m.set_shader_parameter("t", tiempo * estilo.viento)
		m.set_shader_parameter("foco", foco)
		m.set_shader_parameter("mira", adelante)
		m.set_shader_parameter("luz_pos", pos)
		m.set_shader_parameter("luz_color", col)
		m.set_shader_parameter("luces", n)


func _medir(res: Vector2i) -> void:
	if res == _res:
		return
	_res = res
	for v: SubViewport in [_mundo, _datos, _normales, _reflejo, _linea, _pintura, _aero]:
		v.size = res
	_mat_lienzo.set_shader_parameter("res", Vector2(res))
	_mat_linea.set_shader_parameter("res", Vector2(res))
	_mat_aero.set_shader_parameter("res", Vector2(res))
	for capa in _capas:
		capa.material_override.set_shader_parameter("res", Vector2(res))
	(_pintura.get_node("Fondo") as MeshInstance3D).scale.x = float(res.x) / res.y


func _vista(mundo: World3D, padre: Node) -> SubViewport:
	var v := SubViewport.new()
	if mundo:
		v.world_3d = mundo
	else:
		v.own_world_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.mesh_lod_threshold = 0.0
	v.positional_shadow_atlas_size = 0
	padre.add_child(v)
	return v


func _camara(vista: SubViewport, capas: int, fondo: Color) -> Camera3D:
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.near = 1.0
	c.far = 190.0
	c.cull_mask = capas
	c.environment = Environment.new()
	c.environment.background_mode = Environment.BG_COLOR
	c.environment.background_color = fondo
	vista.add_child(c)
	return c


func _montar_lienzo() -> void:
	_mat_linea.shader = preload("res://nucleo/sombreadores/linea.gdshader")
	_mat_linea.set_shader_parameter("escena", _mundo.get_texture())
	_mat_linea.set_shader_parameter("tex_datos", _datos.get_texture())
	_mat_linea.set_shader_parameter("normales", _normales.get_texture())
	var trazo := ColorRect.new()
	trazo.material = _mat_linea
	trazo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_linea.add_child(trazo)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 2.0
	c.near = 0.01
	c.far = 2.0
	_pintura.add_child(c)
	var cuadro := QuadMesh.new()
	cuadro.size = Vector2(2, 2)
	var fondo := MeshInstance3D.new()
	fondo.name = "Fondo"
	fondo.mesh = cuadro
	fondo.position.z = -1.5
	var mf := ShaderMaterial.new()
	mf.shader = preload("res://nucleo/sombreadores/fondo.gdshader")
	mf.set_shader_parameter("escena", _linea.get_texture())
	fondo.material_override = mf
	_pintura.add_child(fondo)
	# El sombreador coloca cada pincelada; aquí basta con que ninguna esté encogida a cero.
	var identidad := PackedFloat32Array()
	identidad.resize(MAX_PINCELADAS * 12)
	for i in MAX_PINCELADAS:
		identidad[i * 12] = 1.0
		identidad[i * 12 + 5] = 1.0
		identidad[i * 12 + 10] = 1.0
	for i in PINCELADAS.size():
		var m := ShaderMaterial.new()
		m.shader = preload("res://nucleo/sombreadores/pincel.gdshader")
		m.set_shader_parameter("escena", _linea.get_texture())
		m.set_shader_parameter("datos", _datos.get_texture())
		m.set_shader_parameter("capa", i)
		m.set_shader_parameter("detalle_min", PINCELADAS[i][2])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cuadro
		mm.instance_count = MAX_PINCELADAS
		mm.buffer = identidad
		mm.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
		var nodo := MultiMeshInstance3D.new()
		nodo.multimesh = mm
		nodo.material_override = m
		_pintura.add_child(nodo)
		_capas.append(nodo)
	_mat_lienzo.shader = preload("res://nucleo/sombreadores/lienzo.gdshader")
	_mat_aero.shader = preload("res://nucleo/sombreadores/aerografo.gdshader")
	_mat_aero.set_shader_parameter("cuadro", _pintura.get_texture())
	_mat_aero.set_shader_parameter("datos", _datos.get_texture())
	var pulveriza := ColorRect.new()
	pulveriza.material = _mat_aero
	pulveriza.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aero.add_child(pulveriza)
	_mat_lienzo.set_shader_parameter("datos", _datos.get_texture())
	_mat_agua.set_shader_parameter("reflejo_tex", _reflejo.get_texture())
	var capa := CanvasLayer.new()
	capa.layer = -1 # los menús y diálogos irán por encima
	var lienzo := ColorRect.new()
	lienzo.material = _mat_lienzo
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(lienzo)
	add_child(capa)


func _material(destacado: bool, mece: float, brilla: bool) -> ShaderMaterial:
	var clave := [destacado, mece, brilla]
	if not _materiales.has(clave):
		var m := ShaderMaterial.new()
		m.shader = preload("res://nucleo/sombreadores/mundo.gdshader")
		m.set_shader_parameter("marca", float(destacado))
		m.set_shader_parameter("mece", mece)
		m.set_shader_parameter("brilla", float(brilla))
		_materiales[clave] = m
	return _materiales[clave]


func _nitidez() -> float:
	return estilo.nitidez if estilo.pincel > 0.0 or estilo.aero > 0.0 else 0.0


func _color(clave: String) -> Color:
	return Color(estilo[clave])


func _lineal(clave: String) -> Vector3:
	var c := _color(clave).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


func _crudo(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)
