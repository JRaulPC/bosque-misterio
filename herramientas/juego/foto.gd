extends SceneTree
## Hace las fotos que pide herramientas/juego.mjs. No se usa suelto.

const ANCHO := 640
const ALTO := 360

var _dir: String
var _fallos := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[1]
	# Que la ventana no quite el teclado a quien esté trabajando.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true # la rueda o el trackpad de quien trabaja cambiarían el zoom
	_hacer(JSON.parse_string(FileAccess.get_file_as_string(a[0])))


func _hacer(pedido: Dictionary) -> void:
	var hechas: Array[Image] = []
	for f: Dictionary in _desplegar(pedido.fotos):
		var img := await _foto(f)
		if img == null:
			_fallos += 1
			continue
		var nombre: String = str(f.get("nombre", "foto-%d" % hechas.size())).replace("/", "-") # «interiores/torre»
		if pedido.contra != "":
			_comparar(img, "%s/%s.png" % [pedido.contra, nombre], nombre)
		img.save_png("%s/%s.png" % [_dir, nombre])
		print("> %s/%s.png" % [_dir, nombre])
		hechas.append(img)
	if hechas.size() > 1:
		_hoja(hechas)
	print("> FIN")
	quit(1 if _fallos else 0)


## "todos" los gestos se convierte en una foto por gesto.
func _desplegar(fotos: Array) -> Array:
	var lista := []
	for f: Dictionary in fotos:
		if f.get("gesto") != "todos":
			lista.append(f)
			continue
		var modelo: Node = (load(_modelo(f.get("personaje", "marga"))) as PackedScene).instantiate()
		var anima: AnimationPlayer = modelo.find_child("AnimationPlayer", true, false)
		for g in anima.get_animation_list():
			if g not in ["quieto", "caminar", "correr", "RESET"]:
				var otra := f.duplicate()
				otra.gesto = g
				otra.nombre = "%s-%s" % [f.nombre.trim_suffix("-todos").trim_suffix("todos"), g]
				lista.append(otra)
		modelo.free()
	return lista


## Un personaje está en su carpeta; lo demás, en assets.
func _modelo(nombre: String) -> String:
	var suyo := Personaje.ruta_modelo(nombre)
	return suyo if ResourceLoader.exists(suyo) else "res://assets/modelos/%s.glb" % nombre


func _foto(f: Dictionary) -> Image:
	# Escena nueva cada vez: así una foto no depende de la anterior.
	var escena := "res://mundo/%s.tscn" % f.get("escena", "claro")
	if not ResourceLoader.exists(escena):
		print("> ✗ no existe ", escena)
		return null
	change_scene_to_file(escena)
	for i in 3:
		await process_frame
	var p: Pintor = get_first_node_in_group("pintor")
	if p == null:
		print("> ✗ %s no tiene Pintor" % escena)
		return null
	var c: Caminante = p.seguir as Caminante
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is Probador:
			n.visible = false
	if f.has("estilo"):
		var estilo := "res://estilos/%s.json" % f.estilo
		if not FileAccess.file_exists(estilo):
			print("> ✗ no existe ", estilo)
			return null
		p.cargar(estilo)
	if f.has("personaje"):
		var modelo := _modelo(f.personaje)
		if c == null or not ResourceLoader.exists(modelo):
			print("> ✗ no se puede poner a ", f.personaje)
			return null
		c.cambiar_modelo((load(modelo) as PackedScene).instantiate())
	var asset: Node3D
	if f.has("asset"):
		var modelo := _modelo(f.asset)
		if c == null or not ResourceLoader.exists(modelo):
			print("> ✗ no se puede poner %s: ¿está generado e importado?" % f.asset)
			return null
		asset = (load(modelo) as PackedScene).instantiate()
	if f.has("en") and c:
		c.global_position = Vector3(f.en[0], 0, f.en[1])
		p.foco = c.global_position
	if f.has("con") and c: # objetos junto al personaje: {"asset", "en": [x, z] desde el personaje, "giro", "abre"}
		for o: Dictionary in f.con:
			var ruta := _modelo(o.asset)
			if not ResourceLoader.exists(ruta):
				print("> ✗ no se puede poner %s: ¿está generado e importado?" % o.asset)
				return null
			var m := (load(ruta) as PackedScene).instantiate() as Node3D
			m.position = c.global_position + Vector3(o.en[0], o.en[2] if o.en.size() > 2 else 0.0, o.en[1])
			m.rotation.y = _de_frente(p) + deg_to_rad(o.get("giro", 25.0))
			current_scene.add_child(m)
			p.vestir(m)
			_abrir(m, o.get("abre", 0.0))
		for estorbo: String in ["Plantas", "Pistas", "Pueblo"]:
			var n := current_scene.get_node_or_null(estorbo) as Node3D
			if n:
				n.visible = false
	if asset: # ocupa el sitio del personaje, sin nada que lo tape
		asset.position = c.global_position
		asset.rotation.y = _de_frente(p) + deg_to_rad(f.get("giro", 25.0))
		current_scene.add_child(asset)
		p.vestir(asset)
		_abrir(asset, f.get("abre", 0.0))
		for estorbo: String in ["Plantas", "Pistas", "Pueblo"]:
			var n := current_scene.get_node_or_null(estorbo) as Node3D
			if n:
				n.visible = false
		c.visible = false
		p.seguir = null
		var caja := c._caja(asset)
		p.foco = asset.position + Vector3.UP * (caja.get_center().y - 0.8) # la cámara mira 0,8 m por encima del foco
		if not f.has("metros"):
			f.metros = maxf(2.0, caja.size.length() * 1.6)
	if f.has("mira"):
		if f.mira is String:
			var n := current_scene.find_child(f.mira, true, false) as Node3D
			if n == null:
				print("> ✗ no hay ningún nodo «%s» en %s" % [f.mira, escena])
				return null
			p.foco = n.global_position
		else:
			p.foco = Vector3(f.mira[0], 0, f.mira[1])
		p.seguir = null
	if f.has("metros"):
		p.metros_min = minf(p.metros_min, f.metros)
		p.metros_max = maxf(p.metros_max, f.metros)
		p._metros_meta = f.metros
		p.metros = f.metros
	if f.has("giro") and c:
		c.modelo.rotation.y = _de_frente(p) + deg_to_rad(f.giro)
	if f.has("gesto"):
		if c == null or f.gesto not in c.gestos():
			print("> ✗ no sabe hacer el gesto ", f.gesto)
			return null
		c.gesto(f.gesto)
	for i in int(f.get("espera", 40)):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Abre las partes móviles de un modelo (nodos con extras «mueve», «eje» y «hasta»): `abre` es 0 a 1 para todas, o un diccionario {id: 0 a 1}.
## Es lo mismo que tiene que hacer el guion del juego: girar o desplazar el nodo.
func _abrir(modelo: Node, abre: Variant) -> void:
	for n: Node in modelo.find_children("*", "Node3D", true, false):
		var e: Variant = n.get_meta("extras") if n.has_meta("extras") else null
		if not (e is Dictionary and e.has("mueve")):
			continue
		var k: float = abre.get(str(n.name), 0.0) if abre is Dictionary else float(abre)
		var eje := Vector3(e.eje[0], e.eje[1], e.eje[2])
		if e.mueve == "giro":
			(n as Node3D).rotate_object_local(eje, deg_to_rad(e.hasta * k))
		else:
			(n as Node3D).position += eje * e.hasta * k


func _de_frente(p: Pintor) -> float:
	return atan2(p.derecha.x, p.derecha.z) - PI / 2.0


func _comparar(img: Image, ruta: String, nombre: String) -> void:
	var antes := Image.load_from_file(ruta) if FileAccess.file_exists(ruta) else null
	if antes == null:
		print("> %s: no hay con qué comparar" % nombre)
		return
	antes.convert(Image.FORMAT_RGB8)
	if antes.get_size() != img.get_size():
		print("> %s: distinto tamaño, no se compara" % nombre)
		return
	var m := img.compute_image_metrics(antes, false)
	print("> %s: cambia %.2f de media y %d como mucho, de 255" % [nombre, m.mean, m.max])


func _hoja(fotos: Array[Image]) -> void:
	var columnas := ceili(sqrt(fotos.size()))
	var h := Image.create(columnas * ANCHO, ceili(float(fotos.size()) / columnas) * ALTO, false, Image.FORMAT_RGB8)
	for i in fotos.size():
		var m: Image = fotos[i].duplicate()
		var k := minf(float(ANCHO) / m.get_width(), float(ALTO) / m.get_height())
		m.resize(roundi(m.get_width() * k), roundi(m.get_height() * k), Image.INTERPOLATE_LANCZOS)
		h.blit_rect(m, Rect2i(Vector2i.ZERO, m.get_size()), Vector2i(i % columnas * ANCHO, floori(float(i) / columnas) * ALTO))
	h.save_png(_dir + "/hoja.png")
	print("> %s/hoja.png (por filas, en el orden de arriba)" % _dir)
