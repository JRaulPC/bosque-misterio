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
## Una cámara de otro nodo con este bit en su cull_mask dibuja el mundo vivo en un recuadro, con la niebla de cierre medida desde `foco_recuadro`.
const CAM_RECUADRO := 1 << 16
const MUNDO := (1 << 16) - 1
const NEAR_PERSP := 0.05
## Grosor de cada capa de pinceladas, cuántas veces cubre el lienzo y a partir de qué detalle aparece.
const PINCELADAS := [[1.5, 3.0, 0.0], [0.85, 2.2, 0.07], [0.42, 2.4, 0.16], [0.2, 1.7, 0.0]]
const MAX_PINCELADAS := 60000

@export_file("*.json") var archivo_estilo := "res://estilos/fantasma-luna.json"
## A quién sigue la cámara.
@export var seguir: Node3D
## Punto que se mira si no se sigue a nadie.
@export var foco := Vector3(-1.5, 0, 3)
@export_group("Zoom")
## Lo más cerca: metros de alto que se ven.
@export_range(4.0, 60.0, 0.5) var metros_min := 4.0
## Lo más lejos: metros de alto que se ven.
@export_range(4.0, 60.0, 0.5) var metros_max := 18.0
## Con cuánto se empieza: metros de alto que se ven.
@export_range(4.0, 60.0, 0.5) var metros_inicio := 14.0
@export_group("Giro")
## Grados por segundo con Q y E o con el stick derecho.
@export_range(30.0, 360.0, 5.0) var giro_tecla := 130.0
## Grados por píxel al arrastrar con el botón derecho o el central.
@export_range(0.05, 1.0, 0.05) var giro_raton := 0.3

var estilo: Dictionary
## Valores que mandan sobre los del estilo sin cambiarlo (un interior apaga la niebla, por ejemplo). `aplicar()` los pone.
var ajustes := {}
var derecha := Vector3.RIGHT
## Tiempo a saltos, según los cuadros por segundo del estilo. Lo usan el viento y el agua; los personajes van fluidos.
var tiempo := 0.0
## Metros de alto que se ven ahora. Empieza en `metros_inicio`.
var metros := 0.0

## Quién manda en la cámara (o null). Con mando, `foco` y `metros` se usan tal cual.
var mando_de: Object
## Grados que se suman al giro y a la inclinación del estilo. Sin mando tomado, `giro_extra` va hacia lo que haya girado quien juega.
var giro_extra := 0.0
var inclinacion_extra := 0.0
## Con perspectiva, las cámaras miran desde `ojo` (transformación global, mira por -Z) con `campo` grados de fov vertical.
var perspectiva := false
var ojo := Transform3D()
var campo := 60.0
## En perspectiva, cuánto del difuminado y de la estela del estilo se aplica (1 = lo mismo que en isométrica).
## A la altura de los ojos todo está cerca y el mismo radio lo borraría; con menos se leen flores, casas y personajes.
var difuso_perspectiva := 0.35
## Punto desde el que cierra la niebla en las cámaras con CAM_RECUADRO.
var foco_recuadro := Vector3.ZERO

var _metros_meta := 0.0
var _metros_jugador := 0.0
## Lo que ha girado la cámara quien juega, en grados.
var _giro_meta := 0.0
var _foco_antes := Vector3.ZERO
var _soltando := false
var _escala := 1.0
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
var _con_huesos: Array[MeshInstance3D] = []
var _res := Vector2i.ZERO


func _ready() -> void:
	add_to_group("pintor")
	estilo = Estilo.leer(archivo_estilo)
	encuadrar(metros_inicio)
	if seguir:
		foco = _punto_seguido()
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
	_metros_meta = clampf(_metros_meta / (antes / estilo.zoom), metros_min, metros_max)
	_metros_jugador = clampf(_metros_jugador / (antes / estilo.zoom), metros_min, metros_max)
	aplicar()


## Acerca (más de 1) o aleja (menos de 1), sin pasar de los límites. Con mando tomado no hace nada.
func acercar(factor: float) -> void:
	if _manda():
		return
	_metros_meta = clampf(_metros_meta / factor, metros_min, metros_max)


## Pone el zoom al momento, dentro de los límites.
func encuadrar(m: float) -> void:
	metros = clampf(m, metros_min, metros_max)
	_metros_meta = metros


## Gira la cámara alrededor de lo que mira, en grados. Con mando tomado no hace nada.
func girar(grados: float) -> void:
	if not _manda():
		_giro_meta += grados


## Cuánto ha girado la cámara quien juega.
func giro_jugador() -> float:
	return _giro_meta


## Pone el giro al momento (al cambiar de escena, para conservarlo).
func poner_giro(grados: float) -> void:
	_giro_meta = wrapf(grados, -180.0, 180.0)
	giro_extra = _giro_meta


## Toma el mando de la cámara. Falso si ya manda otro que sigue vivo.
func tomar(quien: Object) -> bool:
	if _manda() and mando_de != quien:
		return false
	if mando_de != quien:
		mando_de = quien
		_metros_jugador = _metros_meta
		# Sin vueltas enteras de más: la cutscene gira por el camino corto.
		var vueltas := roundf(_giro_meta / 360.0) * 360.0
		_giro_meta -= vueltas
		giro_extra -= vueltas
		if not _soltando:
			_foco_antes = foco
		_soltando = false
	return true


## Devuelve el mando. Foco, metros, giro e inclinación vuelven suavemente a lo normal.
func soltar(quien: Object) -> void:
	if mando_de == null or mando_de != quien:
		return
	_liberar()


func _liberar() -> void:
	mando_de = null
	perspectiva = false
	_metros_meta = _metros_jugador
	_soltando = true


## Hay mando y quien lo tiene sigue vivo. Si se liberó la instancia, el mando se suelta solo.
func _manda() -> bool:
	if mando_de != null and not is_instance_valid(mando_de):
		_liberar()
	return mando_de != null


## Zoom: rueda, panel táctil (dos dedos arriba y abajo, o pellizco), teclas + y −, y botones superiores del mando.
## Giro: arrastrar con el botón derecho o el central, o dos dedos de lado en el panel táctil (Q, E y el stick, en `_girar_con_teclas`).
func _unhandled_input(evento: InputEvent) -> void:
	if _manda():
		return
	if evento is InputEventMagnifyGesture:
		acercar(maxf(evento.factor, 0.1))
	elif evento is InputEventPanGesture:
		# Manda la dirección dominante: al hacer zoom no se gira sin querer, ni al revés.
		if absf(evento.delta.x) > absf(evento.delta.y):
			girar(evento.delta.x * 2.0)
		else:
			acercar(exp(-evento.delta.y * 0.04))
	elif evento is InputEventMouseMotion:
		if evento.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			girar(-evento.relative.x * giro_raton)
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


func _girar_con_teclas(delta: float) -> void:
	var v := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var stick := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(stick) > 0.2:
		v += signf(stick) * inverse_lerp(0.2, 1.0, absf(stick))
	if v != 0.0:
		_giro_meta += clampf(v, -1.0, 1.0) * giro_tecla * delta


## El punto que sigue la cámara: donde se ve al personaje, que entre dos pasos de física no es donde está su cuerpo.
func _punto_seguido() -> Vector3:
	return (seguir as Caminante).punto_visto() if seguir is Caminante else seguir.global_position


## Pone los materiales del mundo a un nodo y a todo lo que cuelga de él.
func vestir(nodo: Node) -> void:
	var destacado := false
	var padre := nodo.get_parent()
	while padre:
		destacado = destacado or padre.is_in_group("destacado")
		padre = padre.get_parent()
	_vestir(nodo, destacado, 0.0)
	aplicar()


## Enciende o apaga una pieza de «brillo» (la que emite su propio color) ya vestida, sin tocar el resto de su material.
func brillo(malla: MeshInstance3D, brilla: bool) -> void:
	var m := malla.material_override as ShaderMaterial
	if m == null:
		return
	var nuevo := not _materiales.has([m.get_shader_parameter("marca") > 0.5, m.get_shader_parameter("mece"), brilla, m.get_shader_parameter("es_suelo") > 0.5])
	malla.material_override = _material(m.get_shader_parameter("marca") > 0.5, m.get_shader_parameter("mece"), brilla, m.get_shader_parameter("es_suelo") > 0.5)
	if nuevo:
		aplicar() # el material nuevo aún no tiene la niebla ni el estilo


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
		if original != null and original.resource_name == "cristal":
			nodo.material_override = _material_cristal()
			nodo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			nodo.material_override = _material(destacado, mece, original != null and original.resource_name == "brillo", nodo is Terreno)
		if nodo.skin and nodo.mesh is ArrayMesh and not nodo in _con_huesos:
			_con_huesos.append(nodo)
			nodo.tree_exiting.connect(_con_huesos.erase.bind(nodo), CONNECT_ONE_SHOT)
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
	var e := estilo.merged(ajustes, true)
	var a := deg_to_rad(e.luzGiro)
	_sol.look_at_from_position(Vector3(sin(a) * 34, 40, cos(a) * 34), Vector3.ZERO)
	_sol.light_color = _color("luzColor")
	_sol.light_energy = e.luzFuerza / PI
	for m: ShaderMaterial in _materiales.values() + [_mat_agua, _mat_linea]:
		m.set_shader_parameter("niebla_color", _lineal("nieblaColor"))
		m.set_shader_parameter("niebla_altura", e.nieblaAltura)
		m.set_shader_parameter("nitidez", _nitidez())
		m.set_shader_parameter("textura_mundo", e.textura)
		for k in ["niebla", "cierre", "capas", "halo", "viento", "pasos", "reflejo", "ondas"]:
			m.set_shader_parameter(k, e[k])
		m.set_shader_parameter("ambiente_color", _lineal("ambienteColor"))
		m.set_shader_parameter("ambiente", e.ambienteFuerza)
	if e.textura > 0.0:
		for nodo in _con_huesos:
			_guardar_reposo(nodo)
	_mat_agua.set_shader_parameter("agua_color", _lineal("aguaColor"))
	_mat_agua.set_shader_parameter("destello", _lineal("luzColor") * minf(1.0, e.luzFuerza / 3.0))
	_mat_linea.set_shader_parameter("contorno", e.contorno)
	_mat_linea.set_shader_parameter("arista", e.arista)
	# Las normales solo hacen falta para trazar.
	_normales.render_target_update_mode = SubViewport.UPDATE_ALWAYS if e.contorno + e.arista > 0.0 else SubViewport.UPDATE_DISABLED
	# Los datos (qué es nítido y a qué distancia), solo para trazar, las pinceladas y el aerógrafo.
	_datos.render_target_update_mode = SubViewport.UPDATE_ALWAYS if e.pincel > 0.0 or e.aero > 0.0 or e.contorno + e.arista > 0.0 else SubViewport.UPDATE_DISABLED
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


## Adelante, derecha y arriba de la cámara ortográfica, con el giro y la inclinación del estilo más los extra.
func _iso() -> Array[Vector3]:
	var inc := deg_to_rad(estilo.inclinacion + inclinacion_extra)
	var giro := deg_to_rad(estilo.giro + giro_extra)
	var adelante := Vector3(-sin(giro) * cos(inc), -sin(inc), -cos(giro) * cos(inc))
	var der := Vector3(cos(giro), 0, -sin(giro))
	return [adelante, der, der.cross(adelante)]


## Transformación de la cámara ortográfica con el foco, el giro y la inclinación de ahora. Sirve para enlazar vistas.
func vista_iso() -> Transform3D:
	var e := _iso()
	return Transform3D(Basis(e[1], e[2], -e[0]), foco + Vector3.UP * 0.8 - e[0] * 60.0)


## Dónde cae un punto del mundo en la ventana, con la misma cámara que dibuja el Pintor.
func proyectar(p: Vector3) -> Vector2:
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	if perspectiva:
		var l := ojo.orthonormalized().affine_inverse() * p
		var f := _res.y * 0.5 / tan(deg_to_rad(campo) * 0.5) * _escala
		var z := maxf(-l.z, 0.001)
		return pantalla / 2.0 + Vector2(l.x, -l.y) / z * f
	var e := _iso()
	var d := p - (foco + Vector3.UP * 0.8)
	var px := pantalla.y / metros # píxeles por metro
	return pantalla / 2.0 + Vector2(d.dot(derecha), -d.dot(e[2])) * px


## Falso si el punto queda detrás de la cámara (solo en perspectiva).
func delante(p: Vector3) -> bool:
	return not perspectiva or (ojo.orthonormalized().affine_inverse() * p).z < -NEAR_PERSP


## El Pintor que dibuja el mismo viewport que `nodo`, no el primero del árbol.
static func de(nodo: Node) -> Pintor:
	return Vista.primero(nodo, "pintor") as Pintor


func _process(delta: float) -> void:
	_reloj += delta
	tiempo = floorf(_reloj * estilo.cuadros) / estilo.cuadros if estilo.cuadros > 0 else _reloj
	if not _manda():
		_girar_con_teclas(delta)
		if seguir:
			foco = foco.lerp(_punto_seguido(), 1.0 - exp(-4.0 * delta))
		elif _soltando:
			foco = foco.lerp(_foco_antes, 1.0 - exp(-3.0 * delta))
		if _soltando:
			var k := 1.0 - exp(-4.0 * delta)
			giro_extra = lerpf(giro_extra, _giro_meta, k)
			inclinacion_extra = lerpf(inclinacion_extra, 0.0, k)
			if absf(giro_extra - _giro_meta) < 0.01 and absf(inclinacion_extra) < 0.01 and absf(metros - _metros_meta) < 0.01 \
					and (seguir != null or foco.distance_to(_foco_antes) < 0.01):
				giro_extra = _giro_meta
				inclinacion_extra = 0.0
				_soltando = false
		else:
			giro_extra = lerpf(giro_extra, _giro_meta, 1.0 - exp(-14.0 * delta))
		metros = lerpf(metros, _metros_meta, 1.0 - exp(-10.0 * delta))
		if absf(metros - _metros_meta) < 0.01:
			metros = _metros_meta
	var pantalla := Vector2(get_viewport().get_visible_rect().size)
	# El tamaño del píxel es siempre entero; si el hueco es pequeño se ve menos mundo, no otro píxel.
	var escala := maxf(1.0, roundf(pantalla.y / estilo.alto))
	_escala = escala
	_medir(Vector2i(ceili(pantalla.x / escala) + 3, ceili(pantalla.y / escala) + 3))

	# Desde 1080 líneas ya no hay píxel gordo: el lienzo es la ventana y se ven los metros justos.
	var lineas: float = estilo.alto if estilo.alto < 1080.0 else pantalla.y / escala
	if perspectiva:
		_procesar_perspectiva(lineas)
	else:
		_procesar_iso(escala, lineas, pantalla)
	_mat_lienzo.set_shader_parameter("escala", escala)
	_mat_lienzo.set_shader_parameter("pantalla", pantalla)


func _procesar_iso(escala: float, lineas: float, pantalla: Vector2) -> void:
	var u: float = metros / lineas # metros por píxel
	var e := _iso()
	var adelante := e[0]
	derecha = e[1]
	var arriba := e[2]
	_poner_camaras(false)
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
	_reflejar(centro - adelante * 60.0, centro, adelante)

	var origen := Vector2(roundf(a), -roundf(b))
	var ancla := Vector2(fposmod(origen.x, 64), fposmod(origen.y, 64))
	_pasar_luces(adelante, ancla, foco, centro - adelante * 60.0, 0.0)
	_mat_lienzo.set_shader_parameter("resto", Vector2(ra, -rb))
	_mat_lienzo.set_shader_parameter("ancla", ancla)
	# El difuminado crece y mengua con el zoom: de cerca se tiene que ver la cara.
	var cerca: float = metros / estilo.zoom
	_mat_aero.set_shader_parameter("origen", origen)
	_mat_aero.set_shader_parameter("pm", 1.0 / u)
	_mat_aero.set_shader_parameter("difuso", estilo.difuso * cerca)
	_mat_aero.set_shader_parameter("estela", estilo.estela * cerca)
	_pintar(origen, u)


## En perspectiva no hay zoom ni ajuste a píxel: el grano, el difuminado y las pinceladas miden los metros por píxel del
## zoom del estilo (como en ortográfica sin acercar) y viajan con los giros de la cámara, para que no bailen.
func _procesar_perspectiva(lineas: float) -> void:
	var cuerpo := ojo.orthonormalized()
	var adelante := -cuerpo.basis.z
	var lado := Vector3(cuerpo.basis.x.x, 0, cuerpo.basis.x.z)
	derecha = lado.normalized() if lado.length() > 0.001 else Vector3(adelante.z, 0, -adelante.x).normalized()
	var arriba := cuerpo.basis.y
	_poner_camaras(true)
	var tan_y := tan(deg_to_rad(campo) * 0.5)
	var angular := 2.0 * tan_y / _res.y # radianes por píxel
	var u: float = estilo.zoom / lineas # metros por píxel
	var f := 1.0 / angular
	for c in _camaras:
		c.global_transform = cuerpo
	_mat_linea.set_shader_parameter("ojo", cuerpo.origin)
	_mat_linea.set_shader_parameter("derecha", cuerpo.basis.x)
	_mat_linea.set_shader_parameter("arriba", arriba)
	_mat_linea.set_shader_parameter("metros", angular)
	_reflejar_perspectiva(cuerpo, adelante)

	var giro := atan2(-adelante.x, -adelante.z)
	var cabeceo := asin(clampf(adelante.y, -1.0, 1.0))
	var origen := Vector2(
		roundf(-giro * f + cuerpo.origin.dot(derecha) / u),
		roundf(-cabeceo * f - cuerpo.origin.y / u))
	var ancla := Vector2(fposmod(origen.x, 64), fposmod(origen.y, 64))
	_pasar_luces(adelante, ancla, cuerpo.origin, cuerpo.origin, tan_y)
	_mat_lienzo.set_shader_parameter("resto", Vector2.ZERO)
	_mat_lienzo.set_shader_parameter("ancla", ancla)
	_mat_aero.set_shader_parameter("origen", origen)
	_mat_aero.set_shader_parameter("pm", 1.0 / u)
	_mat_aero.set_shader_parameter("difuso", estilo.difuso * difuso_perspectiva)
	_mat_aero.set_shader_parameter("estela", estilo.estela * difuso_perspectiva)
	_pintar(origen, u)


## Pone las cámaras en ortográfica o en perspectiva. Solo toca lo que cambia.
func _poner_camaras(persp: bool) -> void:
	var proy := Camera3D.PROJECTION_PERSPECTIVE if persp else Camera3D.PROJECTION_ORTHOGONAL
	for c in _camaras:
		if c.projection != proy:
			c.projection = proy
		c.near = NEAR_PERSP if persp else 1.0
		if persp:
			c.fov = campo
	_sol.directional_shadow_max_distance = 70.0 if persp else 150.0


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


func _reflejar(desde: Vector3, centro: Vector3, adelante: Vector3) -> void:
	if not _agua:
		return
	var y := _agua.global_position.y
	var c := _camaras[2]
	c.size = _camaras[0].size
	c.look_at_from_position(Vector3(desde.x, 2 * y - desde.y, desde.z), Vector3(centro.x, 2 * y - centro.y, centro.z))
	_mat_agua.set_shader_parameter("reflejo_mat", c.get_camera_projection() * Projection(c.global_transform.affine_inverse()))
	_mat_agua.set_shader_parameter("vista", c.size)
	_mat_agua.set_shader_parameter("derecha", derecha)


## La cámara espejada respecto al agua: la base se refleja y se da la vuelta a la vertical, como hace look_at en ortográfica.
func _reflejar_perspectiva(cuerpo: Transform3D, _adelante: Vector3) -> void:
	if not _agua:
		return
	var y := _agua.global_position.y
	var c := _camaras[2]
	var espejo := Vector3(1, -1, 1)
	var b := cuerpo.basis
	c.global_transform = Transform3D(Basis(b.x * espejo, -(b.y * espejo), b.z * espejo), Vector3(cuerpo.origin.x, 2 * y - cuerpo.origin.y, cuerpo.origin.z))
	_mat_agua.set_shader_parameter("reflejo_mat", c.get_camera_projection() * Projection(c.global_transform.affine_inverse()))
	_mat_agua.set_shader_parameter("derecha", derecha)


func _pasar_luces(adelante: Vector3, ancla: Vector2, centro_niebla: Vector3, ojo_mundo: Vector3, tan_y: float) -> void:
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
	_mat_agua.set_shader_parameter("tan_y", tan_y)
	for m: ShaderMaterial in _materiales.values() + [_mat_agua, _mat_linea]:
		m.set_shader_parameter("ancla", ancla)
		m.set_shader_parameter("t", tiempo * estilo.viento)
		m.set_shader_parameter("foco", centro_niebla)
		m.set_shader_parameter("foco_recuadro", foco_recuadro)
		m.set_shader_parameter("mira", adelante)
		m.set_shader_parameter("perspectiva", float(tan_y > 0.0))
		m.set_shader_parameter("cam_pos", ojo_mundo)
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


## Guarda en CUSTOM0 dónde está cada punto sin animar, para que las texturas viajen con el cuerpo.
func _guardar_reposo(nodo: MeshInstance3D) -> void:
	var vieja := nodo.mesh as ArrayMesh
	if vieja.has_meta("reposo") or vieja.get_blend_shape_count() > 0:
		return
	var nueva := ArrayMesh.new()
	for s in vieja.get_surface_count():
		var datos := vieja.surface_get_arrays(s)
		var reposo := PackedFloat32Array()
		for v: Vector3 in datos[Mesh.ARRAY_VERTEX]:
			reposo.append_array([v.x, v.y, v.z, 2.0])
		datos[Mesh.ARRAY_CUSTOM0] = reposo
		var formato := vieja.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		formato |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		nueva.add_surface_from_arrays(vieja.surface_get_primitive_type(s), datos, [], {}, formato)
		nueva.surface_set_material(s, vieja.surface_get_material(s))
	nueva.set_meta("reposo", true)
	nodo.mesh = nueva


func _material(destacado: bool, mece: float, brilla: bool, suelo := false) -> ShaderMaterial:
	var clave := [destacado, mece, brilla, suelo]
	if not _materiales.has(clave):
		var m := ShaderMaterial.new()
		m.shader = preload("res://nucleo/sombreadores/mundo.gdshader")
		m.set_shader_parameter("marca", float(destacado))
		m.set_shader_parameter("mece", mece)
		m.set_shader_parameter("brilla", float(brilla))
		m.set_shader_parameter("es_suelo", float(suelo))
		m.set_shader_parameter("mugre", preload("res://nucleo/texturas/mugre.png"))
		_materiales[clave] = m
	return _materiales[clave]


## El cristal de los modelos (material «cristal»): se ve la escena detrás y no entra en datos ni normales.
func _material_cristal() -> ShaderMaterial:
	if not _materiales.has("cristal"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://nucleo/sombreadores/cristal.gdshader")
		_materiales["cristal"] = m
	return _materiales["cristal"]


func _nitidez() -> float:
	return estilo.nitidez if estilo.pincel > 0.0 or estilo.aero > 0.0 else 0.0


func _color(clave: String) -> Color:
	return Color(ajustes.get(clave, estilo[clave]))


func _lineal(clave: String) -> Vector3:
	var c := _color(clave).srgb_to_linear()
	return Vector3(c.r, c.g, c.b)


func _crudo(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)
