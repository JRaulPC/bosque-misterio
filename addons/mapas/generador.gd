@tool
class_name GeneradorMapas
extends RefCounted
## Crea un mapa a partir de unos ajustes. Con los mismos ajustes sale siempre el mismo mapa.
##
## generar() lo calcula, dibujar() da una vista desde arriba y crear() lo guarda en archivos nuevos.

## Todo lo que se puede pedir. El panel se construye con esta lista.
const AJUSTES := [
	{clave = "tamano", grupo = "Lugar", titulo = "Metros por los que se camina", desde = 30.0, hasta = 100.0, paso = 2.0, base = 48.0},
	{clave = "semilla", grupo = "Lugar", titulo = "Semilla", desde = 1.0, hasta = 9999.0, paso = 1.0, base = 1.0},
	{clave = "relieve", grupo = "Lugar", titulo = "Relieve", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "agua", grupo = "Agua", titulo = "Agua", opciones = ["ninguna", "charcas", "lago", "rio"], base = "lago"},
	{clave = "agua_tamano", grupo = "Agua", titulo = "Tamaño del agua", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "caminos", grupo = "Caminos", titulo = "Caminos", desde = 0.0, hasta = 3.0, paso = 1.0, base = 1.0},
	{clave = "curvas", grupo = "Caminos", titulo = "Curvas", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "casas", grupo = "Pueblo", titulo = "Casas", desde = 0.0, hasta = 30.0, paso = 1.0, base = 8.0},
	{clave = "reparto", grupo = "Pueblo", titulo = "Dónde", opciones = ["juntas", "camino", "dispersas"], base = "camino"},
	{clave = "luces", grupo = "Pueblo", titulo = "Casas con luz", desde = 0.0, hasta = 8.0, paso = 1.0, base = 3.0},
	{clave = "bosque", grupo = "Bosque", titulo = "Densidad", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "claro", grupo = "Bosque", titulo = "Radio del claro central", desde = 5.0, hasta = 40.0, paso = 1.0, base = 12.0},
	{clave = "arboles", grupo = "Bosque", titulo = "Árboles", varias = ["frondosos", "chopos", "pinos", "secos"], base = ["frondosos", "chopos", "pinos", "secos"]},
	{clave = "flores", grupo = "Detalles", titulo = "Flores", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "setas", grupo = "Detalles", titulo = "Setas", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
	{clave = "piedras", grupo = "Detalles", titulo = "Piedras", desde = 0.0, hasta = 1.0, paso = 0.05, base = 0.5},
]

const ESCENAS := "res://mundo"
const MAPAS := "res://mundo/mapas"
const MODELOS := "res://assets/modelos/%s.glb"
const CASAS := ["casa-rosa", "casa-ocre", "casa-gris", "casa-alta", "casa-malva", "casa-paja", "casa-ladrillo", "casa-verde", "casa-salmon", "casa-arcilla", "casa-cerrada", "casa-alta-cerrada"]
const NIVEL := -0.32
## Bosque que rodea la zona por la que se camina, para que no se vea el final.
const MARGEN := 31
## Hacia la cámara.
const FRENTE := Vector2(0.7071, 0.7071)
const LEJOS := 99.0

## Copias por casilla con el ajuste al máximo. `ajuste` es el que las regula; sin él, van fijas.
const PLANTAS := [
	{nombre = "Sauces", modelos = ["sauce"], zona = Sembrado.Zona.ORILLA, por = 0.03, escala = Vector2(0.8, 1.05), separacion = 3.0, mece = 0.03, choca = true, ajuste = "bosque"},
	{nombre = "ChoposOrilla", modelos = ["chopo-ribera"], zona = Sembrado.Zona.ORILLA, por = 0.06, escala = Vector2(0.8, 1.15), separacion = 1.3, mece = 0.03, choca = true, ajuste = "bosque"},
	{nombre = "Frondosos", arbol = "frondosos", peso = 0.25, modelos = ["arbol-verde", "arbol-otono", "arbol-claro", "arbol-flor"], escala = Vector2(0.75, 1.35), mece = 0.025},
	{nombre = "Chopos", arbol = "chopos", peso = 0.15, modelos = ["chopo", "chopo-oscuro"], escala = Vector2(0.9, 1.5), mece = 0.03},
	{nombre = "Pinos", arbol = "pinos", peso = 0.55, modelos = ["pino", "pino-alto", "pino-ancho"], escala = Vector2(0.85, 1.75), mece = 0.022},
	{nombre = "Secos", arbol = "secos", peso = 0.05, modelos = ["arbol-seco"], escala = Vector2(0.8, 1.3), mece = 0.008},
	{nombre = "Hierba", modelos = ["hierba"], por = 0.17, escala = Vector2(0.6, 1.4), mece = 0.12},
	{nombre = "Arbustos", modelos = ["arbusto-rosa", "arbusto-malva", "arbusto-crema"], por = 0.04, escala = Vector2(0.6, 1.3), hundir = 0.15, mece = 0.02},
	{nombre = "Flores", modelos = ["flores-rojas", "flores-malva", "flores-crema", "flores-rosa"], por = 0.36, escala = Vector2(0.8, 1.7), hundir = 0.05, mece = 0.08, ajuste = "flores"},
	{nombre = "Setas", modelos = ["seta"], por = 0.03, escala = Vector2(0.8, 1.5), hundir = 0.05, mece = 0.0, ajuste = "setas"},
	{nombre = "Piedras", modelos = ["piedra"], por = 0.03, escala = Vector2(0.4, 1.5), hundir = 0.2, mece = 0.0, ajuste = "piedras"},
	{nombre = "Juncos", modelos = ["juncos"], zona = Sembrado.Zona.ORILLA, por = 1.5, escala = Vector2(0.7, 1.3), hundir = 0.3, mece = 0.1},
	{nombre = "Nenufares", modelos = ["nenufar-rosa", "nenufar", "nenufar-crema", "nenufar-claro"], zona = Sembrado.Zona.AGUA, por = 0.6, escala = Vector2(0.6, 1.2), hundir = 0.0, mece = 0.0},
]

var ajustes: Dictionary
var mapa := Mapa.new()
## Cada casa: modelo, lugar (Vector2), giro y luz.
var casas: Array[Dictionary] = []

var _azar := RandomNumberGenerator.new()
var _radio := 0.0
var _agua := PackedFloat32Array() # metros hasta la orilla en cada esquina; dentro del agua, negativo
var _camino := PackedFloat32Array() # metros hasta el camino más cercano en cada esquina
var _lineas: Array[PackedVector2Array] = []
var _lagos: Array[Dictionary] = []
var _rio := PackedVector2Array()


## Completa lo que falte y descarta lo que no valga.
static func sanear(datos: Dictionary) -> Dictionary:
	var d := {}
	for a: Dictionary in AJUSTES:
		var v: Variant = datos.get(a.clave, a.base)
		if a.has("opciones"):
			d[a.clave] = v if v in a.opciones else a.base
		elif a.has("varias"):
			d[a.clave] = a.varias.filter(func(o: String) -> bool: return o in v) if v is Array else a.base.duplicate()
		else:
			d[a.clave] = clampf(snappedf(float(v), a.paso), a.desde, a.hasta) if v is float or v is int else a.base
	return d


static func generar(datos: Dictionary) -> GeneradorMapas:
	var g := GeneradorMapas.new()
	g.ajustes = sanear(datos)
	g._generar()
	return g


func _generar() -> void:
	_azar.seed = int(ajustes.semilla)
	_radio = ajustes.tamano / 2.0
	mapa.tamano = int(ajustes.tamano) + MARGEN * 2
	mapa.semilla = int(ajustes.semilla)
	mapa.nivel_agua = NIVEL
	_poner_agua()
	_poner_caminos()
	_poner_casas()
	_poner_alturas()
	_poner_capas()


# --- Agua y caminos

func _poner_agua() -> void:
	_agua.resize((mapa.tamano + 1) * (mapa.tamano + 1))
	_agua.fill(LEJOS)
	var cuanta: float = ajustes.agua_tamano
	match ajustes.agua:
		"lago":
			var ancho := lerpf(4.5, _radio * 0.62, cuanta)
			var fondo := ancho * 0.6
			_lagos.append({centro = _girar(_azar.randf_range(-0.3, 0.3) * _radio, fondo * 1.12 + 5.5), radios = Vector2(ancho, fondo), onda = _azar.randf() * TAU})
		"charcas":
			for intento in 80:
				if _lagos.size() >= 5:
					break
				var r := lerpf(1.6, 4.5, cuanta) * _azar.randf_range(0.75, 1.25)
				var c := Vector2.from_angle(_azar.randf() * TAU) * _azar.randf_range(r + 5.5, maxf(r + 6.0, _radio - r))
				if _lagos.all(func(l: Dictionary) -> bool: return c.distance_to(l.centro) > r + l.radios.x + 4.0):
					_lagos.append({centro = c, radios = Vector2(r, r * 0.8), onda = _azar.randf() * TAU})
		"rio":
			var medio := lerpf(1.6, 5.0, cuanta)
			_rio = _linea(_azar.randf_range(-0.5, 0.5), medio + 7.0, 0.6)
			_lineas_a_campo([_rio], medio + 9.0, _agua)
			for k in _agua.size():
				if _agua[k] < LEJOS:
					_agua[k] -= medio
	if not _lagos.is_empty():
		for k in _agua.size():
			_agua[k] = _hasta_lagos(_punto(k))


func _poner_caminos() -> void:
	_camino.resize(_agua.size())
	_camino.fill(LEJOS)
	for i in int(ajustes.caminos):
		var l := _linea([0.0, 1.35, 0.7][i] + _azar.randf_range(-0.25, 0.25), 0.0, ajustes.curvas)
		_lineas.append(_rodear(l))
	_lineas_a_campo(_lineas, 9.0, _camino)
	if not _rio.is_empty() and not _se_cruza():
		_lineas_a_campo([_vado()], 9.0, _camino)


## Si algún camino pasa al otro lado del río dentro de la zona por la que se camina.
func _se_cruza() -> bool:
	for l in _lineas:
		for p in l:
			if p.length() < _radio - 4.0 and _en(_agua, p) < -1.0:
				# Tiene que salir por la otra orilla, no solo rozarlo.
				var otra := p + p.normalized() * 1.0
				while _en(_agua, otra) < 0.5 and otra.length() < _radio:
					otra += p.normalized() * 0.5
				if otra.length() < _radio - 2.0 and _en(_camino, otra) < 5.0:
					return true
	return false


## Paso corto por el punto del río más cercano al centro, para que nunca quede una orilla aislada.
func _vado() -> PackedVector2Array:
	var cerca := _rio[0]
	for p in _rio:
		if p.length() < cerca.length():
			cerca = p
	var dir := cerca.normalized()
	var medio := lerpf(1.6, 5.0, ajustes.agua_tamano) + 1.5
	var l := PackedVector2Array()
	for i in int(medio * 4.0) + 1:
		l.append(cerca + dir * (i * 0.5 - medio))
	return l


## Línea de lado a lado del mapa, con un punto cada medio metro. Con giro 0 va de izquierda a derecha en pantalla.
func _linea(giro: float, aparte: float, curvas: float) -> PackedVector2Array:
	var dir := _girar(1.0, 0.0).rotated(giro)
	var lado := Vector2(-dir.y, dir.x)
	if lado.dot(FRENTE) < 0.0:
		lado = -lado
	var onda := _azar.randf_range(0.09, 0.15)
	var otra := _azar.randf_range(0.04, 0.07)
	var signo := 1.0 if _azar.randf() < 0.5 else -1.0
	var l := PackedVector2Array()
	var largo := mapa.tamano * 0.75
	for i in int(largo * 4.0):
		var s := i * 0.5 - largo
		l.append(dir * s + lado * (aparte + signo * curvas * (sin(s * onda) * 3.0 + sin(s * otra) * 4.0)))
	return l


## Aparta un camino de los lagos, siempre por el lado del centro. Los ríos los cruza por un vado.
func _rodear(l: PackedVector2Array) -> PackedVector2Array:
	if _lagos.is_empty():
		return l
	var dir := (l[l.size() - 1] - l[0]).normalized()
	var lado := Vector2(-dir.y, dir.x)
	for i in l.size():
		for lago: Dictionary in _lagos:
			var hacia := lado if lado.dot(-lago.centro) >= 0.0 else -lado
			for paso in 160:
				if _hasta_lago(l[i], lago) >= 3.2:
					break
				l[i] += hacia * 0.5
	for vez in 4:
		var suave := l.duplicate()
		for i in range(3, l.size() - 3):
			suave[i] = (l[i - 3] + l[i - 1] + l[i] + l[i + 1] + l[i + 3]) / 5.0
		l = suave
	var seguida := PackedVector2Array()
	for i in l.size() - 1:
		var n := maxi(1, ceili(l[i].distance_to(l[i + 1]) / 0.6))
		for k in n:
			seguida.append(l[i].lerp(l[i + 1], float(k) / n))
	return seguida


## Apunta en cada esquina cercana la distancia a las líneas.
func _lineas_a_campo(lineas: Array[PackedVector2Array], alcance: float, campo: PackedFloat32Array) -> void:
	var n := mapa.tamano + 1
	var medio := mapa.tamano / 2.0
	for l in lineas:
		for p in l:
			for j in range(maxi(0, ceili(p.y + medio - alcance)), mini(n, floori(p.y + medio + alcance) + 1)):
				for i in range(maxi(0, ceili(p.x + medio - alcance)), mini(n, floori(p.x + medio + alcance) + 1)):
					var d := Vector2(i - medio, j - medio).distance_to(p)
					if d < campo[j * n + i]:
						campo[j * n + i] = d


func _hasta_lagos(p: Vector2) -> float:
	var d := LEJOS
	for l: Dictionary in _lagos:
		d = minf(d, _hasta_lago(p, l))
	return d


func _hasta_lago(p: Vector2, l: Dictionary) -> float:
	var q: Vector2 = p - l.centro
	q = Vector2((q.x - q.y) * 0.7071, (q.x + q.y) * 0.7071) / l.radios
	var a := q.angle()
	return (q.length() * (1.0 + sin(a * 3 + l.onda) * 0.07 + sin(a * 5) * 0.04) - 1.0) * l.radios.y


# --- Casas

func _poner_casas() -> void:
	var modelos := CASAS.duplicate()
	for i in range(modelos.size() - 1, 0, -1):
		var k := _azar.randi() % (i + 1)
		var m: String = modelos[i]
		modelos[i] = modelos[k]
		modelos[k] = m
	var pedidas := int(ajustes.casas)
	var reparto: String = ajustes.reparto
	if reparto == "camino" and _lineas.is_empty():
		reparto = "juntas"
	var intentos := pedidas * 80
	for intento in intentos:
		if casas.size() >= pedidas:
			break
		var p := _sitio_casa(reparto, float(intento) / intentos)
		if not _cabe_casa(p):
			continue
		casas.append({modelo = modelos[casas.size() % modelos.size()], lugar = p, giro = _azar.randf_range(-0.4, 0.4), luz = false})
	# Se alumbran las más cercanas al centro.
	var cerca := casas.duplicate()
	cerca.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.lugar.length() < b.lugar.length())
	for i in mini(int(ajustes.luces), cerca.size()):
		cerca[i].luz = true


func _sitio_casa(reparto: String, avance: float) -> Vector2:
	match reparto:
		"juntas": # el corro se abre según se llena
			return Vector2.from_angle(_azar.randf() * TAU) * _azar.randf_range(6.0, lerpf(9.0, _radio - 2.0, avance))
		"camino":
			var l := _lineas[_azar.randi() % _lineas.size()]
			var i := _azar.randi_range(1, l.size() - 2)
			var dir := (l[i + 1] - l[i - 1]).normalized()
			return l[i] + Vector2(-dir.y, dir.x) * _azar.randf_range(4.2, 5.6) * (1.0 if _azar.randf() < 0.5 else -1.0)
	return Vector2.from_angle(_azar.randf() * TAU) * sqrt(_azar.randf()) * (_radio - 2.0)


func _cabe_casa(p: Vector2) -> bool:
	if p.length() < 5.5 or p.length() > _radio - 1.0 or _en(_agua, p) < 4.3 or _en(_camino, p) < 3.6:
		return false
	# Delante del centro taparía al personaje.
	var frente := p.dot(FRENTE)
	if frente > 0.0 and frente < 11.0 and absf(p.x - p.y) * 0.7071 < 4.5:
		return false
	return casas.all(func(c: Dictionary) -> bool: return p.distance_to(c.lugar) > 5.6)


# --- Terreno

func _poner_alturas() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = mapa.semilla
	ruido.frequency = 0.022
	ruido.fractal_octaves = 2
	var claro: float = ajustes.claro
	var llano := PackedFloat32Array()
	llano.resize(_agua.size())
	llano.fill(1.0)
	var n := mapa.tamano + 1
	var medio := mapa.tamano / 2.0
	for c in casas:
		for j in range(maxi(0, floori(c.lugar.y + medio) - 9), mini(n, floori(c.lugar.y + medio) + 10)):
			for i in range(maxi(0, floori(c.lugar.x + medio) - 9), mini(n, floori(c.lugar.x + medio) + 10)):
				llano[j * n + i] *= smoothstep(3.6, 8.5, Vector2(i - medio, j - medio).distance_to(c.lugar))
	mapa.alturas.resize(_agua.size())
	for k in _agua.size():
		var p := _punto(k)
		var alto: float = ruido.get_noise_2dv(p) * 7.0 * ajustes.relieve
		alto *= llano[k] * smoothstep(claro * 0.4, claro * 1.1 + 4.0, p.length()) * smoothstep(1.5, 6.0, _camino[k]) * smoothstep(1.0, 7.0, _agua[k])
		# Donde un camino cruza un río, el fondo sube: un vado.
		mapa.alturas[k] = alto - 1.3 * (1.0 - smoothstep(-1.2, 0.8, _agua[k])) * smoothstep(1.7, 3.0, _camino[k])


func _poner_capas() -> void:
	var ruido := FastNoiseLite.new()
	ruido.seed = mapa.semilla + 1
	ruido.frequency = 0.09
	var total := mapa.tamano * mapa.tamano
	mapa.suelo.resize(total)
	mapa.plantas.resize(total)
	mapa.paso.resize(total)
	var onda := _azar.randf() * TAU
	for c in total:
		var p := mapa.esquina(c) + Vector2.ONE * 0.5
		var agua := _en(_agua, p)
		var camino := _en(_camino, p)
		var suelo := Mapa.Suelo.PRADO if ruido.get_noise_2dv(p) > 0.12 else Mapa.Suelo.HIERBA
		if camino < 1.5:
			suelo = Mapa.Suelo.TIERRA
		elif agua < 0.9:
			suelo = Mapa.Suelo.FONDO
		elif agua < 1.7:
			suelo = Mapa.Suelo.ORILLA
		mapa.suelo[c] = suelo
		var planta := Mapa.Planta.CLARO
		if camino < 1.7:
			planta = Mapa.Planta.NADA
		elif agua < -0.9:
			planta = Mapa.Planta.AGUA
		elif agua < -0.3:
			planta = Mapa.Planta.NADA
		elif agua < 1.0:
			planta = Mapa.Planta.ORILLA
		elif camino > 2.6 and agua > 1.3 and _hay_bosque(p, onda):
			planta = Mapa.Planta.BOSQUE
		mapa.plantas[c] = planta
		mapa.paso[c] = 1 if p.length() < _radio else 0


## Un árbol tapa unos 9 m por detrás: no se ponen donde esconderían el claro o el agua.
func _hay_bosque(p: Vector2, onda: float) -> bool:
	for d: float in [0.0, 3.0, 6.0, 9.0]:
		var q := p - FRENTE * d
		if q.length() < ajustes.claro * (1.0 + 0.15 * sin(q.angle() * 3.0 + onda)):
			return false
		if d < 7.0 and _en(_agua, q) < 0.0:
			return false
	return true


## De metros en pantalla (derecha, hacia la cámara) a metros del mapa.
func _girar(derecha: float, frente: float) -> Vector2:
	return Vector2(derecha + frente, frente - derecha) * 0.7071


func _punto(k: int) -> Vector2:
	var n := mapa.tamano + 1
	return Vector2(k % n, floori(float(k) / n)) - Vector2.ONE * mapa.tamano / 2.0


## Valor de un campo en la esquina más cercana, o la media de las cuatro en el centro de una casilla.
func _en(campo: PackedFloat32Array, p: Vector2) -> float:
	var n := mapa.tamano + 1
	var i := clampi(floori(p.x + mapa.tamano / 2.0), 0, mapa.tamano - 1)
	var j := clampi(floori(p.y + mapa.tamano / 2.0), 0, mapa.tamano - 1)
	var a := j * n + i
	return (campo[a] + campo[a + 1] + campo[a + n] + campo[a + n + 1]) / 4.0


# --- Vista previa

## El mapa desde arriba, girado como lo ve la cámara.
func dibujar(lado := 256) -> Image:
	var colores := {
		Mapa.Suelo.HIERBA: Color("#456640"), Mapa.Suelo.PRADO: Color("#6d8447"), Mapa.Suelo.TIERRA: Color("#a08660"),
		Mapa.Suelo.ORILLA: Color("#8a8058"), Mapa.Suelo.FONDO: Color("#3f7f9c"),
	}
	var im := Image.create(lado, lado, false, Image.FORMAT_RGB8)
	im.fill(Color("#1d2630"))
	var metros: float = ajustes.tamano + 16.0
	for y in lado:
		for x in lado:
			var p := _girar((float(x) / lado - 0.5) * metros, (float(y) / lado - 0.5) * metros)
			var c := mapa.casilla(p.x, p.y)
			if c < 0:
				continue
			var color: Color = colores[mapa.suelo[c]]
			if mapa.plantas[c] == Mapa.Planta.BOSQUE:
				color = color.lerp(Color("#16301f"), 0.25 + 0.6 * ajustes.bosque)
			color = color.lightened(clampf(mapa.alturas[c + floori(float(c) / mapa.tamano)] * 0.08, 0.0, 0.3))
			if mapa.paso[c] == 0:
				color = color.darkened(0.45)
			for k in casas:
				if p.distance_to(k.lugar) < 2.3:
					color = Color("#ffd070") if k.luz else Color("#b5533c")
			if p.length() < 0.9:
				color = Color.WHITE
			im.set_pixel(x, y, color)
	return im


# --- Escena

## Guarda el mapa en archivos nuevos y devuelve la ruta de la escena, o "" si no se ha podido.
func crear(nombre: String) -> String:
	var base := nombre.strip_edges().to_lower().replace(" ", "-").validate_filename()
	for par: String in ["áa", "ée", "íi", "óo", "úu", "üu", "ñn"]:
		base = base.replace(par[0], par[1])
	if base == "":
		base = "mapa"
	var libre := base
	var n := 2
	while FileAccess.file_exists("%s/%s.tscn" % [ESCENAS, libre]) or FileAccess.file_exists("%s/%s.res" % [MAPAS, libre]) or FileAccess.file_exists("%s/%s.json" % [MAPAS, libre]):
		libre = "%s-%d" % [base, n]
		n += 1
	var ruta_mapa := "%s/%s.res" % [MAPAS, libre]
	var ruta := "%s/%s.tscn" % [ESCENAS, libre]
	if ResourceSaver.save(mapa, ruta_mapa, ResourceSaver.FLAG_COMPRESS) != OK:
		return ""
	mapa.take_over_path(ruta_mapa)
	var raiz := _montar(libre.replace("-", " ").capitalize().replace(" ", ""))
	var escena := PackedScene.new()
	var bien := escena.pack(raiz) == OK and ResourceSaver.save(escena, ruta) == OK
	raiz.free()
	if not bien:
		return ""
	var receta := FileAccess.open("%s/%s.json" % [MAPAS, libre], FileAccess.WRITE)
	if receta:
		receta.store_string(JSON.stringify(ajustes, "  ", false) + "\n")
	return ruta


func _montar(nombre: String) -> Node3D:
	var raiz: Node3D = (load("res://addons/mapas/plantilla.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	raiz.scene_file_path = ""
	raiz.name = nombre
	(raiz.get_node("Terreno") as Terreno).mapa = mapa
	(raiz.get_node("Caminante") as Node3D).position = Vector3(0, mapa.altura(0, 0) + 0.05, 0)
	var ocupado: Array[Vector3] = []
	for i in casas.size():
		var c := casas[i]
		var casa: Node3D = (load(MODELOS % c.modelo) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		casa.position = Vector3(c.lugar.x, mapa.altura(c.lugar.x, c.lugar.y), c.lugar.y)
		casa.rotation.y = c.giro
		casa.add_to_group("solido", true)
		_colgar(raiz, "Pueblo", casa, "Casa%d" % (i + 1))
		ocupado.append(Vector3(c.lugar.x, c.lugar.y, 2.9))
		if c.luz:
			var luz := Lampara.new()
			luz.position = casa.position + Vector3(1.0, 1.6, 2.5).rotated(Vector3.UP, c.giro)
			luz.light_color = Color(1, 0.72157, 0.4)
			luz.light_energy = 9.0
			luz.omni_range = 9.0
			luz.omni_attenuation = 1.4
			_colgar(raiz, "Luces", luz, "LuzCasa%d" % (i + 1))
	_plantar(raiz, ocupado)
	return raiz


func _plantar(raiz: Node3D, ocupado: Array[Vector3]) -> void:
	var pesos := 0.0
	for t: Dictionary in PLANTAS:
		if t.get("arbol") in ajustes.arboles:
			pesos += t.peso
	var troncos: Array[Vector2] = []
	for i in PLANTAS.size():
		var t: Dictionary = PLANTAS[i]
		var s := Sembrado.new()
		s.modelos.assign(t.modelos.map(func(m: String) -> PackedScene: return load(MODELOS % m)))
		s.escala = t.escala
		s.mece = t.mece
		s.hundir = t.get("hundir", 0.1)
		s.separacion = t.get("separacion", 0.0)
		s.choca = t.get("choca", false)
		s.zona = t.get("zona", Sembrado.Zona.CLARO)
		s.entre = Vector2(1.5, _radio + 4.0)
		s.semilla = mapa.semilla * 20 + i
		var por: float = t.get("por", 0.0) * (ajustes[t.ajuste] if t.has("ajuste") else 1.0)
		if t.has("arbol"):
			s.zona = Sembrado.Zona.BOSQUE
			s.entre = Vector2(0, _radio + 24.0)
			s.separacion = 1.7
			s.choca = true
			por = 0.15 * ajustes.bosque * t.peso / pesos if t.arbol in ajustes.arboles else 0.0
		elif s.zona == Sembrado.Zona.AGUA and ajustes.agua == "rio":
			por *= 0.2
		s.cantidad = roundi(s.casillas(mapa).size() * por)
		if s.cantidad == 0:
			s.free()
			continue
		s.puestos = s.buscar(mapa, ocupado, troncos)
		if s.separacion > 0.0:
			troncos.append_array(s.sitios())
		_colgar(raiz, "Plantas", s, t.nombre)


func _colgar(raiz: Node, padre: String, nodo: Node, nombre: String) -> void:
	nodo.name = nombre
	raiz.get_node(padre).add_child(nodo)
	nodo.owner = raiz
