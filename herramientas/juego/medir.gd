extends SceneTree
## Mide cuánto tarda cada cuadro, de cerca, a media distancia y de lejos. Lo lanza herramientas/juego.mjs.

const CUADROS := 150


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true # la rueda o el trackpad de quien trabaja cambiarían el zoom
	_hacer(JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])).escenas)


func _hacer(escenas: Array) -> void:
	if escenas.is_empty():
		escenas = ["claro"]
	var fallos := 0
	for e: String in escenas:
		if change_scene_to_file("res://mundo/%s.tscn" % e) != OK:
			print("> ✗ no se abre ", e)
			fallos += 1
			continue
		for i in 60:
			await process_frame
		# La ventana no tiene su tamaño hasta que se dibuja; en una pantalla pequeña puede ser menor que el pedido.
		print("> %s, ventana de %d x %d" % [e, root.size.x, root.size.y])
		var p: Pintor = get_first_node_in_group("pintor")
		for metros: float in [p.metros_min, (p.metros_min + p.metros_max) / 2.0, p.metros_max]:
			p._metros_meta = metros
			p.metros = metros
			for i in 30:
				await process_frame
			var tiempos: Array[float] = []
			for i in CUADROS:
				var t := Time.get_ticks_usec()
				await process_frame
				tiempos.append((Time.get_ticks_usec() - t) / 1000.0)
			tiempos.sort()
			var media: float = tiempos.reduce(func(a: float, b: float) -> float: return a + b) / CUADROS
			print(">   a %d m: %.1f ms de media (%d fps), los peores %.1f ms" % [metros, media, roundi(1000.0 / media), tiempos[floori(CUADROS * 0.95)]])
	print("> FIN")
	quit(1 if fallos else 0)
