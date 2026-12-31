extends SceneTree
## Comprueba que el juego carga y que se puede llegar a los sitios. Lo lanza herramientas/juego.mjs.

const PASO := 0.5
const RADIO := 0.4

var _dir: String
var _fallos := 0
var _pedido: Dictionary


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[1]
	_pedido = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	_hacer()


func _mal(texto: String) -> void:
	_fallos += 1
	print("> ✗ ", texto)


func _hacer() -> void:
	var escenas: Array = _pedido.escenas
	if escenas.is_empty():
		_guiones("res://nucleo")
		_guiones("res://addons")
		_guiones("res://interfaz")
		_estilos()
		_dialogos()
		for f in DirAccess.get_files_at("res://mundo"):
			if f.get_extension() == "tscn":
				escenas.append(f.get_basename())
		for f in DirAccess.get_files_at("res://mundo/interiores"):
			if f.get_extension() == "tscn":
				escenas.append("interiores/" + f.get_basename())
	for e: String in escenas:
		await _escena(e)
	print("> FIN")
	quit(1 if _fallos else 0)


func _guiones(carpeta: String) -> void:
	for d in DirAccess.get_directories_at(carpeta):
		_guiones(carpeta + "/" + d)
	for f in DirAccess.get_files_at(carpeta):
		if f.get_extension() == "gd":
			var s: GDScript = load(carpeta + "/" + f)
			if s == null or not s.can_instantiate() and not s.is_abstract():
				_mal("%s/%s no compila" % [carpeta, f])


func _estilos() -> void:
	for f in DirAccess.get_files_at("res://estilos"):
		if f.get_extension() == "json" and Estilo.interpretar(FileAccess.get_file_as_string("res://estilos/" + f)) == null:
			_mal("estilos/%s no es un estilo" % f)


## Que todos los diálogos de personajes/*/dialogos estén bien escritos; los avisos se dicen pero no fallan.
func _dialogos() -> void:
	var n := 0
	for quien in Personaje.todos():
		for archivo in Dialogo.lista(quien):
			n += 1
			var r := Dialogo.errores_de(Dialogo.ruta_de(quien, archivo))
			for t in r:
				if Dialogo.hay_errores(PackedStringArray([t])):
					_mal("personajes/%s/dialogos/%s.json: %s" % [quien, archivo, t])
				else:
					print("> personajes/%s/dialogos/%s.json: %s" % [quien, archivo, t])
	print("> %d diálogos revisados" % n)


func _escena(nombre: String) -> void:
	var ruta := "res://mundo/%s.tscn" % nombre
	if not ResourceLoader.exists(ruta) or change_scene_to_file(ruta) != OK:
		_mal("%s no se abre" % ruta)
		return
	for i in 10:
		await physics_frame
	var terreno: Terreno = get_first_node_in_group("terreno")
	var quien := current_scene.find_children("*", "CharacterBody3D", true, false).filter(func(n: Node) -> bool: return n is Caminante)
	if terreno == null or terreno.mapa == null or quien.is_empty():
		_mal("%s: falta el terreno, su mapa o el personaje" % nombre)
		return
	var m := terreno.mapa
	var n := m.tamano
	if m.alturas.size() != (n + 1) * (n + 1) or m.suelo.size() != n * n or m.plantas.size() != n * n or m.paso.size() != n * n:
		_mal("%s: alguna capa del mapa no mide lo que debe" % nombre)
		return
	var c: Caminante = quien[0]
	c.set_physics_process(false)

	# Se rellena desde donde se empieza, con el cuerpo del personaje, para saber adónde se llega de verdad.
	var lado := roundi(n / PASO)
	var libre := PackedByteArray()
	libre.resize(lado * lado)
	var forma := CylinderShape3D.new()
	forma.radius = RADIO
	forma.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.exclude = [c.get_rid()]
	var espacio := c.get_world_3d().direct_space_state
	var pisables := 0
	for i in lado * lado:
		var p := _punto(i, lado, n)
		if not c._pisable(p):
			continue
		q.transform.origin = Vector3(p.x, c._altura(p) + 0.85, p.z)
		if espacio.intersect_shape(q, 1).is_empty():
			libre[i] = 1
			pisables += 1
	var inicio := _indice(c.global_position, lado, n)
	var visto := PackedByteArray()
	visto.resize(lado * lado)
	if inicio < 0 or not libre[inicio]:
		_mal("%s: el personaje empieza donde no se puede pisar" % nombre)
	else:
		visto[inicio] = 1
		var cola := PackedInt32Array([inicio])
		while not cola.is_empty():
			var i := cola[-1]
			cola.resize(cola.size() - 1)
			var x := i % lado
			for k: int in [i - 1 if x > 0 else -1, i + 1 if x < lado - 1 else -1, i - lado, i + lado]:
				if k >= 0 and k < lado * lado and libre[k] and not visto[k]:
					visto[k] = 1
					cola.append(k)
		_sitios(nombre, c, visto, lado, n)
	var llega := visto.count(1)
	print("> %s: se llega al %d %% de lo pisable (faltan %d m²)" % [nombre, roundi(100.0 * llega / maxi(1, pisables)), roundi((pisables - llega) * PASO * PASO)])
	if _pedido.plano:
		_plano(nombre, m, libre, visto, lado)


## A cada casa se tiene que llegar por la puerta; a lo demás, por algún lado.
func _sitios(nombre: String, c: Caminante, visto: PackedByteArray, lado: int, n: int) -> void:
	var sitios := {}
	for s in current_scene.find_children("*", "Node3D", true, false):
		if s is Casa or s.is_in_group("solido") or s.get_parent().name == "Pistas":
			sitios[s] = true
	for s: Node3D in sitios:
		var caja := c._caja(s)
		var zona := caja.grow(1.2)
		if s is Casa: # la puerta mira a +z
			zona = AABB(Vector3(-1.5, 0, caja.end.z - 0.5), Vector3(3, 1, 2.5))
		var llega := false
		var inversa := s.global_transform.affine_inverse()
		var centro := s.global_transform * zona.get_center()
		var alcance := Vector2(zona.size.x, zona.size.z).length() / 2.0 + PASO
		for i in visto.size():
			if not visto[i]:
				continue
			var p := _punto(i, lado, n)
			if absf(p.x - centro.x) > alcance or absf(p.z - centro.z) > alcance:
				continue
			var l := inversa * Vector3(p.x, s.global_position.y, p.z)
			if l.x >= zona.position.x and l.x <= zona.end.x and l.z >= zona.position.z and l.z <= zona.end.z:
				llega = true
				break
		if not llega:
			_mal("%s: no se llega a %s" % [nombre, s.name])


func _punto(i: int, lado: int, n: int) -> Vector3:
	return Vector3((i % lado + 0.5) * PASO - n / 2.0, 0, (floori(float(i) / lado) + 0.5) * PASO - n / 2.0)


func _indice(p: Vector3, lado: int, n: int) -> int:
	var x := floori((p.x + n / 2.0) / PASO)
	var y := floori((p.z + n / 2.0) / PASO)
	return y * lado + x if x >= 0 and y >= 0 and x < lado and y < lado else -1


func _plano(nombre: String, m: Mapa, libre: PackedByteArray, visto: PackedByteArray, lado: int) -> void:
	var colores := [Color("3c5c3a"), Color("6d8447"), Color("c0a070"), Color("8a8058"), Color("4a4438")]
	var img := Image.create(lado, lado, false, Image.FORMAT_RGB8)
	for i in lado * lado:
		var p := _punto(i, lado, m.tamano)
		var k: Color = Color("3060c0") if m.hay_agua(p.x, p.z) else colores[m.suelo_en(p.x, p.z)]
		if not libre[i]:
			k = k.darkened(0.5)
		elif not visto[i]:
			k = Color("e03030")
		img.set_pixel(i % lado, floori(float(i) / lado), k)
	var veces := maxi(1, floori(1000.0 / lado))
	img.resize(lado * veces, lado * veces, Image.INTERPOLATE_NEAREST)
	img.save_png("%s/plano-%s.png" % [_dir, nombre])
	print("> %s/plano-%s.png" % [_dir, nombre])
