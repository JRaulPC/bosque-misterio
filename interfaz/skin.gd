class_name SkinUI
extends RefCounted
## El aspecto de toda la interfaz: paleta, cajas, letras, iconos y, si se quiere, dónde va cada elemento.
## Vive en interfaz/skins/<carpeta>/skin.json, con sus texturas y fuentes al lado. Se diseña en el UI Lab.
## Un color es «#rrggbb» o «@nombre», que lo toma de la paleta.

const CARPETA := "res://interfaz/skins"
const FUENTES := "res://assets/fuentes"

const PALETA := {
	"fondo": ["Fondo", "#1E1710"], "superficie": ["Superficie", "#F2C84B"], "acento": ["Acento", "#F8DD86"],
	"tinta": ["Tinta", "#1E1710"], "suave": ["Tinta suave", "#43331F"], "contraste": ["Tinta sobre fondo", "#F8E7B4"],
	"borde": ["Borde", "#1E1710"],
}

# Cada ajuste es [clave, nombre, tipo, rango u opciones, base, nota]. De estas listas salen los mandos del UI Lab.
# Tipos: n número · si · color · lista · cuatro (izquierda, arriba, derecha, abajo) · textura · fuente · texto
const GENERAL := [
	["filtro", "Texturas al ampliar", "lista", {"suave": "Suaves", "pixel": "Píxel nítido"}, "suave"],
	["entrada", "Al abrir una pantalla", "lista", {"ninguna": "Sin animación", "fundido": "Fundido", "subir": "Sube", "crecer": "Crece"}, "fundido"],
	["tiempo", "Duración, en segundos", "n", [0.05, 1.5, 0.05], 0.25],
	["crece", "El botón crece al señalarlo", "n", [1, 1.3, 0.01], 1.0],
]
const CAJA := [
	["modo", "Relleno", "lista", {"color": "Color", "textura": "Textura", "nada": "Nada"}, "color"],
	["color", "Color", "color", 0, "@superficie"],
	["opacidad", "Opacidad", "n", [0, 1, 0.01], 1.0],
	["radio", "Esquinas redondeadas", "cuatro", [0, 80, 1], [0, 0, 0, 0], "Arriba izq., arriba dcha., abajo dcha., abajo izq."],
	["borde", "Grosor del borde", "cuatro", [0, 24, 1], [0, 0, 0, 0]],
	["bordeColor", "Color del borde", "color", 0, "@borde"],
	["sesgo", "Inclinación", "n", [-0.5, 0.5, 0.01], 0.0],
	["sombra", "Tamaño de la sombra", "n", [0, 60, 1], 0.0],
	["sombraColor", "Color de la sombra", "color", 0, "#000000"],
	["sombraOpacidad", "Opacidad de la sombra", "n", [0, 1, 0.01], 0.35],
	["sombraX", "Sombra, a los lados", "n", [-40, 40, 1], 0.0],
	["sombraY", "Sombra, abajo", "n", [-40, 40, 1], 4.0],
	["textura", "Textura", "textura", 0, ""],
	["corte", "Bordes que no se estiran, en píxeles de la imagen", "cuatro", [0, 512, 1], [0, 0, 0, 0], "Las esquinas quedan intactas y solo se estira el centro."],
	["escala", "Escala de la textura", "n", [0.05, 8, 0.05], 1.0],
	["tinte", "Tinte", "color", 0, "#ffffff"],
	["horizontal", "A lo ancho", "lista", {"estirar": "Estirar", "repetir": "Repetir", "ajustar": "Repetir sin cortar"}, "estirar"],
	["vertical", "A lo alto", "lista", {"estirar": "Estirar", "repetir": "Repetir", "ajustar": "Repetir sin cortar"}, "estirar"],
	["centro", "Dibujar el centro", "si", 0, true],
	["dentro", "Margen interior", "cuatro", [0, 120, 1], [0, 0, 0, 0], "Aire entre el borde y el texto."],
	["fuera", "Sobresale", "cuatro", [0, 80, 1], [0, 0, 0, 0], "Dibuja más allá del elemento sin moverlo."],
]
const SOLO_COLOR := ["color", "radio", "borde", "bordeColor", "sesgo", "sombra", "sombraColor", "sombraOpacidad", "sombraX", "sombraY"]
const SOLO_TEXTURA := ["textura", "corte", "escala", "tinte", "horizontal", "vertical", "centro"]
const LETRA := [
	["fuente", "Fuente", "fuente", 0, "Fraunces.ttf"],
	["cuerpo", "Tamaño", "n", [8, 120, 1], 22.0],
	["grosor", "Grosor", "n", [100, 900, 10], 450.0, "Solo en fuentes variables."],
	["color", "Color", "color", 0, "@tinta"],
	["espacio", "Espacio entre letras", "n", [-4, 20, 0.5], 0.0],
	["interlinea", "Espacio entre líneas", "n", [-10, 40, 1], 6.0],
	["mayusculas", "Mayúsculas", "si", 0, false],
	["contorno", "Contorno", "n", [0, 20, 1], 0.0],
	["contornoColor", "Color del contorno", "color", 0, "@fondo"],
	["sombraOpacidad", "Opacidad de la sombra", "n", [0, 1, 0.01], 0.0],
	["sombraColor", "Color de la sombra", "color", 0, "#000000"],
	["sombraX", "Sombra, a los lados", "n", [-12, 12, 1], 0.0],
	["sombraY", "Sombra, abajo", "n", [-12, 12, 1], 2.0],
]
## Además de lo anterior, solo para la letra de los botones.
const LETRA_BOTON := [
	["colorEncima", "Color al señalarlo", "color", 0, "@contraste"],
	["colorPulsado", "Color al pulsarlo", "color", 0, "@contraste"],
	["colorApagado", "Color desactivado", "color", 0, "@suave"],
]
const ICONO := [
	["textura", "Textura", "textura", 0, ""],
	["tam", "Tamaño", "n", [6, 96, 1], 22.0],
	["forma", "Forma, si no hay textura", "lista", {"circulo": "Círculo", "cuadro": "Cuadrado", "rombo": "Rombo"}, "circulo"],
	["color", "Color", "color", 0, "@tinta"],
	["hueco", "Solo el contorno", "si", 0, false],
]

const CAJAS := {
	"velo": ["Velo sobre el juego", {"color": "@fondo", "opacidad": 0.55}],
	"panel": ["Panel", {"opacidad": 0.98, "radio": [6, 6, 6, 6], "sombra": 18}],
	"dialogo": ["Caja de diálogo", {"opacidad": 0.98}],
	"placa": ["Placa", {"color": "@fondo", "radio": [6, 6, 6, 6]}],
	"boton": ["Botón", {"color": "@acento", "radio": [22, 22, 22, 22], "dentro": [16, 6, 16, 6]}],
	"botonEncima": ["Botón señalado", {"color": "@fondo", "radio": [22, 22, 22, 22], "dentro": [16, 6, 16, 6]}],
	"botonPulsado": ["Botón pulsado", {"color": "@suave", "radio": [22, 22, 22, 22], "dentro": [16, 6, 16, 6]}],
	"botonFoco": ["Botón elegido con teclado o mando", {"modo": "color", "opacidad": 0.0, "borde": [3, 3, 3, 3], "radio": [22, 22, 22, 22]}],
	"botonApagado": ["Botón desactivado", {"color": "@acento", "opacidad": 0.45, "radio": [22, 22, 22, 22], "dentro": [16, 6, 16, 6]}],
	"barra": ["Barra, fondo", {"color": "@tinta", "opacidad": 0.3, "radio": [6, 6, 6, 6]}],
	"barraLlena": ["Barra, relleno", {"color": "@tinta", "radio": [6, 6, 6, 6]}],
	"riel": ["Deslizador, riel", {"color": "@tinta", "opacidad": 0.3, "radio": [4, 4, 4, 4], "dentro": [0, 4, 0, 4]}],
	"rielLleno": ["Deslizador, relleno", {"color": "@tinta", "radio": [4, 4, 4, 4], "dentro": [0, 4, 0, 4]}],
}
const LETRAS := {
	"titulo": ["Título", {"cuerpo": 40, "grosor": 600}],
	"texto": ["Texto", {"cuerpo": 26}],
	"habla": ["Texto del diálogo", {"cuerpo": 26}],
	"nombre": ["Nombre", {"fuente": "Fraunces-Italic.ttf", "cuerpo": 18, "grosor": 500, "mayusculas": true}],
	"nota": ["Nota", {"cuerpo": 16, "color": "@suave"}],
	"placa": ["Texto sobre placa", {"cuerpo": 20, "color": "@contraste"}],
	"boton": ["Botón", {"cuerpo": 20, "grosor": 550}],
}
const ICONOS := {
	"tirador": ["Tirador del deslizador", {}],
	"casillaSi": ["Casilla marcada", {"forma": "cuadro"}],
	"casillaNo": ["Casilla sin marcar", {"forma": "cuadro", "hueco": true}],
}
## Dónde se lee cada letra: [letra, clave del color, caja que tiene detrás].
const LECTURA := [
	["titulo", "color", "panel"], ["texto", "color", "panel"], ["habla", "color", "dialogo"], ["nombre", "color", "dialogo"],
	["nota", "color", "panel"], ["placa", "color", "placa"], ["boton", "color", "boton"],
	["boton", "colorEncima", "botonEncima"], ["boton", "colorPulsado", "botonPulsado"],
]
const CONTRASTE_MINIMO := 7.0

var datos := {}
## Carpeta de la skin, con sus texturas.
var ruta := ""

static var _imagenes := {}
static var _fuentes := {}
var _escaladas := {}


static func abrir(carpeta: String) -> SkinUI:
	var s := SkinUI.new()
	s.ruta = carpeta if carpeta.begins_with("res://") else CARPETA.path_join(carpeta)
	var archivo := s.ruta.path_join("skin.json")
	var leido: Variant = JSON.parse_string(FileAccess.get_file_as_string(archivo)) if FileAccess.file_exists(archivo) else null
	if not leido is Dictionary:
		push_error("No se puede leer la skin %s; se usa la de partida" % archivo)
		leido = {}
	s.datos = sanear(leido)
	return s


static func lista() -> PackedStringArray:
	var l := PackedStringArray()
	for d in DirAccess.get_directories_at(CARPETA):
		if FileAccess.file_exists(CARPETA.path_join(d).path_join("skin.json")):
			l.append(d)
	l.sort()
	return l


func guardar() -> Error:
	DirAccess.make_dir_recursive_absolute(ruta)
	var f := FileAccess.open(ruta.path_join("skin.json"), FileAccess.WRITE)
	if not f:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(datos, "  ", false) + "\n")
	f.close()
	return OK


# ---------- Datos ----------

## Completa lo que falte y descarta lo que no valga, venga de donde venga.
static func sanear(x: Dictionary) -> Dictionary:
	var d := {"nombre": x.nombre if x.get("nombre") is String else "Sin nombre"}
	d["general"] = limpiar(GENERAL, x.get("general"))
	var p: Dictionary = x.paleta if x.get("paleta") is Dictionary else {}
	d["paleta"] = {}
	for c: String in PALETA:
		var v: Variant = p.get(c)
		d.paleta[c] = v if v is String and Color.html_is_valid(v) else PALETA[c][1]
	for g: Array in [["cajas", CAJAS, CAJA], ["letras", LETRAS, LETRA], ["iconos", ICONOS, ICONO]]:
		var de: Dictionary = x[g[0]] if x.get(g[0]) is Dictionary else {}
		d[g[0]] = {}
		for c: String in g[1]:
			var ajustes: Array = g[2] + (LETRA_BOTON if g[0] == "letras" and c == "boton" else [])
			d[g[0]][c] = limpiar(ajustes, de.get(c), g[1][c][1])
	d["pantallas"] = {}
	var pantallas: Dictionary = x.pantallas if x.get("pantallas") is Dictionary else {}
	for c: String in pantallas:
		if pantallas[c] is Dictionary:
			d.pantallas[c] = Pantalla.sanear(pantallas[c])
	return d


static func limpiar(ajustes: Array, x: Variant, base := {}) -> Dictionary:
	var de: Dictionary = x if x is Dictionary else {}
	var d := {}
	for a: Array in ajustes:
		var v: Variant = de.get(a[0])
		if not vale(a, v):
			v = base.get(a[0], a[4])
		d[a[0]] = _ajustar(a, v)
	return d


static func vale(a: Array, v: Variant) -> bool:
	match a[2]:
		"n": return (v is float or v is int) and is_finite(v)
		"si": return v is bool
		"lista": return v is String and a[3].has(v)
		"color": return v is String and (Color.html_is_valid(v) or (v.begins_with("@") and PALETA.has(v.substr(1))))
		"cuatro": return v is Array and v.size() == 4 and v.all(func(n: Variant) -> bool: return n is float or n is int)
		"textura", "fuente": return v is String and not ".." in v and not v.is_absolute_path()
	return v is String


static func _ajustar(a: Array, v: Variant) -> Variant:
	if a[2] == "n":
		return clampf(v, a[3][0], a[3][1])
	if a[2] == "cuatro":
		return v.map(func(n: Variant) -> float: return clampf(n, a[3][0], a[3][1]))
	return v


# ---------- De datos a Godot ----------

func color(v: String, opacidad := 1.0) -> Color:
	var c := Color.html(datos.paleta[v.substr(1)] if v.begins_with("@") else v)
	c.a *= opacidad
	return c


## El Theme de Godot con todo, a escala `k` (1 = ventana de 720 de alto). Sirve también para pantallas hechas a mano:
## las cajas son variaciones de Panel («CajaDialogo») y las letras, de Label («LetraTitulo»).
func tema(k := 1.0) -> Theme:
	var t := Theme.new()
	for c: String in CAJAS:
		var tipo := "Caja" + mayuscula(c)
		t.set_type_variation(tipo, "Panel")
		t.set_stylebox("panel", tipo, caja(c, k))
	for c: String in LETRAS:
		var tipo := "Letra" + mayuscula(c)
		t.set_type_variation(tipo, "Label")
		_letra(t, tipo, datos.letras[c], k)
	for par: Array in [["normal", "boton"], ["hover", "botonEncima"], ["pressed", "botonPulsado"], ["hover_pressed", "botonPulsado"], ["focus", "botonFoco"], ["disabled", "botonApagado"]]:
		t.set_stylebox(par[0], "Button", caja(par[1], k))
		t.set_stylebox(par[0], "CheckBox", StyleBoxEmpty.new() if par[0] != "focus" else caja("botonFoco", k))
	var l: Dictionary = datos.letras.boton
	_letra(t, "Button", l, k)
	for par: Array in [["hover", "colorEncima"], ["pressed", "colorPulsado"], ["hover_pressed", "colorPulsado"], ["focus", "color"], ["disabled", "colorApagado"]]:
		t.set_color("font_%s_color" % par[0], "Button", color(l[par[1]]))
	var texto: Dictionary = datos.letras.texto
	_letra(t, "CheckBox", texto, k)
	for estado: String in ["hover", "pressed", "hover_pressed", "focus"]:
		t.set_color("font_%s_color" % estado, "CheckBox", color(texto.color))
	t.set_constant("h_separation", "CheckBox", roundi(10 * k))
	for n: String in ["checked", "checked_disabled"]:
		t.set_icon(n, "CheckBox", icono("casillaSi", k))
	for n: String in ["unchecked", "unchecked_disabled"]:
		t.set_icon(n, "CheckBox", icono("casillaNo", k))
	t.set_stylebox("background", "ProgressBar", caja("barra", k))
	t.set_stylebox("fill", "ProgressBar", caja("barraLlena", k))
	t.set_stylebox("slider", "HSlider", caja("riel", k))
	for n: String in ["grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(n, "HSlider", caja("rielLleno", k))
	for n: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(n, "HSlider", icono("tirador", k))
	return t


static func mayuscula(c: String) -> String:
	return c.left(1).to_upper() + c.substr(1)


func _letra(t: Theme, tipo: String, l: Dictionary, k: float) -> void:
	t.set_font("font", tipo, fuente(l, k))
	t.set_font_size("font_size", tipo, maxi(1, roundi(l.cuerpo * k)))
	t.set_color("font_color", tipo, color(l.color))
	t.set_constant("line_spacing", tipo, roundi(l.interlinea * k))
	t.set_constant("outline_size", tipo, roundi(l.contorno * k))
	t.set_color("font_outline_color", tipo, color(l.contornoColor))
	t.set_color("font_shadow_color", tipo, color(l.sombraColor, l.sombraOpacidad))
	t.set_constant("shadow_offset_x", tipo, roundi(l.sombraX * k))
	t.set_constant("shadow_offset_y", tipo, roundi(l.sombraY * k))


func fuente(l: Dictionary, k := 1.0) -> Font:
	var v := FontVariation.new()
	v.base_font = _fuente(l.fuente)
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): float(l.grosor)}
	v.spacing_glyph = roundi(l.espacio * k)
	return v


## Una fuente de la skin (fuentes/x.ttf) o, si no, de las del juego.
func _fuente(nombre: String) -> Font:
	var r := ruta.path_join(nombre) if "/" in nombre else FUENTES.path_join(nombre)
	if not _fuentes.has(r):
		var f: Font = null
		if ResourceLoader.exists(r):
			f = load(r)
		elif FileAccess.file_exists(r): # recién copiada: Godot aún no la ha importado
			f = FontFile.new()
			(f as FontFile).data = FileAccess.get_file_as_bytes(r)
		if not f:
			push_warning("Falta la fuente " + r)
			return load(FUENTES.path_join("Fraunces.ttf"))
		_fuentes[r] = f
	return _fuentes[r]


func caja(clave: String, k := 1.0) -> StyleBox:
	var c: Dictionary = datos.cajas[clave]
	var s: StyleBox
	var img := imagen(c.textura) if c.modo == "textura" else null
	if img:
		var st := StyleBoxTexture.new()
		var e: float = c.escala * k
		var lado := Vector2(img.get_size())
		st.texture = textura(c.textura, e)
		# El corte se mide en la imagen original, y nunca deja el centro sin sitio.
		var real := Vector2(st.texture.get_size()) / lado
		var corte: Array = c.corte
		st.texture_margin_left = minf(corte[0], lado.x * 0.49) * real.x
		st.texture_margin_top = minf(corte[1], lado.y * 0.49) * real.y
		st.texture_margin_right = minf(corte[2], lado.x * 0.49) * real.x
		st.texture_margin_bottom = minf(corte[3], lado.y * 0.49) * real.y
		var modos := {"estirar": StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, "repetir": StyleBoxTexture.AXIS_STRETCH_MODE_TILE, "ajustar": StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT}
		st.axis_stretch_horizontal = modos[c.horizontal]
		st.axis_stretch_vertical = modos[c.vertical]
		st.draw_center = c.centro
		st.modulate_color = color(c.tinte, c.opacidad)
		st.expand_margin_left = c.fuera[0] * k
		st.expand_margin_top = c.fuera[1] * k
		st.expand_margin_right = c.fuera[2] * k
		st.expand_margin_bottom = c.fuera[3] * k
		s = st
	elif c.modo == "color":
		var sf := StyleBoxFlat.new()
		sf.bg_color = color(c.color, c.opacidad)
		sf.corner_radius_top_left = roundi(c.radio[0] * k)
		sf.corner_radius_top_right = roundi(c.radio[1] * k)
		sf.corner_radius_bottom_right = roundi(c.radio[2] * k)
		sf.corner_radius_bottom_left = roundi(c.radio[3] * k)
		sf.corner_detail = 12
		sf.border_width_left = roundi(c.borde[0] * k)
		sf.border_width_top = roundi(c.borde[1] * k)
		sf.border_width_right = roundi(c.borde[2] * k)
		sf.border_width_bottom = roundi(c.borde[3] * k)
		sf.border_color = color(c.bordeColor)
		sf.skew = Vector2(c.sesgo, 0)
		sf.shadow_size = roundi(c.sombra * k)
		sf.shadow_color = color(c.sombraColor, c.sombraOpacidad)
		sf.shadow_offset = Vector2(c.sombraX, c.sombraY) * k
		sf.expand_margin_left = c.fuera[0] * k
		sf.expand_margin_top = c.fuera[1] * k
		sf.expand_margin_right = c.fuera[2] * k
		sf.expand_margin_bottom = c.fuera[3] * k
		s = sf
	else:
		s = StyleBoxEmpty.new()
	s.content_margin_left = c.dentro[0] * k
	s.content_margin_top = c.dentro[1] * k
	s.content_margin_right = c.dentro[2] * k
	s.content_margin_bottom = c.dentro[3] * k
	return s


func icono(clave: String, k := 1.0) -> Texture2D:
	var i: Dictionary = datos.iconos[clave]
	var lado := maxi(2, roundi(i.tam * k))
	var img := imagen(i.textura)
	if img:
		return textura(i.textura, float(lado) / maxi(img.get_width(), img.get_height()))
	var c := color(i.color)
	var dibujo := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var r := lado / 2.0
	var grosor := maxf(1.0, lado * 0.12)
	for y in lado:
		for x in lado:
			var p := Vector2(x + 0.5 - r, y + 0.5 - r).abs()
			# Distancia al borde, positiva por dentro.
			var d := r - p.length()
			if i.forma == "cuadro":
				d = r - maxf(p.x, p.y)
			elif i.forma == "rombo":
				d = (r - p.x - p.y) * 0.7071
			var a := clampf(d + 0.5, 0.0, 1.0)
			if i.hueco:
				a *= 1.0 - clampf(d - grosor + 0.5, 0.0, 1.0)
			dibujo.set_pixel(x, y, Color(c, c.a * a))
	return ImageTexture.create_from_image(dibujo)


## La imagen original de una textura de la skin, o null si no hay.
func imagen(nombre: String) -> Image:
	if nombre == "":
		return null
	var r := ruta.path_join(nombre)
	if not _imagenes.has(r):
		var img: Image = null
		if FileAccess.file_exists(r) and OS.has_feature("editor"):
			img = Image.load_from_file(ProjectSettings.globalize_path(r))
		elif ResourceLoader.exists(r):
			img = (load(r) as Texture2D).get_image()
		if img == null or img.is_empty():
			push_warning("Falta la textura " + r)
			return null
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_imagenes[r] = img
	return _imagenes[r]


## La textura a otra escala: así sus bordes crecen con la ventana.
func textura(nombre: String, escala := 1.0) -> Texture2D:
	var img := imagen(nombre)
	if not img:
		return null
	var tam := Vector2i((Vector2(img.get_size()) * escala).round()).clampi(1, 8192)
	var clave := "%s %s %s" % [nombre, tam, datos.general.filtro]
	if not _escaladas.has(clave):
		if _escaladas.size() > 60: # al arrastrar la escala en el lab se piden muchos tamaños
			_escaladas.clear()
		if tam != img.get_size():
			img = img.duplicate()
			img.resize(tam.x, tam.y, Image.INTERPOLATE_NEAREST if datos.general.filtro == "pixel" else Image.INTERPOLATE_LANCZOS)
		_escaladas[clave] = ImageTexture.create_from_image(img)
	return _escaladas[clave]


## Olvida una textura para volver a leerla del disco.
func olvidar(nombre: String) -> void:
	_imagenes.erase(ruta.path_join(nombre))
	_escaladas.clear()


# ---------- Contraste ----------

## Cómo se lee cada letra sobre su caja: [{letra, caja, valor}]. Si la caja deja ver el juego, cuenta el peor fondo posible.
func lectura() -> Array[Dictionary]:
	var l: Array[Dictionary] = []
	for x: Array in LECTURA:
		var tinta := color(datos.letras[x[0]][x[1]])
		var fondo := color_medio(x[2])
		var peor := INF
		for detras: Color in [Color.BLACK, Color.WHITE]:
			var f := detras.blend(fondo)
			peor = minf(peor, contraste(f.blend(tinta), f))
		l.append({"letra": x[0], "color": x[1], "caja": x[2], "valor": peor})
	return l


## Aclara u oscurece las letras que no se leen sobre su caja.
func arreglar_lectura() -> void:
	for x in lectura():
		if x.valor < CONTRASTE_MINIMO:
			var l: Dictionary = datos.letras[x.letra]
			var fondo := color_medio(x.caja)
			# Lo que se transparenta tira del color hacia el juego: se busca con margen.
			l[x.color] = "#" + legible(Color(fondo, 1.0), Color(color(l[x.color]), 1.0), CONTRASTE_MINIMO + 0.8).to_html(false)


func color_medio(clave: String) -> Color:
	var c: Dictionary = datos.cajas[clave]
	if c.modo == "nada":
		return Color.TRANSPARENT
	var img := imagen(c.textura) if c.modo == "textura" else null
	if not img:
		return color(c.color, c.opacidad) if c.modo == "color" else Color.TRANSPARENT
	var mini: Image = img.duplicate()
	mini.resize(1, 1, Image.INTERPOLATE_TRILINEAR if img.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
	return mini.get_pixel(0, 0) * color(c.tinte, c.opacidad)


static func contraste(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


# ---------- Generar ----------

const GENERAR := [
	["tono", "Tono", "n", [0, 360, 1], 45.0],
	["armonia", "Segundo color", "lista", {"mismo": "El mismo tono", "vecino": "Vecino", "opuesto": "Opuesto", "triada": "A un tercio"}, "vecino"],
	["claridad", "Paneles", "lista", {"claros": "Claros", "oscuros": "Oscuros"}, "claros"],
	["viveza", "Viveza", "n", [0, 1, 0.05], 0.6],
	["redondez", "Redondez", "n", [0, 40, 1], 12.0],
	["borde", "Grosor del borde", "n", [0, 12, 1], 0.0],
	["sombra", "Sombra", "n", [0, 40, 1], 12.0],
	["transparencia", "Transparencia de los paneles", "n", [0, 0.6, 0.02], 0.02],
	["botones", "Botones", "lista", {"llenos": "Llenos", "linea": "Solo línea"}, "llenos"],
]


## Cambia la paleta y las formas con unas pocas órdenes. Respeta texturas, letras y posiciones.
func generar(o: Dictionary) -> void:
	var giro: float = {"mismo": 0.0, "vecino": 35.0, "opuesto": 180.0, "triada": 120.0}[o.armonia]
	var h := fposmod(o.tono / 360.0, 1.0)
	var h2 := fposmod((o.tono + giro) / 360.0, 1.0)
	var claros: bool = o.claridad == "claros"
	var v: float = o.viveza
	poner_paleta(
		Color.from_ok_hsl(h, v, 0.8 if claros else 0.17),
		Color.from_ok_hsl(h2, minf(1.0, v * 1.2), 0.87 if claros else 0.76),
		Color.from_ok_hsl(h, v * 0.6, 0.1 if claros else 0.07), o.transparencia)
	for c: String in CAJAS:
		var d: Dictionary = datos.cajas[c]
		if c in ["velo", "barra", "barraLlena", "riel", "rielLleno"]:
			continue
		var r: float = o.redondez
		d.radio = [r, r, r, r]
		if c == "botonFoco":
			continue
		var b: float = o.borde
		if c.begins_with("boton") and o.botones == "linea":
			b = maxf(b, 2.0)
		d.borde = [b, b, b, b]
		if c in ["panel", "dialogo"]:
			d.sombra = o.sombra
			d.opacidad = 1.0 - o.transparencia
	datos.cajas.boton.color = "@superficie" if o.botones == "linea" else "@acento"
	_tintas_del_boton()


## Paleta entera a partir de tres colores; las tintas se calculan para que se lean.
func poner_paleta(superficie: Color, acento: Color, fondo: Color, transparencia := 0.05) -> void:
	var p: Dictionary = datos.paleta
	# Por un panel transparente asoma el juego: se cuenta con lo peor que puede haber detrás.
	var clara := contraste(Color.WHITE, superficie) > contraste(Color.BLACK, superficie)
	var peor := superficie.lerp(Color.WHITE if clara else Color.BLACK, transparencia)
	var tinta := legible(peor, fondo, 9.0)
	p.superficie = "#" + superficie.to_html(false)
	p.acento = "#" + acento.to_html(false)
	p.fondo = "#" + fondo.to_html(false)
	p.tinta = "#" + tinta.to_html(false)
	p.suave = "#" + legible(peor, tinta.lerp(superficie, 0.25), 7.5).to_html(false)
	p.contraste = "#" + legible(fondo, superficie.lightened(0.5), 8.0).to_html(false)
	p.borde = p.acento if superficie.get_luminance() < 0.3 else p.fondo


## `tinta` llevada hacia blanco o negro hasta que se lea sobre `fondo`.
static func legible(fondo: Color, tinta: Color, minimo: float) -> Color:
	var hacia := Color.WHITE if contraste(Color.WHITE, fondo) > contraste(Color.BLACK, fondo) else Color.BLACK
	for i in 21:
		var c := tinta.lerp(hacia, i / 20.0)
		if contraste(c, fondo) >= minimo:
			return c
	return hacia


## Saca superficie, acento y fondo de una imagen.
func paleta_de(img: Image) -> void:
	var m: Image = img.duplicate()
	if m.is_compressed():
		m.decompress()
	m.convert(Image.FORMAT_RGBA8)
	m.resize(48, 48, Image.INTERPOLATE_BILINEAR)
	var cubos := {}
	for y in 48:
		for x in 48:
			var c := m.get_pixel(x, y)
			if c.a > 0.5:
				var q := Vector3i(int(c.r * 7.99), int(c.g * 7.99), int(c.b * 7.99))
				var antes: Array = cubos.get(q, [Color(0, 0, 0, 0), 0])
				cubos[q] = [antes[0] + c, antes[1] + 1]
	if cubos.is_empty():
		return
	var colores: Array[Color] = []
	var pesos: Array[int] = []
	for q: Vector3i in cubos:
		colores.append(cubos[q][0] / cubos[q][1])
		pesos.append(cubos[q][1])
	var comun := colores[pesos.find(pesos.max())]
	var oscuro := colores[0]
	var vivo := colores[0]
	var nota := -1.0
	for i in colores.size():
		if colores[i].get_luminance() < oscuro.get_luminance():
			oscuro = colores[i]
		var n := colores[i].s * colores[i].v * sqrt(pesos[i]) * (0.3 + Vector3(colores[i].r - comun.r, colores[i].g - comun.g, colores[i].b - comun.b).length())
		if n > nota:
			nota = n
			vivo = colores[i]
	# Un color a media luz no deja leer ni en blanco ni en negro: se aclara o se oscurece.
	var sup := comun.lightened(0.45) if comun.get_luminance() > 0.35 else comun.darkened(0.35)
	poner_paleta(sup, vivo.lightened(0.3), oscuro.darkened(0.4))
	_tintas_del_boton()


## Para cada estado del botón, la tinta de la paleta que mejor se lee encima.
func _tintas_del_boton() -> void:
	for par: Array in [["color", "boton"], ["colorEncima", "botonEncima"], ["colorPulsado", "botonPulsado"]]:
		var fondo := color_medio(par[1])
		var mejor := 0.0
		for t: String in ["@tinta", "@contraste", "@fondo"]:
			var c := contraste(color(t), fondo)
			if c > mejor:
				mejor = c
				datos.letras.boton[par[0]] = t
