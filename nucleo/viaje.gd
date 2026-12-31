class_name Viaje
extends RefCounted
## Cambia de escena con un fundido a negro: de una casa a su interior, y de vuelta por la misma puerta.
##
## Es estática y sin autoload, como `Memoria`. Al entrar guarda en la memoria por qué puerta (`viaje/salida`: escena, casa,
## sitio y giro) y en `Memoria.sitio` dónde está ahora el personaje, así que salir (y reanudar tras cargar una partida)
## funciona aunque varias casas compartan interior. El estilo y el personaje que se eligieron en el probador, y la
## primera persona, pasan a la escena nueva. Sin doble pulsación: mientras se viaja, no se acepta otro viaje.

## Las estáticas no pueden emitir señales: las emite este objeto.
class Avisos extends RefCounted:
	## Acaba un viaje o una transición (`bien` falso si no se pudo hacer).
	signal terminado(bien: bool)

const SALIDA := "viaje/salida"
const FUNDIDO := 0.25
const CAPA := 100

static var avisos: Avisos = Avisos.new()

static var _viajando := false
static var _capa: CanvasLayer
static var _velo: ColorRect


## Hay un viaje o una transición en marcha.
static func viajando() -> bool:
	return _viajando


## Entra en el interior de una casa. Falso, sin tocar nada, si ya se viaja, manda una cutscene, falta la escena o no hay quién entre.
static func entrar(casa: Casa) -> bool:
	if _viajando or not casa.is_inside_tree() or casa.interior == "" or not ResourceLoader.exists(casa.interior):
		return false
	var arbol := casa.get_tree()
	var pintor := _pintor(arbol)
	if not pintor or not _libre_camara(pintor):
		return false
	var puerta: Dictionary = casa.plano.puertas[0]
	var fuera := casa.to_global(puerta.pie + Vector3(0, 0, 1.0))
	# Claves entre comillas: Memoria solo guarda diccionarios con claves de texto, y `{a = 1}` las crea StringName.
	var salida := {
		"escena": arbol.current_scene.scene_file_path,
		"casa": String(arbol.current_scene.get_path_to(casa)),
		"x": fuera.x, "y": fuera.y, "z": fuera.z,
		"giro": atan2(casa.global_basis.z.x, casa.global_basis.z.z),
	}
	var dentro := func(escena: Node, c: Caminante) -> void:
		Memoria.poner(SALIDA, salida)
		var i := escena as Interior
		var e: Dictionary = i.entrada() if i else {posicion = c.global_position, giro = 0.0}
		_poner(c, e.posicion + Vector3(0, 0.05, 0), e.giro)
		if i:
			i.desatascar(c)
		_anotar(escena.scene_file_path, c)
	_viajar(arbol, casa.interior, dentro)
	return true


## Sale de un interior por la puerta por la que se entró. Sin ella en la memoria, a la escena `exterior` del interior.
static func salir(interior: Interior) -> bool:
	if _viajando or not interior.is_inside_tree():
		return false
	var arbol := interior.get_tree()
	var pintor := _pintor(arbol)
	if not pintor or not _libre_camara(pintor):
		return false
	var s: Variant = Memoria.leer(SALIDA)
	var ruta := ""
	if s is Dictionary and s.get("escena") is String:
		ruta = s.escena
	elif interior.exterior != "":
		s = null
		ruta = interior.exterior
	if ruta == "" or not ResourceLoader.exists(ruta):
		return false
	var fuera := func(escena: Node, c: Caminante) -> void:
		if s is Dictionary:
			_poner_fuera(escena, c, s)
		_anotar(escena.scene_file_path, c)
	_viajar(arbol, ruta, fuera)
	return true


## Vuelve a donde dice `Memoria.sitio` (tras cargar una partida): la escena y el punto donde se estaba.
static func reanudar(arbol: SceneTree) -> bool:
	var s := Memoria.sitio
	if _viajando or not s.get("escena") is String or not ResourceLoader.exists(s.escena):
		return false
	var pintor := _pintor(arbol)
	if pintor and not _libre_camara(pintor):
		return false
	var alli := func(escena: Node, c: Caminante) -> void:
		_poner(c, Vector3(s.get("x", 0.0), s.get("y", 0.0), s.get("z", 0.0)), s.get("giro", 0.0))
		var i := escena as Interior
		if i:
			i.desatascar(c)
			i.mostrar_piso(i.piso_en(s.get("y", 0.0)))
		_anotar(escena.scene_file_path, c)
	_viajar(arbol, s.escena, alli)
	return true


## Fundido a negro, `accion`, y fundido de vuelta, con el personaje quieto. Para cambiar de piso. Falso si ya se viaja.
static func transicion(arbol: SceneTree, caminante: Caminante, accion: Callable) -> bool:
	if _viajando:
		return false
	_viajando = true
	if caminante:
		caminante.parar()
		caminante.bloqueado = true
	await _fundir(arbol, 1.0, FUNDIDO * 0.7)
	if accion.is_valid():
		accion.call()
	await arbol.process_frame
	if is_instance_valid(caminante):
		caminante.bloqueado = false
	await _fundir(arbol, 0.0, FUNDIDO * 0.7)
	_viajando = false
	avisos.terminado.emit(true)
	return true


## `colocar(escena, caminante)` pone al personaje de la escena nueva. Todo lo demás, también el estilo, el personaje y la primera persona, se encarga aquí.
static func _viajar(arbol: SceneTree, ruta: String, colocar: Callable) -> void:
	_viajando = true
	var pintor := _pintor(arbol)
	var quien: Caminante = pintor.seguir as Caminante if pintor else null
	var estado := {}
	if pintor:
		estado.estilo = pintor.archivo_estilo
		estado.primera = pintor.mando_de is PrimeraPersona
		estado.giro = pintor.giro_jugador()
	if quien:
		estado.modelo = quien.modelo.scene_file_path
		quien.parar()
		quien.bloqueado = true
	await _fundir(arbol, 1.0, FUNDIDO)
	var antes := arbol.current_scene
	var error := arbol.change_scene_to_file(ruta)
	var bien := error == OK
	if bien:
		# La escena vieja se va y la nueva entra al final del cuadro.
		for i in 30:
			await arbol.process_frame
			if arbol.current_scene != null and arbol.current_scene != antes and arbol.current_scene.is_node_ready():
				break
		bien = arbol.current_scene != null and arbol.current_scene != antes
	if bien:
		var escena := arbol.current_scene
		var nuevo := _pintor(arbol)
		var c: Caminante = nuevo.seguir as Caminante if nuevo else null
		if c:
			_restaurar(nuevo, c, estado)
			colocar.call(escena, c)
			nuevo.foco = c.global_position
		else:
			bien = false
			push_warning("Viaje: %s no tiene Pintor ni Caminante" % ruta)
	else:
		push_warning("Viaje: no se pudo abrir %s" % ruta)
		if is_instance_valid(quien):
			quien.bloqueado = false
	for i in 3:
		await arbol.process_frame
	await _fundir(arbol, 0.0, FUNDIDO)
	_viajando = false
	if bien and estado.get("primera", false):
		var p := arbol.current_scene.find_children("*", "PrimeraPersona", true, false)
		if not p.is_empty():
			(p[0] as PrimeraPersona).entrar()
	avisos.terminado.emit(bien)


## Vuelve a poner el estilo y el personaje que se había elegido, si cambiaron.
static func _restaurar(pintor: Pintor, c: Caminante, estado: Dictionary) -> void:
	var estilo: String = estado.get("estilo", "")
	if estilo != "" and estilo != pintor.archivo_estilo and FileAccess.file_exists(estilo):
		pintor.cargar(estilo)
	pintor.poner_giro(estado.get("giro", 0.0)) # la cámara sigue girada como estaba
	var modelo: String = estado.get("modelo", "")
	if modelo != "" and modelo != c.modelo.scene_file_path and ResourceLoader.exists(modelo):
		c.cambiar_modelo((load(modelo) as PackedScene).instantiate())
	# El probador de la escena nueva tiene que saber qué se ha elegido.
	for n in c.get_tree().current_scene.find_children("*", "Probador", true, false):
		n.set("_personaje", c.modelo.scene_file_path)
		n.call("_mostrar")


static func _poner(c: Caminante, p: Vector3, giro: float) -> void:
	c.global_position = p
	c.velocity = Vector3.ZERO
	c.modelo.rotation.y = giro


static func _poner_fuera(escena: Node, c: Caminante, s: Dictionary) -> void:
	var casa := escena.get_node_or_null(NodePath(s.get("casa", ""))) as Casa
	var p := Vector3(s.get("x", 0.0), s.get("y", 0.0), s.get("z", 0.0))
	var giro: float = s.get("giro", 0.0)
	if casa:
		p = casa.to_global(casa.plano.puertas[0].pie + Vector3(0, 0, 1.0))
		giro = atan2(casa.global_basis.z.x, casa.global_basis.z.z)
	var t := Vista.primero(c, "terreno") as Terreno
	if t and t.mapa:
		p.y = t.mapa.altura(p.x, p.z) + 0.05
	_poner(c, p, giro)


## Apunta en `Memoria.sitio` dónde está el personaje ahora mismo, antes de guardar. Falso si en esta escena no hay a quién apuntar.
static func anotar_sitio(arbol: SceneTree) -> bool:
	var pintor := _pintor(arbol)
	var c: Caminante = pintor.seguir as Caminante if pintor else null
	if c == null or arbol.current_scene == null or arbol.current_scene.scene_file_path == "":
		return false
	_anotar(arbol.current_scene.scene_file_path, c)
	return true


## Apunta dónde está ahora el personaje, para guardarlo con la partida.
static func _anotar(escena: String, c: Caminante) -> void:
	var p := c.global_position
	Memoria.sitio = {"escena": escena, "x": p.x, "y": p.y, "z": p.z, "giro": c.modelo.rotation.y}


static func _pintor(arbol: SceneTree) -> Pintor:
	return arbol.get_first_node_in_group("pintor") as Pintor


## Una cutscene u otra cosa que mande en la cámara impide viajar; la primera persona no.
static func _libre_camara(pintor: Pintor) -> bool:
	return pintor.mando_de == null or not is_instance_valid(pintor.mando_de) or pintor.mando_de is PrimeraPersona


# --- Velo

static func _fundir(arbol: SceneTree, alfa: float, tiempo: float) -> void:
	if not is_instance_valid(_capa):
		_capa = CanvasLayer.new()
		_capa.layer = CAPA
		_capa.name = "VeloDeViaje"
		_velo = ColorRect.new()
		_velo.color = Color.BLACK
		_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
		_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_velo.modulate.a = 0.0
		_capa.add_child(_velo)
		arbol.root.add_child.call_deferred(_capa)
		await arbol.process_frame
	_velo.mouse_filter = Control.MOUSE_FILTER_STOP if alfa > 0.0 else Control.MOUSE_FILTER_IGNORE
	var tween := arbol.create_tween()
	tween.tween_property(_velo, "modulate:a", alfa, tiempo)
	await tween.finished
