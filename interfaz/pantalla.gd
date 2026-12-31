class_name Pantalla
extends Control
## Una pantalla de la interfaz, vestida con una Skin. El juego solo conoce los nombres de los elementos: escucha
## `pulsado` y `cambiado`, y escribe con `poner`. La skin decide cómo se ven y dónde van, así que cambiarla no rompe nada.
##
##   var p := Pantalla.new(); capa.add_child(p); p.montar("pausa", SkinUI.abrir("base"))

signal pulsado(id: String)
signal cambiado(id: String, valor: Variant)

## Alto de referencia: las medidas de los elementos están a 720 de alto y crecen con la ventana.
const ALTO := 720.0
const ANCLAS := {
	"ai": ["Arriba, izquierda", Vector2(0, 0)], "ac": ["Arriba, centro", Vector2(0.5, 0)], "ad": ["Arriba, derecha", Vector2(1, 0)],
	"ci": ["Centro, izquierda", Vector2(0, 0.5)], "cc": ["Centro", Vector2(0.5, 0.5)], "cd": ["Centro, derecha", Vector2(1, 0.5)],
	"bi": ["Abajo, izquierda", Vector2(0, 1)], "bc": ["Abajo, centro", Vector2(0.5, 1)], "bd": ["Abajo, derecha", Vector2(1, 1)],
	"todo": ["Toda la pantalla", Vector2(0, 0)],
}
const TIPOS := {"panel": "Panel", "texto": "Texto", "imagen": "Imagen", "boton": "Botón", "barra": "Barra", "deslizador": "Deslizador", "casilla": "Casilla"}

# Igual que en Skin: [clave, nombre, tipo, rango u opciones, base, nota, tipos de elemento que lo usan].
const ELEMENTO := [
	["texto", "Texto", "texto", 0, "", "", ["texto", "boton", "casilla"]],
	["caja", "Caja", "caja", 0, "panel", "", ["panel"]],
	["letra", "Letra", "letra", 0, "texto", "", ["texto"]],
	["alinea", "Alineación", "lista", {"izquierda": "Izquierda", "centro": "Centro", "derecha": "Derecha"}, "centro", "", ["texto", "boton"]],
	["alineaV", "Alineación vertical", "lista", {"arriba": "Arriba", "centro": "Centro", "abajo": "Abajo"}, "centro", "", ["texto"]],
	["textura", "Imagen", "textura", 0, "", "", ["imagen", "boton"]],
	["encaje", "Encaje", "lista", {"ajustar": "Entera", "cubrir": "Cubrir y recortar", "estirar": "Estirar", "repetir": "Repetir"}, "ajustar", "", ["imagen"]],
	["voltear", "Voltear", "si", 0, false, "", ["imagen"]],
	["valor", "Valor de muestra", "n", [0, 100, 1], 60.0, "", ["barra", "deslizador"]],
	["ancla", "Se sujeta a", "ancla", 0, "cc", "Al cambiar la forma de la ventana, guarda la distancia a ese punto."],
	["x", "X", "n", [-2600, 2600, 1], 0.0],
	["y", "Y", "n", [-1500, 1500, 1], 0.0],
	["w", "Ancho", "n", [4, 2600, 1], 200.0],
	["h", "Alto", "n", [4, 1500, 1], 60.0],
	["giro", "Giro", "n", [-180, 180, 1], 0.0],
	["opacidad", "Opacidad", "n", [0, 1, 0.01], 1.0],
	["tinte", "Tinte", "color", 0, "#ffffff"],
	["orden", "Orden, de atrás a delante", "n", [-500, 1000, 1], 0.0],
	["visible", "Visible", "si", 0, true],
	["fijo", "Bloqueado en el lab", "si", 0, false],
]

const PANTALLAS := {
	"muestra": ["Muestrario", [
		{"id": "panel", "tipo": "panel", "x": -210, "w": 560, "h": 600},
		{"id": "titulo", "tipo": "texto", "letra": "titulo", "texto": "Título", "x": -210, "y": -250, "w": 480, "h": 60},
		{"id": "texto", "tipo": "texto", "texto": "El cable está cortado, y aun así alguien cuelga.", "alinea": "izquierda", "x": -210, "y": -170, "w": 480, "h": 80},
		{"id": "nota", "tipo": "texto", "letra": "nota", "texto": "Una nota pequeña al pie", "alinea": "izquierda", "x": -210, "y": -108, "w": 480, "h": 28},
		{"id": "boton", "tipo": "boton", "texto": "Botón", "x": -330, "y": -50, "w": 230, "h": 48},
		{"id": "encima", "tipo": "boton", "texto": "Señalado", "x": -90, "y": -50, "w": 230, "h": 48, "estado": "hover"},
		{"id": "pulsado", "tipo": "boton", "texto": "Pulsado", "x": -330, "y": 14, "w": 230, "h": 48, "estado": "pressed"},
		{"id": "apagado", "tipo": "boton", "texto": "Desactivado", "x": -90, "y": 14, "w": 230, "h": 48, "estado": "disabled"},
		{"id": "foco", "tipo": "boton", "texto": "Con teclado o mando", "x": -210, "y": 78, "w": 470, "h": 48, "estado": "focus"},
		{"id": "barra", "tipo": "barra", "x": -210, "y": 134, "w": 470, "h": 16},
		{"id": "deslizador", "tipo": "deslizador", "x": -210, "y": 176, "w": 470, "h": 28},
		{"id": "casilla", "tipo": "casilla", "texto": "Marcada", "valor": 100, "x": -330, "y": 232, "w": 230, "h": 40},
		{"id": "casilla2", "tipo": "casilla", "texto": "Sin marcar", "valor": 0, "x": -90, "y": 232, "w": 230, "h": 40},
		{"id": "dialogo", "tipo": "panel", "caja": "dialogo", "x": 330, "y": -130, "w": 400, "h": 200},
		{"id": "nombre", "tipo": "texto", "letra": "nombre", "texto": "Marga", "alinea": "izquierda", "x": 330, "y": -200, "w": 350, "h": 28},
		{"id": "habla", "tipo": "texto", "letra": "habla", "texto": "Aquí no llama nadie desde hace años.", "alinea": "izquierda", "alineaV": "arriba", "x": 330, "y": -110, "w": 350, "h": 130},
		{"id": "placa", "tipo": "panel", "caja": "placa", "x": 330, "y": 40, "w": 400, "h": 60},
		{"id": "aviso", "tipo": "texto", "letra": "placa", "texto": "Pista nueva", "x": 330, "y": 40, "w": 350, "h": 40},
	]],
	"pausa": ["Pausa", [
		{"id": "velo", "tipo": "panel", "caja": "velo", "ancla": "todo", "fijo": true},
		{"id": "panel", "tipo": "panel", "w": 400, "h": 600},
		{"id": "titulo", "tipo": "texto", "letra": "titulo", "texto": "Pausa", "y": -240, "w": 340, "h": 60},
		{"id": "continuar", "tipo": "boton", "texto": "Continuar", "y": -162, "w": 300, "h": 52},
		{"id": "bolsa", "tipo": "boton", "texto": "Bolsa", "y": -98, "w": 300, "h": 52},
		{"id": "guardar", "tipo": "boton", "texto": "Guardar", "y": -34, "w": 300, "h": 52},
		{"id": "cargar", "tipo": "boton", "texto": "Cargar", "y": 30, "w": 300, "h": 52},
		{"id": "ajustes", "tipo": "boton", "texto": "Ajustes", "y": 94, "w": 300, "h": 52},
		{"id": "salir", "tipo": "boton", "texto": "Salir", "y": 158, "w": 300, "h": 52},
		{"id": "nota", "tipo": "texto", "letra": "nota", "texto": "El bosque espera", "y": 236, "w": 340, "h": 56},
	]],
	"partidas": ["Guardar o cargar", [
		{"id": "velo", "tipo": "panel", "caja": "velo", "ancla": "todo", "fijo": true},
		{"id": "panel", "tipo": "panel", "w": 560, "h": 460},
		{"id": "titulo", "tipo": "texto", "letra": "titulo", "texto": "Guardar", "y": -170, "w": 480, "h": 60},
		{"id": "ranura1", "tipo": "boton", "texto": "1 · Pueblo · 30/12 22:50", "y": -92, "w": 480, "h": 52},
		{"id": "ranura2", "tipo": "boton", "texto": "2 · Vacía", "y": -28, "w": 480, "h": 52},
		{"id": "ranura3", "tipo": "boton", "texto": "3 · Vacía", "y": 36, "w": 480, "h": 52},
		{"id": "nota", "tipo": "texto", "letra": "nota", "texto": "Elige dónde guardar", "y": 94, "w": 480, "h": 40},
		{"id": "volver", "tipo": "boton", "texto": "Volver", "y": 160, "w": 260, "h": 52},
	]],
	"bolsa": ["Bolsa", [
		{"id": "velo", "tipo": "panel", "caja": "velo", "ancla": "todo", "fijo": true},
		{"id": "panel", "tipo": "panel", "w": 640, "h": 500},
		{"id": "titulo", "tipo": "texto", "letra": "titulo", "texto": "Bolsa", "y": -190, "w": 560, "h": 60},
		{"id": "lista", "tipo": "texto", "texto": "Llave oxidada\nParaguas", "alinea": "izquierda", "alineaV": "arriba", "x": -143, "y": -10, "w": 270, "h": 280},
		{"id": "lista2", "tipo": "texto", "texto": "Moneda ×3", "alinea": "izquierda", "alineaV": "arriba", "x": 143, "y": -10, "w": 270, "h": 280},
		{"id": "vacia", "tipo": "texto", "texto": "", "y": -10, "w": 560, "h": 60},
		{"id": "volver", "tipo": "boton", "texto": "Volver", "y": 190, "w": 260, "h": 52},
	]],
	"ajustes": ["Ajustes", [
		{"id": "velo", "tipo": "panel", "caja": "velo", "ancla": "todo", "fijo": true},
		{"id": "panel", "tipo": "panel", "w": 560, "h": 460},
		{"id": "titulo", "tipo": "texto", "letra": "titulo", "texto": "Ajustes", "y": -170, "w": 480, "h": 60},
		{"id": "rotulo_musica", "tipo": "texto", "texto": "Música", "alinea": "izquierda", "x": -155, "y": -85, "w": 170, "h": 40},
		{"id": "musica", "tipo": "deslizador", "x": 95, "y": -85, "w": 290, "h": 30},
		{"id": "rotulo_sonidos", "tipo": "texto", "texto": "Sonidos", "alinea": "izquierda", "x": -155, "y": -25, "w": 170, "h": 40},
		{"id": "sonidos", "tipo": "deslizador", "valor": 80, "x": 95, "y": -25, "w": 290, "h": 30},
		{"id": "completa", "tipo": "casilla", "texto": "Pantalla completa", "valor": 100, "y": 45, "w": 480, "h": 44},
		{"id": "volver", "tipo": "boton", "texto": "Volver", "y": 150, "w": 260, "h": 52},
	]],
	"dialogo": ["Diálogo", [
		{"id": "caja", "tipo": "panel", "caja": "dialogo", "ancla": "bd", "x": -28, "y": -28, "w": 860, "h": 160},
		{"id": "retrato", "tipo": "imagen", "ancla": "bd", "x": -640, "y": -28, "w": 286, "h": 320},
		{"id": "nombre", "tipo": "texto", "letra": "nombre", "texto": "Marga", "alinea": "izquierda", "ancla": "bd", "x": -220, "y": -148, "w": 410, "h": 26},
		{"id": "marca", "tipo": "texto", "letra": "nombre", "texto": "F »", "alinea": "derecha", "ancla": "bd", "x": -54, "y": -148, "w": 120, "h": 26},
		{"id": "texto", "tipo": "texto", "letra": "habla", "texto": "El cable está cortado, y aun así alguien cuelga.", "alinea": "izquierda", "alineaV": "arriba", "ancla": "bd", "x": -54, "y": -44, "w": 576, "h": 96},
	]],
	"juego": ["Durante el juego", [
		{"id": "accion", "tipo": "boton", "texto": "F   Mirar", "y": -60, "w": 130, "h": 44},
		{"id": "placa", "tipo": "panel", "caja": "placa", "ancla": "ac", "y": 28, "w": 340, "h": 56},
		{"id": "aviso", "tipo": "texto", "letra": "placa", "texto": "Pista nueva", "ancla": "ac", "y": 38, "w": 300, "h": 36},
	]],
}

var clave := ""
var skin: SkinUI
var k := 1.0

var _nodos := {}
## Lo que ha escrito el juego, para conservarlo al cambiar de skin.
var _valores := {}
var _entrada: Tween


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	resized.connect(rehacer)


func montar(pantalla: String, con: SkinUI) -> void:
	if clave != pantalla:
		_valores.clear()
	clave = pantalla
	skin = con
	rehacer()


## Texto, número (0 a 100), sí o no, o una Texture2D, según el elemento.
func poner(id: String, valor: Variant) -> void:
	_valores[id] = valor
	if _nodos.has(id):
		_escribir(_nodos[id], valor)


func nodo(id: String) -> Control:
	return _nodos.get(id)


## Pone el foco en el primer botón, para teclado y mando.
func enfocar() -> void:
	for e in elementos():
		if e.tipo == "boton" and e.visible and _nodos.has(e.id):
			_nodos[e.id].grab_focus()
			return


# ---------- Elementos ----------

## Los de la pantalla con lo que cambie la skin, y los que añada, de atrás a delante.
func elementos() -> Array[Dictionary]:
	return lista(clave, skin)


static func lista(pantalla: String, con: SkinUI) -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	if not PANTALLAS.has(pantalla):
		return l
	var cambios: Dictionary = con.datos.pantallas.get(pantalla, {})
	var i := 0
	for e: Dictionary in PANTALLAS[pantalla][1]:
		var completo := base(pantalla, i)
		completo.merge(cambios.get("elementos", {}).get(e.id, {}), true)
		l.append(completo)
		i += 1
	for e: Dictionary in cambios.get("nuevos", []):
		var completo := _completar(e)
		completo["nuevo"] = true
		l.append(completo)
	# El orden de Godot no respeta los empates.
	for n in l.size():
		l[n]["_n"] = n
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.orden < b.orden if a.orden != b.orden else a._n < b._n)
	return l


## Un elemento tal como viene de fábrica.
static func base(pantalla: String, indice: int) -> Dictionary:
	var e: Dictionary = PANTALLAS[pantalla][1][indice].duplicate()
	e["orden"] = float(indice * 10)
	return _completar(e)


static func _completar(e: Dictionary) -> Dictionary:
	var d := e.duplicate()
	for a: Array in ELEMENTO:
		if not d.has(a[0]):
			d[a[0]] = a[4]
	return d


static func sanear(x: Dictionary) -> Dictionary:
	var d := {"elementos": {}, "nuevos": []}
	if x.get("elementos") is Dictionary:
		for id: String in x.elementos:
			if x.elementos[id] is Dictionary:
				d.elementos[id] = _filtrar(x.elementos[id])
	if x.get("nuevos") is Array:
		var vistos := {}
		for e: Variant in x.nuevos:
			if e is Dictionary and e.get("id") is String and TIPOS.has(e.get("tipo")) and not vistos.has(e.id):
				vistos[e.id] = true
				var limpio := _filtrar(e)
				limpio["id"] = e.id
				limpio["tipo"] = e.tipo
				d.nuevos.append(limpio)
	return d


static func _filtrar(x: Dictionary) -> Dictionary:
	var d := {}
	for a: Array in ELEMENTO:
		if not x.has(a[0]):
			continue
		var v: Variant = x[a[0]]
		var bien := false
		match a[2]:
			"caja": bien = v is String and SkinUI.CAJAS.has(v)
			"letra": bien = v is String and SkinUI.LETRAS.has(v)
			"ancla": bien = v is String and ANCLAS.has(v)
			_: bien = SkinUI.vale(a, v)
		if bien:
			d[a[0]] = SkinUI._ajustar(a, v)
	return d


## Dónde cae un elemento, en medidas de 720 de alto, para una pantalla de ese tamaño.
static func rect_de(e: Dictionary, pantalla: Vector2) -> Rect2:
	if e.ancla == "todo":
		return Rect2(Vector2.ZERO, pantalla)
	var f: Vector2 = ANCLAS[e.ancla][1]
	var tam := Vector2(e.w, e.h)
	return Rect2(pantalla * f + Vector2(e.x, e.y) - tam * f, tam)


## Lo contrario: qué x, y, w, h dan ese rectángulo con esa ancla.
static func medidas(r: Rect2, ancla: String, pantalla: Vector2) -> Dictionary:
	var f: Vector2 = ANCLAS[ancla][1]
	var p := r.position + r.size * f - pantalla * f
	return {"x": roundf(p.x), "y": roundf(p.y), "w": roundf(r.size.x), "h": roundf(r.size.y)}


## La pantalla en medidas de 720 de alto.
func medida() -> Vector2:
	return size / k


# ---------- Construir ----------

func rehacer() -> void:
	if not skin or clave == "" or size.y < 1.0:
		return
	k = size.y / ALTO
	var foco := ""
	for id: String in _nodos:
		if _nodos[id].has_focus():
			foco = id
	for hijo in get_children():
		remove_child(hijo)
		hijo.queue_free()
	_nodos.clear()
	theme = skin.tema(k)
	texture_filter = TEXTURE_FILTER_NEAREST if skin.datos.general.filtro == "pixel" else TEXTURE_FILTER_LINEAR
	for e in elementos():
		var n := _crear(e)
		add_child(n)
		_nodos[e.id] = n
		var r := rect_de(e, medida())
		n.position = r.position * k
		if n is Label: # con texto, calcularía su alto mínimo antes de saber el ancho y se saldría hacia abajo
			var texto: String = n.text
			n.text = ""
			n.size = r.size * k
			n.text = texto
		else:
			n.size = r.size * k
		n.pivot_offset = n.size / 2.0
		n.rotation_degrees = e.giro
		n.visible = e.visible
		n.modulate = skin.color(e.tinte, e.opacidad)
		if _valores.has(e.id):
			_escribir(n, _valores[e.id])
	if foco != "" and _nodos.has(foco):
		_nodos[foco].grab_focus()


func _crear(e: Dictionary) -> Control:
	match e.tipo:
		"texto":
			var l := Label.new()
			l.theme_type_variation = "Letra" + SkinUI.mayuscula(e.letra)
			l.text = e.texto
			l.uppercase = skin.datos.letras[e.letra].mayusculas
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.horizontal_alignment = {"izquierda": HORIZONTAL_ALIGNMENT_LEFT, "centro": HORIZONTAL_ALIGNMENT_CENTER, "derecha": HORIZONTAL_ALIGNMENT_RIGHT}[e.alinea]
			l.vertical_alignment = {"arriba": VERTICAL_ALIGNMENT_TOP, "centro": VERTICAL_ALIGNMENT_CENTER, "abajo": VERTICAL_ALIGNMENT_BOTTOM}[e.alineaV]
			l.mouse_filter = MOUSE_FILTER_IGNORE
			return l
		"boton":
			var b := Button.new()
			b.set_meta("mayusculas", skin.datos.letras.boton.mayusculas)
			_escribir(b, e.texto)
			b.alignment = {"izquierda": HORIZONTAL_ALIGNMENT_LEFT, "centro": HORIZONTAL_ALIGNMENT_CENTER, "derecha": HORIZONTAL_ALIGNMENT_RIGHT}[e.alinea]
			b.clip_text = true
			if e.textura != "":
				b.icon = skin.textura(e.textura)
				b.expand_icon = true
			_estado(b, e.get("estado", ""))
			b.pressed.connect(func() -> void: pulsado.emit(e.id))
			b.mouse_entered.connect(_crecer.bind(b, true))
			b.mouse_exited.connect(_crecer.bind(b, false))
			return b
		"imagen":
			var t := TextureRect.new()
			t.texture = skin.textura(e.textura)
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = {"ajustar": TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "cubrir": TextureRect.STRETCH_KEEP_ASPECT_COVERED, "estirar": TextureRect.STRETCH_SCALE, "repetir": TextureRect.STRETCH_TILE}[e.encaje]
			if e.encaje == "repetir" and e.textura != "":
				t.texture = skin.textura(e.textura, k)
			t.flip_h = e.voltear
			t.mouse_filter = MOUSE_FILTER_IGNORE
			return t
		"barra":
			var p := ProgressBar.new()
			p.show_percentage = false
			p.value = e.valor
			p.mouse_filter = MOUSE_FILTER_IGNORE
			return p
		"deslizador":
			var s := HSlider.new()
			s.value = e.valor
			s.value_changed.connect(func(v: float) -> void: _apuntar(e.id, v))
			return s
		"casilla":
			var c := CheckBox.new()
			c.text = e.texto
			c.button_pressed = e.valor >= 50.0
			c.toggled.connect(func(v: bool) -> void: _apuntar(e.id, v))
			return c
	var panel := Panel.new()
	panel.theme_type_variation = "Caja" + SkinUI.mayuscula(e.caja)
	# Un velo a toda pantalla no deja pulsar lo que hay detrás.
	panel.mouse_filter = MOUSE_FILTER_STOP if e.ancla == "todo" else MOUSE_FILTER_IGNORE
	return panel


func _apuntar(id: String, valor: Variant) -> void:
	_valores[id] = valor
	cambiado.emit(id, valor)


func _escribir(n: Control, valor: Variant) -> void:
	if n is TextureRect:
		n.texture = valor
	elif n is Range:
		n.set_value_no_signal(float(valor))
	elif n is CheckBox and valor is bool:
		n.set_pressed_no_signal(valor)
	elif n is Button:
		n.text = str(valor).to_upper() if n.get_meta("mayusculas", false) else str(valor)
	elif n is Label:
		n.text = str(valor)


## Deja un botón pintado en un estado, para el muestrario.
func _estado(b: Button, estado: String) -> void:
	if estado == "disabled":
		b.disabled = true
	elif estado in ["hover", "pressed"]:
		b.add_theme_stylebox_override("normal", theme.get_stylebox(estado, "Button"))
		b.add_theme_color_override("font_color", theme.get_color("font_%s_color" % estado, "Button"))
	elif estado == "focus":
		var marca := Panel.new()
		marca.add_theme_stylebox_override("panel", theme.get_stylebox("focus", "Button"))
		marca.set_anchors_preset(PRESET_FULL_RECT)
		marca.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(marca)


func _crecer(b: Button, grande: bool) -> void:
	var hasta: float = skin.datos.general.crece if grande and not b.disabled else 1.0
	if not is_equal_approx(b.scale.x, hasta):
		b.create_tween().set_trans(Tween.TRANS_SINE).tween_property(b, "scale", Vector2.ONE * hasta, 0.12)


func entrar() -> void:
	if _entrada:
		_entrada.kill()
	modulate.a = 1.0
	scale = Vector2.ONE
	position = Vector2.ZERO
	var g: Dictionary = skin.datos.general
	if g.entrada == "ninguna":
		return
	modulate.a = 0.0
	_entrada = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_entrada.tween_property(self, "modulate:a", 1.0, g.tiempo)
	if g.entrada == "subir":
		position.y = 40 * k
		_entrada.tween_property(self, "position:y", 0.0, g.tiempo)
	elif g.entrada == "crecer":
		pivot_offset = size / 2.0
		scale = Vector2.ONE * 0.92
		_entrada.tween_property(self, "scale", Vector2.ONE, g.tiempo)
