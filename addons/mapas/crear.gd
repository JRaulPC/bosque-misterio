extends SceneTree
## Crea mapas sin abrir el editor, a partir de archivos de ajustes:
##   Godot --headless --path . -s addons/mapas/crear.gd -- mundo/mapas/mi-mapa.json


func _initialize() -> void:
	var fallos := 0
	for ruta in OS.get_cmdline_user_args():
		var datos: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		var hecho := ""
		if datos is Dictionary:
			var g := GeneradorMapas.generar(datos)
			hecho = g.crear(ruta.get_file().get_basename())
			print("%s: %d de %d casas" % [hecho, g.casas.size(), g.ajustes.casas])
		if hecho == "":
			printerr("No se ha podido crear el mapa de ", ruta)
			fallos += 1
	quit(fallos)
