@tool
class_name Sembrado
extends Node3D
## Reparte muchas copias de uno o varios modelos por una zona, siempre igual para la misma semilla.
## La zona la dice la capa de plantas del mapa. Deja libre lo que esté en el grupo "solido".

enum Zona { BOSQUE, CLARO, ORILLA, AGUA }
## Metros de lado de cada parcela. Las copias van en una malla por parcela, para no dibujar las que no se ven.
const PARCELA := 40.0

@export var modelos: Array[PackedScene]
@export var cantidad := 50
@export var zona := Zona.BOSQUE
## Distancia mínima y máxima al centro. No cuenta en ORILLA ni en AGUA.
@export var entre := Vector2(8, 40)
@export var escala := Vector2(0.8, 1.3)
## Metros libres alrededor de cada copia.
@export var separacion := 0.0
@export var hundir := 0.1
## Cuánto lo mueve el viento.
@export_range(0, 0.2) var mece := 0.02
## Los troncos cortan el paso.
@export var choca := false
@export var semilla := 1
## Dónde ha quedado cada copia: x, z, giro y escala, seguidos.
@export_storage var puestos := PackedFloat32Array()
@export_tool_button("Volver a sembrar") var rehacer := sembrar


func _ready() -> void:
	set_meta("mece", mece)
	add_to_group("sembrado")
	if puestos.is_empty():
		sembrar()
	else:
		plantar()


## Busca sitio para cada copia y lo guarda en la escena.
func sembrar() -> void:
	var suelo: Terreno = get_tree().get_first_node_in_group("terreno")
	if not suelo or not suelo.mapa or modelos.is_empty():
		return
	var ocupado: Array[Vector3] = []
	for s: Node3D in get_tree().get_nodes_in_group("solido") + get_tree().get_nodes_in_group("casa"):
		ocupado.append(Vector3(s.global_position.x, s.global_position.z, s.get_meta("radio", 4.6 if s is Casa else 2.9)))
	var vecinos: Array[Vector2] = []
	for s: Sembrado in get_tree().get_nodes_in_group("sembrado"):
		if s != self and s.separacion > 0.0:
			vecinos.append_array(s.sitios())
	puestos = buscar(suelo.mapa, ocupado, vecinos)
	plantar()


## Sitios para las copias, como en `puestos`. `ocupado` son círculos (x, z, radio) y `vecinos`, otros troncos.
func buscar(mapa: Mapa, ocupado: Array[Vector3], vecinos: Array[Vector2]) -> PackedFloat32Array:
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var lista := casillas(mapa)
	var cerca := vecinos.duplicate()
	var corros: Array[Vector2] = []
	var sitio := PackedFloat32Array()
	if lista.is_empty():
		return sitio
	if zona == Zona.AGUA:
		for i in maxi(5, floori(lista.size() / 25.0)):
			corros.append(_dentro(mapa, lista, azar))
	for intento in cantidad * 30:
		if sitio.size() >= cantidad * 4:
			break
		var p := _dentro(mapa, lista, azar)
		if zona == Zona.AGUA: # en corros
			p = corros[azar.randi() % corros.size()] + Vector2.from_angle(azar.randf() * TAU) * sqrt(azar.randf()) * 2.6
		if not _libre(p, mapa, ocupado) or (separacion > 0.0 and cerca.any(func(v: Vector2) -> bool: return v.distance_to(p) < separacion)):
			continue
		cerca.append(p)
		sitio.append_array([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(azar.randf() * TAU, 0.001), snappedf(azar.randf_range(escala.x, escala.y), 0.001)])
	return sitio


## Pone las copias en los sitios guardados, apoyadas en el suelo.
func plantar() -> void:
	for h in get_children(true):
		if h.has_meta("sembrado"):
			remove_child(h)
			h.queue_free()
	var suelo: Terreno = get_tree().get_first_node_in_group("terreno")
	if not suelo or not suelo.mapa or modelos.is_empty():
		return
	var por: Array = modelos.map(func(_m: PackedScene) -> Array: return [])
	for i in floori(puestos.size() / 4.0):
		var x := puestos[i * 4]
		var z := puestos[i * 4 + 1]
		var y := suelo.mapa.nivel_agua + 0.03 if zona == Zona.AGUA else suelo.mapa.altura(x, z) - hundir
		var base := Basis(Vector3.UP, puestos[i * 4 + 2]).scaled(Vector3.ONE * puestos[i * 4 + 3])
		por[i % modelos.size()].append(Transform3D(base, Vector3(x, y, z)))
	for i in modelos.size():
		var parcelas := {}
		for t: Transform3D in por[i]:
			parcelas.get_or_add(Vector2i((Vector2(t.origin.x, t.origin.z) / PARCELA).floor()), []).append(t)
		for sitios_parcela: Array in parcelas.values():
			_plantar(modelos[i], sitios_parcela)
	if choca and not Engine.is_editor_hint():
		_troncos(sitios())


func sitios() -> Array[Vector2]:
	var lista: Array[Vector2] = []
	for i in floori(puestos.size() / 4.0):
		lista.append(Vector2(puestos[i * 4], puestos[i * 4 + 1]))
	return lista


func _sirve(planta: int) -> bool:
	match zona:
		Zona.BOSQUE: return planta == Mapa.Planta.BOSQUE
		Zona.CLARO: return planta == Mapa.Planta.CLARO or planta == Mapa.Planta.BOSQUE
		Zona.ORILLA: return planta == Mapa.Planta.ORILLA
	return planta == Mapa.Planta.AGUA


## Casillas del mapa donde puede crecer.
func casillas(mapa: Mapa) -> PackedInt32Array:
	var lista := PackedInt32Array()
	for c in mapa.plantas.size():
		if not _sirve(mapa.plantas[c]):
			continue
		var d := (mapa.esquina(c) + Vector2.ONE * 0.5).length()
		if zona == Zona.ORILLA or zona == Zona.AGUA or (d >= entre.x and d <= entre.y):
			lista.append(c)
	return lista


func _dentro(mapa: Mapa, lista: PackedInt32Array, azar: RandomNumberGenerator) -> Vector2:
	return mapa.esquina(lista[azar.randi() % lista.size()]) + Vector2(azar.randf(), azar.randf())


func _libre(p: Vector2, mapa: Mapa, ocupado: Array[Vector3]) -> bool:
	if not _sirve(mapa.planta_en(p.x, p.y)):
		return false
	if choca:
		if mapa.hay_agua(p.x, p.y):
			return false
		# Los árboles no tapan el agua: la cámara mira desde +x +z.
		for d: float in [1.5, 3.0, 4.5]:
			if zona == Zona.ORILLA and mapa.hay_agua(p.x - d, p.y - d):
				return false
	for o in ocupado:
		if p.distance_to(Vector2(o.x, o.y)) < o.z:
			return false
	return true


func _plantar(modelo: PackedScene, sitios: Array) -> void:
	var muestra := modelo.instantiate()
	for m: MeshInstance3D in muestra.find_children("*", "MeshInstance3D", true, false):
		var local := Transform3D.IDENTITY
		var n: Node = m
		while n is Node3D:
			local = n.transform * local
			n = n.get_parent()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m.mesh
		mm.instance_count = sitios.size()
		for i in sitios.size():
			mm.set_instance_transform(i, sitios[i] * local)
		var nodo := MultiMeshInstance3D.new()
		nodo.multimesh = mm
		nodo.set_meta("sembrado", true)
		add_child(nodo, false, Node.INTERNAL_MODE_BACK)
	muestra.free()


func _troncos(lista: Array[Vector2]) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.set_meta("sembrado", true)
	var forma := CylinderShape3D.new()
	forma.radius = 0.35
	forma.height = 8.0
	for p in lista:
		var c := CollisionShape3D.new()
		c.shape = forma
		c.position = Vector3(p.x, 0, p.y)
		cuerpo.add_child(c)
	add_child(cuerpo, false, Node.INTERNAL_MODE_BACK)
