extends SceneTree
## Fotos de las skins de la interfaz, y del UI Lab, para herramientas/juego.mjs. No se usa suelto.

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	OS.set_environment("UILAB_FOTO", "1") # el lab no toca borradores ni maximiza la ventana
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_hacer(JSON.parse_string(FileAccess.get_file_as_string(a[0])), a[1])


func _hacer(pedido: Dictionary, dir: String) -> void:
	var fallos := 0
	var skins: Array = pedido.skins if not pedido.skins.is_empty() else Array(SkinUI.lista())
	for s: String in skins:
		if s not in SkinUI.lista():
			print("> ✗ no existe la skin ", s)
			fallos += 1
			continue
		var skin := SkinUI.abrir(s)
		for x in skin.lectura():
			if x.valor < SkinUI.CONTRASTE_MINIMO:
				print("> ✗ %s: la letra «%s» sobre «%s» tiene %.1f:1 de contraste; el mínimo es %d:1" % [s, x.letra, x.caja, x.valor, int(SkinUI.CONTRASTE_MINIMO)])
				fallos += 1
		for p: String in pedido.pantallas if not pedido.pantallas.is_empty() else ["muestra", "pausa", "partidas", "bolsa"]:
			if not Pantalla.PANTALLAS.has(p):
				print("> ✗ no existe la pantalla %s. Hay: %s" % [p, ", ".join(Pantalla.PANTALLAS.keys())])
				fallos += 1
				continue
			var fondo := TextureRect.new()
			fondo.texture = load("res://interfaz/lab/fondo.jpg")
			fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
			root.add_child(fondo)
			var pantalla := Pantalla.new()
			fondo.add_child(pantalla)
			pantalla.montar(p, skin)
			await _foto("%s/skin-%s-%s.png" % [dir, s, p])
			fondo.free()
	if pedido.lab:
		var lab: Node = (load("res://interfaz/lab/lab.tscn") as PackedScene).instantiate()
		root.add_child(lab)
		await _foto(dir + "/lab.png")
		lab.free()
	print("> FIN")
	quit(1 if fallos else 0)


func _foto(ruta: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ruta)
	print("> ", ruta)
