class_name UILab
extends Control
## UI Lab: diseña skins para la interfaz. Se abre con F6 en interfaz/lab/lab.tscn.
## Dibuja con las mismas Skin y Pantalla que usa el juego, así que lo que se ve es lo que habrá.

const Mesa := preload("res://interfaz/lab/mesa.gd")
const Corte := preload("res://interfaz/lab/corte.gd")
const BORRADOR := "user://ui-lab-borrador.json"
const FONDO := "res://interfaz/lab/fondo.jpg"
const IMAGENES := ["png", "jpg", "jpeg", "webp", "svg"]
const TIPOGRAFIAS := ["ttf", "otf", "woff", "woff2"]
const PROPORCIONES := {"16:9": 16.0 / 9.0, "16:10": 1.6, "21:9": 21.0 / 9.0, "4:3": 4.0 / 3.0}
const ATAJOS := "Arrastra para mover · Mayús: varios, en recto o en proporción · Flechas: 1 (Mayús, 10) · Rueda: zoom · Botón central: desplazar · Suprimir · ⌘D duplica · ⌘Z deshace · ⌘S guarda · Suelta imágenes o fuentes sobre la ventana"

var skin: SkinUI
var pantalla: Pantalla
var mesa: Mesa
## Qué enseña el panel derecho: [tipo, clave]. Tipos: generar, paleta, general, cajas, letras, iconos, elemento.
var tema_actual := ["generar", ""]
var opciones := SkinUI.limpiar(SkinUI.GENERAR, {})

var _guardado := ""
var _historial: Array[String] = []
var _paso := 0
var _ultimo := ""
var _ultima_hora := 0
var _proporcion := 16.0 / 9.0
var _zoom := 1.0
var _desplazado := Vector2.ZERO
var _al_abrir_archivo: Callable
var _al_nombrar: Callable
var _despues: Callable

var _visor: Control
var _lienzo: Control
var _fondo: TextureRect
var _liso: ColorRect
var _elegir_skin: OptionButton
var _nombre: LineEdit
var _guardar: Button
var _deshacer: Button
var _rehacer: Button
var _probar: Button
var _arbol: Tree
var _inspector: VBoxContainer
var _titulo: Label
var _aviso: Label
var _lectura: Label
var _arreglar: Button
var _archivos: FileDialog
var _dialogo_nombre: ConfirmationDialog
var _campo_nombre: LineEdit
var _dialogo_cambios: ConfirmationDialog


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var ventana := get_window()
	ventana.title = "UI Lab"
	ventana.min_size = Vector2i(900, 560)
	if DisplayServer.get_name() != "headless" and not OS.has_environment("UILAB_FOTO"):
		if not ventana.is_embedded() and not Engine.is_embedded_in_editor():
			ventana.mode = Window.MODE_MAXIMIZED
		# En pantallas de mucha densidad, como las de Mac, todo crece para poder leerse.
		ventana.content_scale_factor = maxf(1.0, minf(DisplayServer.screen_get_scale(), DisplayServer.screen_get_size().x / 1280.0))
	theme = _tema()
	_montar()
	get_tree().auto_accept_quit = false
	ventana.files_dropped.connect(_soltar_archivos)
	_llenar_skins()
	var recuperado := _leer_borrador()
	if recuperado.is_empty():
		var l := SkinUI.lista()
		abrir("base" if "base" in l or l.is_empty() else l[0])
	else:
		abrir(recuperado.skin)
		skin.datos = SkinUI.sanear(recuperado.datos)
		_apuntar("")
		_todo()
		decir("He recuperado cambios que no guardaste. Si no los quieres, elige otra skin y descártalos.")


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_CLOSE_REQUEST:
		_si_guardado(get_tree().quit)


# ---------- Skins ----------

func abrir(carpeta: String) -> void:
	skin = SkinUI.abrir(carpeta)
	_guardado = JSON.stringify(skin.datos)
	_historial = [_guardado]
	_paso = 0
	_ultimo = ""
	mesa.ids.clear()
	_todo()
	for i in _elegir_skin.item_count:
		if _elegir_skin.get_item_text(i) == carpeta:
			_elegir_skin.select(i)


func guardar() -> void:
	var error := skin.guardar()
	if error != OK:
		decir("No se ha podido guardar: " + error_string(error))
		return
	_guardado = JSON.stringify(skin.datos)
	_borrar_borrador()
	_estado_botones()
	decir("Guardada en " + skin.ruta)


## Guarda lo que hay como una skin nueva, con copia de sus texturas y fuentes.
func guardar_como(nombre: String) -> void:
	var carpeta := _carpeta_libre(nombre)
	if carpeta == "":
		decir("El nombre necesita alguna letra o número.")
		return
	var nueva := SkinUI.CARPETA.path_join(carpeta)
	for sub: String in ["texturas", "fuentes"]:
		var de := skin.ruta.path_join(sub)
		if DirAccess.dir_exists_absolute(de):
			DirAccess.make_dir_recursive_absolute(nueva.path_join(sub))
			for f in DirAccess.get_files_at(de):
				if f.get_extension() != "import":
					DirAccess.copy_absolute(de.path_join(f), nueva.path_join(sub).path_join(f))
	skin.ruta = nueva
	skin.datos.nombre = nombre.strip_edges()
	guardar()
	_llenar_skins()
	abrir(carpeta)


func nueva(nombre: String) -> void:
	var carpeta := _carpeta_libre(nombre)
	if carpeta == "":
		decir("El nombre necesita alguna letra o número.")
		return
	var s := SkinUI.new()
	s.ruta = SkinUI.CARPETA.path_join(carpeta)
	s.datos = SkinUI.sanear({"nombre": nombre.strip_edges()})
	if s.guardar() != OK:
		decir("No se ha podido crear la skin.")
		return
	_llenar_skins()
	abrir(carpeta)
	decir("Skin nueva. Empieza por Generar o suelta una textura sobre un panel.")


func _carpeta_libre(nombre: String) -> String:
	var limpio := ""
	for c in nombre.to_lower():
		var i := "áéíóúüñ".find(c)
		var l := "aeiouun"[i] if i >= 0 else c
		limpio += l if l in "abcdefghijklmnopqrstuvwxyz0123456789" else "-"
	while "--" in limpio:
		limpio = limpio.replace("--", "-")
	limpio = limpio.trim_prefix("-").trim_suffix("-")
	if limpio == "":
		return ""
	var n := 2
	var libre := limpio
	while DirAccess.dir_exists_absolute(SkinUI.CARPETA.path_join(libre)):
		libre = "%s-%d" % [limpio, n]
		n += 1
	return libre


func _llenar_skins() -> void:
	_elegir_skin.clear()
	for s in SkinUI.lista():
		_elegir_skin.add_item(s)


func sin_guardar() -> bool:
	return JSON.stringify(skin.datos) != _guardado


func _si_guardado(seguir: Callable) -> void:
	if not sin_guardar():
		seguir.call()
		return
	_despues = seguir
	_dialogo_cambios.popup_centered()


func _leer_borrador() -> Dictionary:
	if not FileAccess.file_exists(BORRADOR) or OS.has_environment("UILAB_FOTO"):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BORRADOR))
	return d if d is Dictionary and d.get("skin") is String and d.get("datos") is Dictionary and d.skin in SkinUI.lista() else {}


func _borrar_borrador() -> void:
	if FileAccess.file_exists(BORRADOR):
		DirAccess.remove_absolute(BORRADOR)


# ---------- Cambios y deshacer ----------

## Se llama tras cada cambio. Los seguidos del mismo mando cuentan como uno al deshacer.
func cambio(que: String, inspector := false) -> void:
	_apuntar(que)
	_vestir()
	if inspector:
		_inspeccionar.call_deferred()


func _apuntar(que: String) -> void:
	var ahora := Time.get_ticks_msec()
	var texto := JSON.stringify(skin.datos)
	if texto == _historial[_paso]:
		return
	_historial.resize(_paso + 1)
	if que != "" and que == _ultimo and ahora - _ultima_hora < 700 and _paso > 0:
		_historial[_paso] = texto
	else:
		_historial.append(texto)
		_paso += 1
		if _historial.size() > 200:
			_historial.pop_front()
			_paso -= 1
	_ultimo = que
	_ultima_hora = ahora
	if not OS.has_environment("UILAB_FOTO"):
		var f := FileAccess.open(BORRADOR, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"skin": skin.ruta.get_file(), "datos": skin.datos}))
	_estado_botones()


func ir(pasos: int) -> void:
	var a := clampi(_paso + pasos, 0, _historial.size() - 1)
	if a == _paso:
		return
	_paso = a
	_ultimo = ""
	skin.datos = SkinUI.sanear(JSON.parse_string(_historial[_paso]))
	_todo()


func _vestir() -> void:
	pantalla.montar(pantalla.clave, skin)
	mesa.queue_redraw()
	_contrastes()


func _todo() -> void:
	_nombre.text = skin.datos.nombre
	mesa.ids.assign(mesa.ids.filter(func(id: String) -> bool: return not _elemento(id).is_empty()))
	_vestir()
	_llenar_arbol()
	_inspeccionar()
	_estado_botones()


func _estado_botones() -> void:
	_guardar.text = "Guardar ●" if sin_guardar() else "Guardar"
	_deshacer.disabled = _paso == 0
	_rehacer.disabled = _paso == _historial.size() - 1


func decir(texto: String) -> void:
	_aviso.text = texto


func _contrastes() -> void:
	var malos := PackedStringArray()
	for x in skin.lectura():
		if x.valor < SkinUI.CONTRASTE_MINIMO:
			malos.append("%s sobre %s (%.1f)" % [SkinUI.LETRAS[x.letra][0], (SkinUI.CAJAS[x.caja][0] as String).to_lower(), x.valor])
	_lectura.text = "Se lee bien todo" if malos.is_empty() else "Cuesta leer: " + ", ".join(malos)
	_lectura.tooltip_text = _lectura.text + "\nEl mínimo es %d:1. Si la caja es transparente, cuenta con el peor fondo posible." % int(SkinUI.CONTRASTE_MINIMO)
	_arreglar.visible = not malos.is_empty()
	_lectura.add_theme_color_override("font_color", Color("#8fd6a0") if malos.is_empty() else Color("#ffb37a"))


# ---------- Elementos ----------

func _elemento(id: String) -> Dictionary:
	for e in pantalla.elementos():
		if e.id == id:
			return e
	return {}


func _cambios() -> Dictionary:
	var p: Dictionary = skin.datos.pantallas
	if not p.has(pantalla.clave):
		p[pantalla.clave] = {"elementos": {}, "nuevos": []}
	return p[pantalla.clave]


func escribir(id: String, valores: Dictionary) -> void:
	var c := _cambios()
	for e: Dictionary in c.nuevos:
		if e.id == id:
			e.merge(valores, true)
			return
	if not c.elementos.has(id):
		c.elementos[id] = {}
	c.elementos[id].merge(valores, true)


func _al_mover(cambios: Dictionary, final: bool) -> void:
	for id: String in cambios:
		escribir(id, cambios[id])
	_vestir()
	if final: # todo el arrastre es un solo paso al deshacer
		_apuntar("")
		_inspeccionar()


func anadir(tipo: String, mas := {}) -> void:
	var usados := {}
	for e in pantalla.elementos():
		usados[e.id] = true
	var n := 1
	while usados.has("%s_%d" % [tipo, n]):
		n += 1
	var id := "%s_%d" % [tipo, n]
	var tam: Vector2 = {"panel": Vector2(300, 180), "texto": Vector2(260, 40), "imagen": Vector2(200, 200), "boton": Vector2(200, 48), "barra": Vector2(240, 16), "deslizador": Vector2(240, 28), "casilla": Vector2(240, 40)}[tipo]
	var orden := 0.0
	for e in pantalla.elementos():
		orden = maxf(orden, e.orden)
	var e := {"id": id, "tipo": tipo, "w": tam.x, "h": tam.y, "x": 0.0, "y": 0.0, "ancla": "cc", "orden": orden + 10.0}
	if tipo in ["texto", "boton", "casilla"]:
		e["texto"] = Pantalla.TIPOS[tipo]
	e.merge(mas, true)
	_cambios().nuevos.append(e)
	elegir([id])
	cambio("")
	_llenar_arbol()


func duplicar() -> void:
	var nuevos: Array[String] = []
	for id in mesa.ids.duplicate():
		var e := _elemento(id)
		if e.is_empty():
			continue
		var copia := Pantalla._filtrar(e)
		copia.x += 20.0
		copia.y += 20.0
		copia.fijo = false
		anadir(e.tipo, copia)
		nuevos.append(mesa.ids[0])
	if not nuevos.is_empty():
		elegir(nuevos)


## Los añadidos se borran; los de la pantalla los necesita el juego, así que se ocultan.
func borrar() -> void:
	if mesa.ids.is_empty():
		return
	var c := _cambios()
	var ocultos := 0
	for id in mesa.ids:
		var antes: int = c.nuevos.size()
		c.nuevos = c.nuevos.filter(func(e: Dictionary) -> bool: return e.id != id)
		if c.nuevos.size() == antes:
			escribir(id, {"visible": false})
			ocultos += 1
	elegir([])
	cambio("")
	_llenar_arbol()
	if ocultos:
		decir("Los elementos propios de la pantalla se ocultan, no se borran. Vuelven con «Visible».")


func restaurar() -> void:
	for id in mesa.ids:
		_cambios().elementos.erase(id)
	cambio("", true)
	_llenar_arbol()


func alinear(eje: int, f: float) -> void:
	var m := pantalla.medida()
	var marco := Rect2(Vector2.ZERO, m)
	if mesa.ids.size() > 1:
		marco = Pantalla.rect_de(_elemento(mesa.ids[0]), m)
		for id in mesa.ids:
			marco = marco.merge(Pantalla.rect_de(_elemento(id), m))
	for id in mesa.ids:
		var e := _elemento(id)
		if e.fijo or e.ancla == "todo":
			continue
		var r := Pantalla.rect_de(e, m)
		r.position[eje] = marco.position[eje] + (marco.size[eje] - r.size[eje]) * f
		escribir(id, Pantalla.medidas(r, e.ancla, m))
	cambio("", true)


## Mismo hueco entre todos los elegidos.
func repartir(eje: int) -> void:
	if mesa.ids.size() < 3:
		decir("Para repartir hacen falta tres elementos o más.")
		return
	var m := pantalla.medida()
	var l := mesa.ids.map(func(id: String) -> Array: return [id, Pantalla.rect_de(_elemento(id), m)])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[1].position[eje] < b[1].position[eje])
	var ocupado := 0.0
	for x: Array in l:
		ocupado += x[1].size[eje]
	var hueco: float = (l[-1][1].end[eje] - l[0][1].position[eje] - ocupado) / (l.size() - 1)
	var p: float = l[0][1].position[eje]
	for x: Array in l:
		var r: Rect2 = x[1]
		r.position[eje] = p
		p += r.size[eje] + hueco
		var e := _elemento(x[0])
		if not e.fijo and e.ancla != "todo":
			escribir(x[0], Pantalla.medidas(r, e.ancla, m))
	cambio("", true)


func elegir(ids: Array) -> void:
	mesa.ids.assign(ids)
	_al_elegir(mesa.ids)


func _al_elegir(ids: Array[String]) -> void:
	if not ids.is_empty():
		tema_actual = ["elemento", ids[0]]
	elif tema_actual[0] == "elemento":
		tema_actual = ["general", ""]
	mesa.queue_redraw()
	_inspeccionar()
	_marcar_arbol()


# ---------- Archivos de fuera ----------

## Copia un archivo a la carpeta de la skin y devuelve su nombre dentro de ella. Nunca pisa otro distinto.
func traer(archivo: String, sub: String) -> String:
	var datos := FileAccess.get_file_as_bytes(archivo)
	if datos.is_empty():
		decir("No se puede leer " + archivo.get_file())
		return ""
	if sub == "texturas":
		var img := Image.load_from_file(archivo)
		if img == null or img.is_empty():
			decir("%s no es una imagen que se pueda usar." % archivo.get_file())
			return ""
	DirAccess.make_dir_recursive_absolute(skin.ruta.path_join(sub))
	var base := archivo.get_file().get_basename().validate_filename()
	var ext := archivo.get_extension().to_lower()
	var nombre := "%s/%s.%s" % [sub, base, ext]
	var n := 2
	while FileAccess.file_exists(skin.ruta.path_join(nombre)):
		if FileAccess.get_file_as_bytes(skin.ruta.path_join(nombre)) == datos:
			return nombre
		nombre = "%s/%s-%d.%s" % [sub, base, n, ext]
		n += 1
	var f := FileAccess.open(skin.ruta.path_join(nombre), FileAccess.WRITE)
	if not f:
		decir("No se ha podido copiar " + archivo.get_file())
		return ""
	f.store_buffer(datos)
	f.close()
	return nombre


## Una imagen soltada va a lo que haya debajo; si no hay nada, se añade como imagen.
func _soltar_archivos(archivos: PackedStringArray) -> void:
	for a in archivos:
		var ext := a.get_extension().to_lower()
		if ext in TIPOGRAFIAS:
			var fuente := traer(a, "fuentes")
			if fuente != "":
				if tema_actual[0] == "letras":
					skin.datos.letras[tema_actual[1]].fuente = fuente
					cambio("")
				_inspeccionar()
				decir("Fuente añadida. Elígela en cualquier letra.")
		elif ext in IMAGENES:
			var t := traer(a, "texturas")
			if t != "":
				_poner_soltada(t)
		else:
			decir("%s no es una imagen ni una fuente." % a.get_file())


func _poner_soltada(t: String) -> void:
	var p := mesa.get_local_mouse_position()
	var dentro := Rect2(Vector2.ZERO, mesa.size).has_point(p)
	if not dentro and tema_actual[0] in ["cajas", "iconos"]: # sobre el panel derecho: a lo que se está editando
		_poner_textura(tema_actual[0], tema_actual[1], t)
		return
	var id := mesa.en(p) if dentro else ""
	var e := _elemento(id) if id != "" else {}
	match e.get("tipo", ""):
		"imagen":
			escribir(id, {"textura": t})
			elegir([id])
			cambio("", true)
		"panel": _poner_textura("cajas", e.caja, t)
		"boton": _poner_textura("cajas", "boton", t)
		"barra": _poner_textura("cajas", "barra", t)
		"deslizador": _poner_textura("iconos", "tirador", t)
		_:
			var tam := Vector2(skin.imagen(t).get_size())
			tam *= minf(1.0, 360.0 / maxf(tam.x, tam.y))
			var sitio := {"textura": t, "w": roundf(tam.x), "h": roundf(tam.y)}
			if dentro:
				sitio.merge(Pantalla.medidas(Rect2(p / pantalla.k - tam / 2.0, tam), "cc", pantalla.medida()), true)
			anadir("imagen", sitio)


func _poner_textura(grupo: String, clave: String, t: String) -> void:
	var d: Dictionary = skin.datos[grupo][clave]
	d.textura = t
	if grupo == "cajas" and t != "":
		d.modo = "textura"
		d.opacidad = maxf(d.opacidad, 0.05)
		# Un corte de partida razonable: un tercio de la imagen.
		var img := skin.imagen(t)
		if d.corte == [0.0, 0.0, 0.0, 0.0] and img:
			var c := floorf(minf(img.get_width(), img.get_height()) / 3.0)
			d.corte = [c, c, c, c]
	tema_actual = [grupo, clave]
	cambio("", true)
	_marcar_arbol()


func _pedir_archivo(titulo: String, filtros: PackedStringArray, hacer: Callable) -> void:
	_archivos.title = titulo
	_archivos.filters = filtros
	_al_abrir_archivo = hacer
	_archivos.popup_centered_ratio(0.7)


func _pedir_imagen(hacer: Callable) -> void:
	_pedir_archivo("Elige una imagen", ["*.png,*.jpg,*.jpeg,*.webp,*.svg;Imágenes"], hacer)


func pegar(texto: String) -> void:
	var d: Variant = JSON.parse_string(texto)
	if not d is Dictionary or not (d.has("paleta") or d.has("cajas") or d.has("letras")):
		decir("Lo copiado no es una skin.")
		return
	skin.datos = SkinUI.sanear(d)
	_apuntar("")
	_todo()
	decir("Skin pegada. Las texturas no viajan con el texto: tienen que estar en su carpeta.")


# ---------- Panel derecho ----------

func _inspeccionar() -> void:
	for n in _inspector.get_children():
		_inspector.remove_child(n)
		n.queue_free()
	var clave: String = tema_actual[1]
	match tema_actual[0]:
		"generar": _ver_generar()
		"paleta": _ver_paleta()
		"general":
			_titulo.text = "General"
			_mandos(SkinUI.GENERAL, skin.datos.general, "general")
			_boton(_inspector, "Ver la animación de entrada", pantalla.entrar)
		"cajas": _ver_caja(clave)
		"letras":
			_titulo.text = "Letra: " + SkinUI.LETRAS[clave][0]
			_mandos(SkinUI.LETRA + (SkinUI.LETRA_BOTON if clave == "boton" else []), skin.datos.letras[clave], "letras." + clave)
		"iconos":
			_titulo.text = "Icono: " + SkinUI.ICONOS[clave][0]
			_mandos(SkinUI.ICONO, skin.datos.iconos[clave], "iconos." + clave)
		"elemento": _ver_elemento()


func _ver_generar() -> void:
	_titulo.text = "Generar"
	_nota("Crea la paleta y las formas de golpe. No toca texturas, fuentes ni posiciones.")
	_mandos(SkinUI.GENERAR, opciones, "generar", func(_c: String) -> void:
		skin.generar(opciones)
		cambio("generar"))
	_boton(_inspector, "Generar con estos ajustes", func() -> void:
		skin.generar(opciones)
		cambio(""))
	_boton(_inspector, "Sorpréndeme", sorprender)
	_boton(_inspector, "Sacar los colores de una imagen…", func() -> void:
		_pedir_imagen(func(a: String) -> void:
			var img := Image.load_from_file(a)
			if img == null or img.is_empty():
				decir("No se puede leer esa imagen.")
				return
			skin.paleta_de(img)
			cambio("")
			decir("Colores sacados de " + a.get_file())))


func sorprender() -> void:
	opciones.tono = float(randi_range(0, 360))
	opciones.armonia = ["mismo", "vecino", "opuesto", "triada"].pick_random()
	opciones.claridad = ["claros", "oscuros"].pick_random()
	opciones.viveza = snappedf(randf_range(0.2, 0.9), 0.05)
	opciones.redondez = float([0, 4, 10, 18, 30].pick_random())
	opciones.borde = float([0, 0, 1, 2, 4].pick_random())
	opciones.sombra = float([0, 8, 18, 30].pick_random())
	opciones.botones = ["llenos", "llenos", "linea"].pick_random()
	skin.generar(opciones)
	cambio("", true)


func _ver_paleta() -> void:
	_titulo.text = "Paleta"
	_nota("Los colores que comparten todas las piezas: cambia uno y cambian todas las que lo usan.")
	for c: String in SkinUI.PALETA:
		var fila := _fila(SkinUI.PALETA[c][0])
		var b := ColorPickerButton.new()
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.color = Color.html(skin.datos.paleta[c])
		b.edit_alpha = false
		b.color_changed.connect(func(v: Color) -> void:
			skin.datos.paleta[c] = "#" + v.to_html(false)
			cambio("paleta." + c))
		fila.add_child(b)


func _ver_caja(clave: String) -> void:
	_titulo.text = "Caja: " + SkinUI.CAJAS[clave][0]
	var d: Dictionary = skin.datos.cajas[clave]
	var fuera: Array = {"color": SkinUI.SOLO_TEXTURA, "textura": SkinUI.SOLO_COLOR, "nada": SkinUI.SOLO_TEXTURA + SkinUI.SOLO_COLOR + ["opacidad", "fuera"]}[d.modo]
	var img := skin.imagen(d.textura) if d.modo == "textura" else null
	if img:
		var corte := Corte.new()
		corte.textura = ImageTexture.create_from_image(img)
		corte.corte = d.corte.duplicate()
		corte.tooltip_text = "Arrastra las líneas: lo de fuera no se estira"
		corte.cambiado.connect(func(v: Array) -> void:
			d.corte = v
			cambio("corte." + clave))
		_inspector.add_child(corte)
	_mandos(SkinUI.CAJA.filter(func(a: Array) -> bool: return a[0] not in fuera), d, "cajas." + clave)
	_nota("Copiar este aspecto a:")
	var menu := OptionButton.new()
	menu.add_item("Elige una caja…")
	menu.add_item("Todos los estados del botón")
	for c: String in SkinUI.CAJAS:
		if c != clave:
			menu.add_item(SkinUI.CAJAS[c][0])
			menu.set_item_metadata(menu.item_count - 1, c)
	menu.item_selected.connect(func(i: int) -> void:
		var a: Array = [menu.get_item_metadata(i)] if i > 1 else ["boton", "botonEncima", "botonPulsado", "botonApagado"]
		if i > 0:
			for c: String in a:
				if c != clave:
					skin.datos.cajas[c] = d.duplicate(true)
			cambio("", true)
			decir("Aspecto copiado."))
	_inspector.add_child(menu)


func _ver_elemento() -> void:
	if mesa.ids.size() > 1:
		_titulo.text = "%d elementos" % mesa.ids.size()
		_alineaciones()
		_acciones()
		return
	var e := _elemento(tema_actual[1])
	if e.is_empty():
		_titulo.text = ""
		return
	_titulo.text = "%s: %s" % [Pantalla.TIPOS[e.tipo], e.id]
	var ir_a: Array = {
		"panel": [["cajas", e.caja]], "texto": [["letras", e.letra]],
		"boton": [["cajas", "boton"], ["cajas", "botonEncima"], ["cajas", "botonPulsado"], ["cajas", "botonFoco"], ["letras", "boton"]],
		"barra": [["cajas", "barra"], ["cajas", "barraLlena"]],
		"deslizador": [["cajas", "riel"], ["cajas", "rielLleno"], ["iconos", "tirador"]],
		"casilla": [["iconos", "casillaSi"], ["iconos", "casillaNo"], ["letras", "texto"]],
	}.get(e.tipo, [])
	if not ir_a.is_empty():
		_nota("Editar su aspecto (cambia en todas las pantallas):")
		var filas := HFlowContainer.new()
		_inspector.add_child(filas)
		for x: Array in ir_a:
			var nombre: String = {"cajas": SkinUI.CAJAS, "letras": SkinUI.LETRAS, "iconos": SkinUI.ICONOS}[x[0]][x[1]][0]
			_boton(filas, ("Letra: " if x[0] == "letras" else "") + nombre, func() -> void: _ir_a(x[0], x[1]))
	_nota("Solo en esta pantalla:")
	var ajustes := Pantalla.ELEMENTO.filter(func(a: Array) -> bool:
		return (a.size() < 7 or e.tipo in a[6]) and not (e.ancla == "todo" and a[0] in ["x", "y", "w", "h", "giro"]))
	_mandos(ajustes, e, "elemento." + e.id, func(c: String) -> void:
		var valores := {c: e[c]}
		if c == "ancla": # cambia de qué cuelga, no de sitio
			var antes := _elemento(e.id)
			if e.ancla != "todo" and antes.ancla != "todo":
				valores.merge(Pantalla.medidas(Pantalla.rect_de(antes, pantalla.medida()), e.ancla, pantalla.medida()))
		escribir(e.id, valores)
		cambio("elemento.%s.%s" % [e.id, c], c in ["ancla", "textura", "caja", "letra"])
		if c in ["visible", "orden", "fijo"]:
			_llenar_arbol())
	if e.ancla != "todo":
		_alineaciones()
	_acciones()


func _alineaciones() -> void:
	_nota("Alinear" + (" con la pantalla" if mesa.ids.size() == 1 else " entre sí"))
	var filas := HFlowContainer.new()
	_inspector.add_child(filas)
	for x: Array in [["Izquierda", 0, 0.0], ["Centro", 0, 0.5], ["Derecha", 0, 1.0], ["Arriba", 1, 0.0], ["Medio", 1, 0.5], ["Abajo", 1, 1.0]]:
		_boton(filas, x[0], alinear.bind(x[1], x[2]))
	if mesa.ids.size() > 2:
		_boton(filas, "Repartir a lo ancho", repartir.bind(0))
		_boton(filas, "Repartir a lo alto", repartir.bind(1))


func _acciones() -> void:
	_nota("")
	var filas := HFlowContainer.new()
	_inspector.add_child(filas)
	_boton(filas, "Duplicar", duplicar)
	_boton(filas, "Borrar u ocultar", borrar)
	_boton(filas, "Dejar como venía", restaurar)


func _ir_a(grupo: String, clave: String) -> void:
	tema_actual = [grupo, clave]
	_inspeccionar()
	_marcar_arbol()


## Pinta los mandos de una lista de ajustes sobre `d`. `hacer(clave)` se llama en cada cambio.
func _mandos(ajustes: Array, d: Dictionary, prefijo: String, hacer := Callable()) -> void:
	for a: Array in ajustes:
		var c: String = a[0]
		var poner := func(v: Variant) -> void:
			d[c] = v
			if hacer.is_valid():
				hacer.call(c)
			else:
				cambio(prefijo + "." + c, c in ["modo", "textura"])
		var nota: String = a[5] if a.size() > 5 else ""
		match a[2]:
			"n": _mando_numero(a[1], nota, a[3], d[c], poner)
			"si":
				var s := CheckBox.new()
				s.text = a[1]
				s.tooltip_text = nota
				s.button_pressed = d[c]
				s.toggled.connect(poner)
				_inspector.add_child(s)
			"lista", "ancla", "caja", "letra", "fuente": _mando_lista(a[1], nota, _opciones(a), d[c], poner)
			"color": _mando_color(a[1], nota, d[c], poner)
			"cuatro": _mando_cuatro(a[1], nota, a[3], d[c], poner)
			"textura": _mando_textura(a[1], d[c], poner, prefijo)
			"texto":
				var t := TextEdit.new()
				t.text = d[c]
				t.custom_minimum_size.y = 62
				t.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
				t.placeholder_text = a[1]
				t.text_changed.connect(func() -> void: poner.call(t.text))
				_inspector.add_child(t)


func _opciones(a: Array) -> Dictionary:
	match a[2]:
		"ancla": return _primeros(Pantalla.ANCLAS)
		"caja": return _primeros(SkinUI.CAJAS)
		"letra": return _primeros(SkinUI.LETRAS)
		"fuente":
			var d := {}
			for f in DirAccess.get_files_at(SkinUI.FUENTES):
				if f.get_extension() in TIPOGRAFIAS:
					d[f] = f.get_basename()
			for f in _dentro_de("fuentes"):
				if f.get_extension() in TIPOGRAFIAS:
					d["fuentes/" + f] = f.get_basename() + " (de la skin)"
			return d
	return a[3]


## Los archivos de una carpeta de la skin; puede que aún no exista.
func _dentro_de(sub: String) -> PackedStringArray:
	var carpeta := skin.ruta.path_join(sub)
	return DirAccess.get_files_at(carpeta) if DirAccess.dir_exists_absolute(carpeta) else PackedStringArray()


func _primeros(de: Dictionary) -> Dictionary:
	var d := {}
	for c: String in de:
		d[c] = de[c][0]
	return d


func _fila(nombre: String, nota := "") -> HBoxContainer:
	var f := HBoxContainer.new()
	var l := Label.new()
	l.text = nombre
	l.tooltip_text = nota
	l.mouse_filter = MOUSE_FILTER_PASS
	l.custom_minimum_size.x = 118
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	f.add_child(l)
	_inspector.add_child(f)
	return f


func _nota(texto: String) -> void:
	var l := Label.new()
	l.text = texto
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.modulate.a = 0.7
	_inspector.add_child(l)


func _boton(padre: Node, texto: String, hacer: Callable) -> Button:
	var b := Button.new()
	b.text = texto
	b.pressed.connect(hacer)
	padre.add_child(b)
	return b


func _numero(rango: Array, valor: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = rango[0]
	s.max_value = rango[1]
	s.step = rango[2]
	s.value = valor
	s.select_all_on_focus = true
	return s


func _mando_numero(nombre: String, nota: String, rango: Array, valor: float, poner: Callable) -> void:
	var f := _fila(nombre, nota)
	var s := _numero(rango, valor)
	if rango[1] - rango[0] <= 600: # en rangos enormes, como la posición, el deslizador no sirve
		var d := HSlider.new()
		d.min_value = rango[0]
		d.max_value = rango[1]
		d.step = rango[2]
		d.value = valor
		d.size_flags_horizontal = SIZE_EXPAND_FILL
		d.size_flags_vertical = SIZE_SHRINK_CENTER
		d.custom_minimum_size.x = 60
		d.scrollable = false # la rueda es para recorrer el panel
		d.value_changed.connect(s.set_value)
		s.value_changed.connect(d.set_value_no_signal)
		f.add_child(d)
	else:
		s.size_flags_horizontal = SIZE_EXPAND_FILL
	s.value_changed.connect(poner)
	f.add_child(s)


func _mando_lista(nombre: String, nota: String, opciones_: Dictionary, valor: String, poner: Callable) -> void:
	var f := _fila(nombre, nota)
	var o := OptionButton.new()
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	o.clip_text = true
	for c: String in opciones_:
		o.add_item(opciones_[c])
		o.set_item_metadata(o.item_count - 1, c)
		if c == valor:
			o.select(o.item_count - 1)
	o.item_selected.connect(func(i: int) -> void: poner.call(o.get_item_metadata(i)))
	f.add_child(o)


## Un color de la paleta o uno propio.
func _mando_color(nombre: String, nota: String, valor: String, poner: Callable) -> void:
	var f := _fila(nombre, nota)
	var o := OptionButton.new()
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	o.clip_text = true
	o.add_item("Propio")
	var claves := SkinUI.PALETA.keys()
	for c: String in claves:
		o.add_item(SkinUI.PALETA[c][0])
		if valor == "@" + c:
			o.select(o.item_count - 1)
	var b := ColorPickerButton.new()
	b.custom_minimum_size.x = 56
	b.color = skin.color(valor)
	o.item_selected.connect(func(i: int) -> void:
		var v: String = "#" + b.color.to_html() if i == 0 else "@" + claves[i - 1]
		b.color = skin.color(v)
		poner.call(v))
	b.color_changed.connect(func(c: Color) -> void:
		o.select(0)
		poner.call("#" + c.to_html()))
	f.add_child(o)
	f.add_child(b)


func _mando_cuatro(nombre: String, nota: String, rango: Array, valor: Array, poner: Callable) -> void:
	var titulo := HBoxContainer.new()
	var l := Label.new()
	l.text = nombre
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.tooltip_text = nota if nota != "" else "Izquierda, arriba, derecha, abajo"
	l.mouse_filter = MOUSE_FILTER_PASS
	titulo.add_child(l)
	var iguales := CheckBox.new()
	iguales.text = "Iguales"
	iguales.button_pressed = valor[0] == valor[1] and valor[1] == valor[2] and valor[2] == valor[3]
	titulo.add_child(iguales)
	_inspector.add_child(titulo)
	var fila := HBoxContainer.new()
	_inspector.add_child(fila)
	var campos: Array[SpinBox] = []
	for i in 4:
		var s := _numero(rango, valor[i])
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.get_line_edit().add_theme_constant_override("minimum_character_width", 2)
		campos.append(s)
		fila.add_child(s)
		s.value_changed.connect(func(v: float) -> void:
			if iguales.button_pressed:
				for otro in campos:
					otro.set_value_no_signal(v)
			poner.call(campos.map(func(x: SpinBox) -> float: return x.value)))


func _mando_textura(nombre: String, valor: String, poner: Callable, prefijo: String) -> void:
	var f := _fila(nombre)
	var o := OptionButton.new()
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	o.clip_text = true
	o.add_item("Ninguna")
	for t in _dentro_de("texturas"):
		if t.get_extension().to_lower() in IMAGENES:
			o.add_item(t)
			if valor == "texturas/" + t:
				o.select(o.item_count - 1)
	var usar := func(t: String) -> void:
		var partes := prefijo.split(".")
		if partes[0] == "cajas":
			_poner_textura("cajas", partes[1], t)
		else:
			poner.call(t)
			_inspeccionar.call_deferred()
	o.item_selected.connect(func(i: int) -> void: usar.call("" if i == 0 else "texturas/" + o.get_item_text(i)))
	f.add_child(o)
	_boton(f, "Traer…", func() -> void:
		_pedir_imagen(func(a: String) -> void:
			var t := traer(a, "texturas")
			if t != "":
				usar.call(t)))
	if valor != "":
		_boton(f, "↻", func() -> void:
			skin.olvidar(valor)
			_vestir()
			_inspeccionar.call_deferred()
			decir("Textura leída otra vez.")).tooltip_text = "Volver a leerla, si la has retocado fuera"


# ---------- Panel izquierdo ----------

func _llenar_arbol() -> void:
	_arbol.clear()
	var raiz := _arbol.create_item()
	for x: Array in [["generar", "Generar"], ["paleta", "Paleta"], ["general", "General"]]:
		_rama(raiz, x[1], [x[0], ""])
	for g: Array in [["cajas", "Cajas y texturas", SkinUI.CAJAS], ["letras", "Letras", SkinUI.LETRAS], ["iconos", "Iconos", SkinUI.ICONOS]]:
		var r := _rama(raiz, g[1], [])
		for c: String in g[2]:
			_rama(r, g[2][c][0], [g[0], c])
	var r := _rama(raiz, "Elementos de «%s»" % Pantalla.PANTALLAS[pantalla.clave][0], [])
	var l := pantalla.elementos()
	l.reverse()
	for e in l:
		var i := _rama(r, e.id + ("  (añadido)" if e.has("nuevo") else "") + ("  · bloqueado" if e.fijo else ""), ["elemento", e.id])
		if not e.visible:
			i.set_custom_color(0, Color(1, 1, 1, 0.35))
	_marcar_arbol()


func _rama(padre: TreeItem, texto: String, dato: Array) -> TreeItem:
	var i := _arbol.create_item(padre)
	i.set_text(0, texto)
	i.set_metadata(0, dato)
	i.set_selectable(0, not dato.is_empty())
	return i


func _marcar_arbol() -> void:
	var i := _arbol.get_root()
	while i:
		if i.get_metadata(0) == tema_actual:
			_arbol.set_block_signals(true)
			i.select(0)
			_arbol.scroll_to_item(i)
			_arbol.set_block_signals(false)
			return
		i = i.get_next_in_tree()


func _al_tocar_arbol() -> void:
	var d: Array = _arbol.get_selected().get_metadata(0)
	tema_actual = d.duplicate()
	if d[0] == "elemento":
		mesa.ids.assign([d[1]])
	else:
		mesa.ids.clear()
	mesa.queue_redraw()
	_inspeccionar()


# ---------- Vista ----------

func ver_pantalla(clave: String) -> void:
	mesa.ids.clear()
	if tema_actual[0] == "elemento":
		tema_actual = ["general", ""]
	pantalla.montar(clave, skin)
	mesa.queue_redraw()
	_llenar_arbol()
	_inspeccionar()


func _colocar() -> void:
	var hueco := _visor.size - Vector2(24, 24)
	var alto := minf(hueco.y, hueco.x / _proporcion)
	var tam := (Vector2(alto * _proporcion, alto) * _zoom).round()
	_lienzo.size = tam
	_lienzo.position = ((_visor.size - tam) / 2.0 + _desplazado).round()
	mesa.queue_redraw()


func _al_visor(ev: InputEvent) -> void:
	var factor := 1.0
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			factor = 1.1
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			factor = 1.0 / 1.1
	elif ev is InputEventMagnifyGesture:
		factor = ev.factor
	elif ev is InputEventPanGesture:
		_desplazado -= ev.delta * 12.0
		_colocar()
	elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		_desplazado += ev.relative
		_colocar()
	if factor != 1.0:
		var antes := _zoom
		_zoom = clampf(_zoom * factor, 0.4, 6.0)
		# El punto bajo el ratón se queda quieto.
		var p := _visor.get_local_mouse_position() - _visor.size / 2.0
		_desplazado = p - (p - _desplazado) * (_zoom / antes)
		_colocar()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	var orden: bool = ev.is_command_or_control_pressed()
	var escribiendo := get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit
	match ev.keycode:
		KEY_S when orden: guardar()
		KEY_Z when orden and not escribiendo: ir(1 if ev.shift_pressed else -1)
		KEY_Y when orden and not escribiendo: ir(1)
		KEY_D when orden: duplicar()
		KEY_DELETE, KEY_BACKSPACE when not escribiendo: borrar()
		KEY_ESCAPE: elegir([])
		_: return
	get_viewport().set_input_as_handled()


# ---------- Montaje ----------

func _tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 13
	for tipo: String in ["Button", "OptionButton", "ColorPickerButton"]:
		for par: Array in [["normal", "#2c323c"], ["hover", "#3a4250"], ["pressed", "#2f6690"], ["disabled", "#22262d"]]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(par[1])
			s.set_corner_radius_all(4)
			s.content_margin_left = 9
			s.content_margin_right = 9
			s.content_margin_top = 4
			s.content_margin_bottom = 4
			t.set_stylebox(par[0], tipo, s)
	for estado: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(estado, "CheckBox", StyleBoxEmpty.new())
	var iconos := SkinUI.new() # las casillas de Godot no se ven sobre un fondo tan oscuro
	iconos.datos = SkinUI.sanear({"iconos": {"casillaSi": {"forma": "cuadro", "color": "#4DB8FF", "tam": 14}, "casillaNo": {"forma": "cuadro", "hueco": true, "color": "#9aa4b2", "tam": 14}}})
	t.set_icon("checked", "CheckBox", iconos.icono("casillaSi"))
	t.set_icon("unchecked", "CheckBox", iconos.icono("casillaNo"))
	t.set_constant("separation", "VBoxContainer", 7)
	var fondo := StyleBoxFlat.new()
	fondo.bg_color = Color("#1b1f26")
	fondo.set_content_margin_all(10)
	t.set_stylebox("panel", "PanelContainer", fondo)
	return t


func _montar() -> void:
	var liso := ColorRect.new()
	liso.color = Color("#111419")
	liso.set_anchors_preset(PRESET_FULL_RECT)
	add_child(liso)
	var todo := VBoxContainer.new()
	todo.set_anchors_preset(PRESET_FULL_RECT)
	todo.add_theme_constant_override("separation", 0)
	add_child(todo)
	_montar_barra(todo)
	var cuerpo := HBoxContainer.new()
	cuerpo.size_flags_vertical = SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 0)
	todo.add_child(cuerpo)

	var izquierda := PanelContainer.new()
	izquierda.custom_minimum_size.x = 210
	cuerpo.add_child(izquierda)
	var pila := VBoxContainer.new()
	izquierda.add_child(pila)
	_arbol = Tree.new()
	_arbol.hide_root = true
	_arbol.size_flags_vertical = SIZE_EXPAND_FILL
	_arbol.item_selected.connect(_al_tocar_arbol)
	pila.add_child(_arbol)
	var mas := MenuButton.new()
	mas.text = "+ Añadir elemento"
	mas.flat = false
	for t: String in Pantalla.TIPOS:
		mas.get_popup().add_item(Pantalla.TIPOS[t])
	mas.get_popup().index_pressed.connect(func(i: int) -> void: anadir(Pantalla.TIPOS.keys()[i]))
	pila.add_child(mas)

	var centro := VBoxContainer.new()
	centro.size_flags_horizontal = SIZE_EXPAND_FILL
	cuerpo.add_child(centro)
	_montar_vista(centro)

	var derecha := PanelContainer.new()
	derecha.custom_minimum_size.x = 380 # lo que pide el panel más ancho: si creciera al elegir algo, movería la pantalla
	cuerpo.add_child(derecha)
	var caja := VBoxContainer.new()
	derecha.add_child(caja)
	_titulo = Label.new()
	_titulo.add_theme_font_size_override("font_size", 16)
	caja.add_child(_titulo)
	var rollo := ScrollContainer.new()
	rollo.size_flags_vertical = SIZE_EXPAND_FILL
	rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(rollo)
	var aire := MarginContainer.new()
	aire.size_flags_horizontal = SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 12)
	rollo.add_child(aire)
	_inspector = VBoxContainer.new()
	aire.add_child(_inspector)
	_montar_dialogos()


func _montar_barra(todo: Control) -> void:
	var marco := PanelContainer.new()
	todo.add_child(marco)
	var b := HFlowContainer.new()
	marco.add_child(b)
	_elegir_skin = OptionButton.new()
	_elegir_skin.tooltip_text = "Skin abierta"
	_elegir_skin.item_selected.connect(func(i: int) -> void:
		var cual := _elegir_skin.get_item_text(i)
		_elegir_skin.select(Array(SkinUI.lista()).find(skin.ruta.get_file()))
		_si_guardado(abrir.bind(cual)))
	b.add_child(_elegir_skin)
	_nombre = LineEdit.new()
	_nombre.custom_minimum_size.x = 140
	_nombre.tooltip_text = "Nombre para mostrar"
	_nombre.text_changed.connect(func(t: String) -> void:
		skin.datos.nombre = t
		_apuntar("nombre"))
	b.add_child(_nombre)
	_guardar = _boton(b, "Guardar", guardar)
	_boton(b, "Guardar como…", func() -> void: _pedir_nombre("Guardar como", guardar_como))
	_boton(b, "Nueva…", func() -> void: _si_guardado(func() -> void: _pedir_nombre("Skin nueva", nueva)))
	b.add_child(VSeparator.new())
	_deshacer = _boton(b, "Deshacer", ir.bind(-1))
	_rehacer = _boton(b, "Rehacer", ir.bind(1))
	var antes := _boton(b, "Ver lo guardado", func() -> void: pass)
	antes.tooltip_text = "Mantén pulsado para comparar"
	antes.button_down.connect(func() -> void:
		var s := SkinUI.new()
		s.ruta = skin.ruta
		s.datos = SkinUI.sanear(JSON.parse_string(_guardado))
		pantalla.montar(pantalla.clave, s))
	antes.button_up.connect(_vestir)
	b.add_child(VSeparator.new())
	_boton(b, "Copiar", func() -> void:
		DisplayServer.clipboard_set(JSON.stringify(skin.datos, "  ", false))
		decir("Copiada como texto. Puedes pegársela a Claude.")).tooltip_text = "Copia la skin como texto"
	_boton(b, "Pegar", func() -> void: pegar(DisplayServer.clipboard_get())).tooltip_text = "Pone una skin copiada como texto"


func _montar_vista(centro: Control) -> void:
	var marco := PanelContainer.new()
	centro.add_child(marco)
	var b := HFlowContainer.new()
	marco.add_child(b)
	var cual := OptionButton.new()
	for c: String in Pantalla.PANTALLAS:
		cual.add_item(Pantalla.PANTALLAS[c][0])
	cual.item_selected.connect(func(i: int) -> void: ver_pantalla(Pantalla.PANTALLAS.keys()[i]))
	b.add_child(cual)
	_probar = _boton(b, "Probar", func() -> void: pass)
	_probar.toggle_mode = true
	_probar.tooltip_text = "Usa la pantalla de verdad: señala, pulsa y arrastra"
	_probar.toggled.connect(func(si: bool) -> void:
		mesa.visible = not si
		if si:
			elegir([])
			pantalla.entrar()
			pantalla.enfocar())
	var forma := OptionButton.new()
	forma.tooltip_text = "Forma de la ventana"
	for p: String in PROPORCIONES:
		forma.add_item(p)
	forma.item_selected.connect(func(i: int) -> void:
		_proporcion = PROPORCIONES.values()[i]
		_colocar())
	b.add_child(forma)
	var detras := OptionButton.new()
	detras.tooltip_text = "Qué hay detrás"
	for t: String in ["Foto del juego", "Negro", "Gris", "Blanco", "Otra imagen…"]:
		detras.add_item(t)
	detras.item_selected.connect(_poner_fondo)
	b.add_child(detras)
	var rejilla := OptionButton.new()
	rejilla.tooltip_text = "A qué se pegan los elementos al moverlos"
	for t: String in ["Imán", "Libre", "Rejilla de 4", "Rejilla de 8", "Rejilla de 16", "Rejilla de 32"]:
		rejilla.add_item(t)
	rejilla.item_selected.connect(func(i: int) -> void:
		mesa.iman = i == 0
		mesa.rejilla = [0.0, 0.0, 4.0, 8.0, 16.0, 32.0][i]
		mesa.queue_redraw())
	b.add_child(rejilla)
	var segura := CheckBox.new()
	segura.text = "Zona segura"
	segura.tooltip_text = "El 90 % central: lo que queda fuera puede perderse en una tele"
	segura.toggled.connect(func(si: bool) -> void:
		mesa.zona_segura = si
		mesa.queue_redraw())
	b.add_child(segura)
	_boton(b, "Ajustar", func() -> void:
		_zoom = 1.0
		_desplazado = Vector2.ZERO
		_colocar()).tooltip_text = "Vuelve a ver la pantalla entera"

	_visor = Control.new()
	_visor.clip_contents = true
	_visor.size_flags_vertical = SIZE_EXPAND_FILL
	_visor.gui_input.connect(_al_visor)
	_visor.resized.connect(_colocar)
	centro.add_child(_visor)
	_lienzo = Control.new()
	_lienzo.mouse_filter = MOUSE_FILTER_PASS
	_lienzo.clip_contents = true
	_visor.add_child(_lienzo)
	_liso = ColorRect.new()
	_liso.color = Color("#33383f")
	_liso.set_anchors_preset(PRESET_FULL_RECT)
	_liso.mouse_filter = MOUSE_FILTER_IGNORE
	_lienzo.add_child(_liso)
	_fondo = TextureRect.new()
	_fondo.set_anchors_preset(PRESET_FULL_RECT)
	_fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fondo.mouse_filter = MOUSE_FILTER_IGNORE
	_lienzo.add_child(_fondo)
	_poner_fondo(0)
	pantalla = Pantalla.new()
	pantalla.clave = "pausa"
	cual.select(Pantalla.PANTALLAS.keys().find("pausa"))
	_lienzo.add_child(pantalla)
	mesa = Mesa.new()
	mesa.pantalla = pantalla
	mesa.set_anchors_preset(PRESET_FULL_RECT)
	mesa.elegido.connect(_al_elegir)
	mesa.movido.connect(_al_mover)
	# La rueda y el botón central, sobre la pantalla, también mueven la vista.
	mesa.gui_input.connect(_al_visor)
	_lienzo.add_child(mesa)

	var pie := PanelContainer.new()
	centro.add_child(pie)
	var lineas := VBoxContainer.new()
	pie.add_child(lineas)
	_lectura = Label.new()
	_lectura.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_lectura.mouse_filter = MOUSE_FILTER_PASS
	_lectura.size_flags_horizontal = SIZE_EXPAND_FILL
	var leer := HBoxContainer.new()
	leer.custom_minimum_size.y = 28
	leer.add_child(_lectura)
	_arreglar = _boton(leer, "Arreglar", func() -> void:
		skin.arreglar_lectura()
		cambio("", true)
		if _arreglar.visible:
			decir("Lo que queda es por la transparencia o la textura de la caja: hazla más opaca o más lisa."))
	_arreglar.tooltip_text = "Aclara u oscurece esas letras hasta que se lean"
	lineas.add_child(leer)
	_aviso = Label.new()
	_aviso.text = ATAJOS
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aviso.modulate.a = 0.75
	_aviso.custom_minimum_size.y = 40 # siempre dos líneas: si cambiara de alto, movería la pantalla
	_aviso.max_lines_visible = 2
	lineas.add_child(_aviso)


func _poner_fondo(i: int) -> void:
	_fondo.visible = i in [0, 4]
	_liso.color = {1: Color.BLACK, 3: Color.WHITE}.get(i, Color("#5a6068"))
	if i == 0:
		_fondo.texture = load(FONDO) if ResourceLoader.exists(FONDO) else null
	elif i == 4:
		_pedir_imagen(func(a: String) -> void:
			var img := Image.load_from_file(a)
			if img and not img.is_empty():
				_fondo.texture = ImageTexture.create_from_image(img))


func _pedir_nombre(titulo: String, hacer: Callable) -> void:
	_dialogo_nombre.title = titulo
	_campo_nombre.text = ""
	_al_nombrar = hacer
	_dialogo_nombre.popup_centered()
	_campo_nombre.grab_focus()


func _montar_dialogos() -> void:
	_archivos = FileDialog.new()
	_archivos.access = FileDialog.ACCESS_FILESYSTEM
	_archivos.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_archivos.use_native_dialog = true
	_archivos.file_selected.connect(func(a: String) -> void: _al_abrir_archivo.call(a))
	add_child(_archivos)
	_dialogo_nombre = ConfirmationDialog.new()
	_dialogo_nombre.min_size = Vector2i(320, 0)
	_dialogo_nombre.cancel_button_text = "Cancelar"
	_campo_nombre = LineEdit.new()
	_campo_nombre.placeholder_text = "Nombre de la skin"
	_dialogo_nombre.add_child(_campo_nombre)
	_dialogo_nombre.register_text_enter(_campo_nombre)
	_dialogo_nombre.confirmed.connect(func() -> void: _al_nombrar.call(_campo_nombre.text))
	add_child(_dialogo_nombre)
	_dialogo_cambios = ConfirmationDialog.new()
	_dialogo_cambios.title = "Cambios sin guardar"
	_dialogo_cambios.dialog_text = "Esta skin tiene cambios sin guardar."
	_dialogo_cambios.ok_button_text = "Guardar"
	_dialogo_cambios.cancel_button_text = "Cancelar"
	_dialogo_cambios.add_button("Descartar", true, "descartar")
	_dialogo_cambios.confirmed.connect(func() -> void:
		guardar()
		if not sin_guardar():
			_despues.call())
	_dialogo_cambios.custom_action.connect(func(_a: StringName) -> void:
		_dialogo_cambios.hide()
		_borrar_borrador()
		_despues.call())
	add_child(_dialogo_cambios)
