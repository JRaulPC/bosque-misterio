@tool
class_name Sembrado
extends Node3D
## Reparte muchas copias de uno o varios modelos por una zona, siempre igual para la misma semilla.
## Deja libres el camino, el lago y lo que esté en el grupo "solido".

enum Zona { BOSQUE, CLARO, ORILLA, AGUA }

@export var modelos: Array[PackedScene]
@export var cantidad := 50
@export var zona := Zona.BOSQUE
## Distancia mínima y máxima al centro. En ORILLA, 1 es el borde del lago.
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
@export_tool_button("Volver a sembrar") var rehacer := sembrar


func _ready() -> void:
	set_meta("mece", mece)
	add_to_group("sembrado")
	sembrar()


func sembrar() -> void:
	for h in get_children(true):
		if h.has_meta("sembrado"):
			remove_child(h)
			h.queue_free()
	var suelo: Terreno = get_tree().get_first_node_in_group("terreno")
	if not suelo or modelos.is_empty():
		return
	var azar := RandomNumberGenerator.new()
	azar.seed = semilla
	var solidos := get_tree().get_nodes_in_group("solido")
	var vecinos: Array[Vector2] = []
	for s in get_tree().get_nodes_in_group("sembrado"):
		if s != self and separacion > 0.0:
			vecinos.append_array(s.get_meta("puestos", []))
	var puestos: Array[Vector2] = []
	var por: Array = modelos.map(func(_m: PackedScene) -> Array: return [])
	for intento in cantidad * 30:
		if puestos.size() >= cantidad:
			break
		var p := _candidato(suelo, azar)
		if not _libre(p, suelo, solidos) or (separacion > 0.0 and (puestos + vecinos).any(func(v: Vector2) -> bool: return v.distance_to(p) < separacion)):
			continue
		var y := suelo.nivel_agua + 0.03 if zona == Zona.AGUA else suelo.altura(p.x, p.y) - hundir
		var base := Basis(Vector3.UP, azar.randf() * TAU).scaled(Vector3.ONE * azar.randf_range(escala.x, escala.y))
		por[puestos.size() % modelos.size()].append(Transform3D(base, Vector3(p.x, y, p.y)))
		puestos.append(p)
	set_meta("puestos", puestos if separacion > 0.0 else [] as Array[Vector2])
	for i in modelos.size():
		_plantar(modelos[i], por[i])
	if choca and not Engine.is_editor_hint():
		_troncos(puestos)


func _candidato(suelo: Terreno, azar: RandomNumberGenerator) -> Vector2:
	var a := azar.randf() * TAU
	match zona:
		Zona.ORILLA:
			return suelo.lago_centro + Vector2.from_angle(a) * suelo.lago_radios * azar.randf_range(entre.x, entre.y)
		Zona.AGUA: # en corros
			var corro := Vector2.from_angle(azar.randi() % 5 * 1.257 + 0.4) * suelo.lago_radios * 0.52
			return suelo.lago_centro + corro + Vector2.from_angle(a) * sqrt(azar.randf()) * Vector2(3.0, 2.2)
	return Vector2.from_angle(a) * sqrt(azar.randf_range(entre.x * entre.x, entre.y * entre.y))


func _libre(p: Vector2, suelo: Terreno, solidos: Array[Node]) -> bool:
	var e := suelo.lago(p.x, p.y)
	if zona == Zona.AGUA:
		return e < 0.86
	if zona == Zona.ORILLA:
		if e < entre.x or e > entre.y or (choca and p.x + p.y > 8.0):
			return false
	elif e < (1.18 if zona == Zona.BOSQUE else 1.08):
		return false
	if absf(p.y - suelo.camino(p.x)) < (2.6 if zona == Zona.BOSQUE else 1.7):
		return false
	# Los árboles no se ponen entre la cámara y el claro.
	if zona == Zona.BOSQUE and p.x + p.y > 5.0 and absf(p.x - p.y) < 27.0:
		return false
	for s: Node3D in solidos:
		if Vector2(s.global_position.x, s.global_position.z).distance_to(p) < (s.get_meta("radio", 2.9) as float):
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


func _troncos(puestos: Array[Vector2]) -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.set_meta("sembrado", true)
	var forma := CylinderShape3D.new()
	forma.radius = 0.35
	forma.height = 8.0
	for p in puestos:
		var c := CollisionShape3D.new()
		c.shape = forma
		c.position = Vector3(p.x, 0, p.y)
		cuerpo.add_child(c)
	add_child(cuerpo, false, Node.INTERNAL_MODE_BACK)
