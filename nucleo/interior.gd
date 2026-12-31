@tool
class_name Interior
extends Node3D
## El interior de una casa, construido a partir de su tipo y su semilla con el mismo `PlanoCasa` que el exterior.
##
## Va en una escena aparte y más grande que por fuera (`K` veces, en planta y en altura): a tamaño real no cabrían
## muebles ni personaje. Los muebles son hijos normales que se colocan a mano; el suelo de cada piso está en un sitio
## fijo: `suelo_de(estancia)` y `pisos_y`. Dentro de `Muebles`, los de otro piso se esconden solos.
## Muros, techos, huecos y escaleras son hijos internos: no se guardan y se rehacen al cambiar una propiedad.
##
## Al jugar, solo se ve el piso en el que se está. En isométrica los muros que quedan entre la cámara y la
## habitación se cortan a `CORTE` m y el techo no se dibuja; en primera persona se ve todo.
## La textura de cada cara viaja en el alfa del color, como en `Casa`.

## Un lado de una estancia: N es -z, S es +z (la fachada), E es +x y W es -x.
enum Lado { N, S, E, W }

## Cuánto más grande es por dentro que por fuera, en planta y en altura. Con 1,5 el muro más bajo (la choza) mide 2,4 m.
const K := 1.5
const MURO := 0.3
const LOSA := 0.25
## Altura a la que se cortan los muros que dan a la cámara.
const CORTE := 0.55
## Cuánto más ancha es una puerta por dentro (con su marco), y el hueco de una ventana.
const PUERTA_K := 1.15
const VENTANA := Vector2(1.0, 1.1)
const PASO_ALTO := 2.2
const PELDANO := 0.19
## Un muro está «cerca» de la cámara si su normal mira hacia ella más que esto.
const CERCA := 0.2
## Metros de alto que se ven al entrar, si el zoom lo permite.
const ZOOM := 13.0
## Un mueble de `Muebles` corta el paso salvo que sea del grupo `pasable`, mida menos de `PEQUENO` m por cada lado de la
## base o menos de `FINO` de alto, o su base quede a más de `ALZADO` m del suelo (algo colgado o puesto sobre otra cosa).
const PEQUENO := 0.4
const FINO := 0.2
const ALZADO := 0.3
## Radio con que se aparta del personaje de un mueble: el de su cuerpo.
const RADIO := 0.3
const NORMALES := [Vector2(0, -1), Vector2(0, 1), Vector2(1, 0), Vector2(-1, 0)]
const LISA := Casa.Textura.LISA
const SILLERIA := Casa.Textura.SILLERIA
const LADRILLO := Casa.Textura.LADRILLO
const TABLAS := Casa.Textura.TABLAS
const TRONCOS := Casa.Textura.TRONCOS
const CAL := Casa.Textura.CAL
const PAJA := Casa.Textura.PAJA
const MARCO := "#cbbd9e"
const VIGA := "#4a3328"
const PIEDRA := "#8d877c"

## Se emite al cambiar de piso.
signal piso_cambiado(piso: int)

@export var tipo := Casa.Tipo.PIEDRA:
	set(v):
		tipo = v
		_rehacer()
@export var semilla := 1:
	set(v):
		semilla = v
		_rehacer()
## Si hay alguien: fuego en el hogar y luz dentro.
@export var habitada := true:
	set(v):
		habitada = v
		_rehacer()
## Escena a la que lleva «Salir» si no se sabe por qué puerta se entró (por ejemplo, al probar el interior suelto).
@export_file("*.tscn") var exterior := ""
## Quien se maneja. Si no se pone, el primer Caminante hijo.
@export var caminante: Caminante

var plano: PlanoCasa
## Altura del suelo sobre la de la planta baja, que es la de y = 0.
var base_y := 0.0
## Altura de la superficie del suelo de cada piso.
var pisos_y: Array[float] = []
var pisos := 1
var piso := 0
## Por estancia: `{i, e, piso, rect (x, z), y (suelo), alto, top (altura del muro), tops, omite}`.
var cuartos: Array[Dictionary] = []
## Lo que hay en cada pared y cada piso, para comprobarlo: `puertas`, `ventanas`, `pasos`, `chimeneas`, `escaleras`.
var elementos := {}
## Dónde se puede pisar en cada piso.
var zonas: Array = []

var _azar := RandomNumberGenerator.new()
var _mallas := {}
var _nodos: Array[Node3D] = []
var _partes: Array[Dictionary] = []
var _luces: Array = []
## Lo que ocupa en planta cada mueble con cuerpo: `{piso, rect}`, para no dejar a nadie dentro.
var _huellas: Array[Dictionary] = []
var _aberturas: Array[Dictionary] = []
var _huecos: Array = []
var _bloqueos: Array = []
var _cuerpos: Array[StaticBody3D] = []
var _mapa: MapaCasa
var _terreno: Terreno
var _pintor: Pintor
var _estilo_visto := ""
var _listo := false
var _persp := false
var _cortes: Array = [false, false, false, false]


## Un mapa plano: la altura es la del piso en el que se está y se pisa donde hay suelo. Caminante lo usa tal cual.
class MapaCasa extends Mapa:
	var nivel := 0.0
	var zonas_piso: Array[Rect2] = []

	func altura(_x: float, _z: float) -> float:
		return nivel

	func se_pasa(x: float, z: float) -> bool:
		for r in zonas_piso:
			if r.has_point(Vector2(x, z)):
				return true
		return false


## Terreno que no dibuja nada: la casa es su propio suelo.
class TerrenoLimpio extends Terreno:
	func construir() -> void:
		pass


func _enter_tree() -> void:
	construir()


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if not caminante:
		for n in get_children():
			if n is Caminante:
				caminante = n
	_pintor = Pintor.de(self)
	if _pintor:
		_ajustar_estilo()
	cuerpos_de_muebles()
	_listo = true
	# Dentro se ve de más cerca que en el claro: la casa llena la pantalla.
	if _pintor:
		# Con pinceladas, más cerca todavía: un trazo es grande para una habitación.
		var cerca := ZOOM * (0.7 if _pintor.estilo.pincel > 0.0 else 1.0)
		_pintor.encuadrar(cerca)
	var e := entrada()
	if caminante:
		caminante.global_position = Vector3(e.posicion.x, 0.05, e.posicion.z)
		caminante.modelo.rotation.y = e.giro
		if _pintor:
			_pintor.foco = caminante.global_position
	mostrar_piso(0)


func _rehacer() -> void:
	if not is_inside_tree():
		return
	construir()
	if Engine.is_editor_hint():
		return
	var p := Pintor.de(self)
	if p:
		for n in _nodos:
			p.vestir(n)
	if _listo:
		cuerpos_de_muebles()
		mostrar_piso(clampi(piso, 0, pisos - 1))


# --- Coordenadas

## De las coordenadas de la casa (las del `PlanoCasa` y `Casa`) a las del interior: K veces más grande, y el suelo de la
## planta baja en y = 0. Todo lo que cambia de sitio entre el exterior y el interior pasa por aquí.
func de_casa(p: Vector3) -> Vector3:
	return Vector3(p.x * K, (p.y - base_y) * K, p.z * K)


## Centro del suelo de una estancia, en el sitio donde se colocan los muebles.
func suelo_de(estancia: int) -> Vector3:
	var r: Rect2 = cuartos[estancia].rect
	return Vector3(r.get_center().x, cuartos[estancia].y, r.get_center().y)


## Desde dónde se empieza al entrar: dentro de la puerta, mirando hacia dentro. `{posicion, giro}`.
func entrada() -> Dictionary:
	var d: Dictionary = elementos.puertas[0]
	var dentro: Vector2 = -NORMALES[d.lado]
	var p: Vector3 = d.centro
	return {posicion = Vector3(p.x + dentro.x * 1.0, d.y0, p.z + dentro.y * 1.0), giro = atan2(dentro.x, dentro.y)}


## El piso de una altura.
func piso_en(y: float) -> int:
	var mejor := 0
	for p in pisos:
		if y >= pisos_y[p] - 0.6:
			mejor = p
	return mejor


# --- Construcción

func construir() -> void:
	for h in get_children(true):
		if h.has_meta("interior"):
			remove_child(h)
			h.queue_free()
	_azar.seed = semilla
	plano = PlanoCasa.de(tipo, semilla, habitada)
	_preparar()
	_mallas = {}
	_nodos.clear()
	_partes.clear()
	_luces.clear()
	_cuerpos.clear()
	for p in pisos:
		var n := Node3D.new()
		n.name = "Piso%d" % p
		n.set_meta("interior", true)
		add_child(n, false, Node.INTERNAL_MODE_BACK)
		_nodos.append(n)
	for c in cuartos:
		_suelo(c)
		for l in 4:
			if l != c.omite:
				_muro(c, l)
		_techo(c)
	for a in _aberturas:
		_detalle(a)
	for h in elementos.chimeneas:
		_hogar(h)
	for s in elementos.escaleras:
		_peldanos(s)
	_cerrar_mallas()
	if not Engine.is_editor_hint():
		_solidos()
		_lamparas()
		_accesos()
		_terreno_plano()
	_aplicar_visibilidad()


func _preparar() -> void:
	base_y = INF
	pisos = 1
	for e in plano.estancias:
		base_y = minf(base_y, e.pie.y)
		pisos = maxi(pisos, e.piso + 1)
	cuartos.clear()
	for i in plano.estancias.size():
		var e: Dictionary = plano.estancias[i]
		var c := de_casa(e.pie)
		var r := Rect2(Vector2(c.x - e.tam.x * K / 2, c.z - e.tam.z * K / 2), Vector2(e.tam.x * K, e.tam.z * K))
		cuartos.append({i = i, e = e, piso = e.piso, rect = r, y = c.y, alto = e.tam.y * K, omite = -1, top = 0.0, tops = [0.0, 0.0, 0.0, 0.0], perfil = []})
	pisos_y.clear()
	for p in pisos:
		pisos_y.append(0.0)
		for c in cuartos:
			if c.piso == p:
				pisos_y[p] = c.y
				break
	elementos = {puertas = [], ventanas = [], pasos = [], chimeneas = [], escaleras = []}
	_aberturas.clear()
	# Un paso entre estancias: el muro es de la primera, y la segunda empieza donde acaba su grosor.
	for s in plano.pasos:
		var a: Dictionary = cuartos[s.a]
		var b: Dictionary = cuartos[s.b]
		var l := _lado_de(s.giro)
		var otro := _opuesto(l)
		b.omite = otro
		var borde := _borde(a.rect, l) + (MURO if l == Lado.S or l == Lado.E else -MURO)
		b.rect = _con_borde(b.rect, otro, borde)
	# Alturas de muro: el techo de un piso es la losa del siguiente.
	for c in cuartos:
		var top: float = c.y + c.alto
		if c.piso < pisos - 1:
			top = minf(top, pisos_y[c.piso + 1] - LOSA)
		c.top = top
		c.tops = [top, top, top, top]
		if c.e.techo == "quebrado":
			_preparar_quebrado(c)
	for i in plano.puertas.size():
		var d: Dictionary = plano.puertas[i]
		var c: Dictionary = cuartos[d.estancia]
		var l := _lado_de(d.giro)
		var p := de_casa(d.pie)
		var w: float = d.ancho * PUERTA_K
		var h := clampf(d.alto * K, 2.0, 2.2 + maxf(0.0, d.alto - 2.0))
		_abrir("puerta", i, c, l, _a_lo_largo(l, p), w, c.y, c.y + h, p)
	for i in plano.ventanas.size():
		var v: Dictionary = plano.ventanas[i]
		var c: Dictionary = cuartos[v.estancia]
		var l := _lado_de(v.giro)
		var p := de_casa(v.centro)
		var rel := clampf((v.centro.y - c.e.pie.y) * K, 1.0, 1.5)
		var yc: float = c.y + minf(rel, c.alto - VENTANA.y / 2 - 0.2)
		_abrir("ventana", i, c, l, _a_lo_largo(l, p), VENTANA.x, yc - VENTANA.y / 2, yc + VENTANA.y / 2, p)
	for i in plano.pasos.size():
		var s: Dictionary = plano.pasos[i]
		var c: Dictionary = cuartos[s.a]
		var p := de_casa(s.centro)
		var l := _lado_de(s.giro)
		_abrir("paso", i, c, l, _a_lo_largo(l, p), s.ancho * K, c.y, c.y + PASO_ALTO, p)
	_huecos.clear()
	_bloqueos.clear()
	for p in pisos:
		var h: Array[Rect2] = []
		var b: Array[Rect2] = []
		_huecos.append(h)
		_bloqueos.append(b)
	for i in plano.chimeneas.size():
		_preparar_hogar(i)
	for i in plano.escaleras.size():
		_preparar_escalera(i)
	zonas.clear()
	for p in pisos:
		var z: Array[Rect2] = []
		for c in cuartos:
			if c.piso == p:
				z.append(c.rect)
		for a in _aberturas:
			if a.clase == "paso" and cuartos[a.estancia].piso == p:
				z.append(_franja_paso(a))
		zonas.append(z)


## El perfil del tejado quebrado, en las alturas del interior y recortado a lo ancho de la estancia.
func _preparar_quebrado(c: Dictionary) -> void:
	var r: Rect2 = c.rect
	var pts: Array[Vector2] = []
	for q: Vector2 in c.e.perfil:
		pts.append(Vector2(q.x * K, (q.y - base_y) * K))
	var perfil: Array[Vector2] = [Vector2(r.position.x, _alto_perfil(pts, r.position.x))]
	for q in pts:
		if q.x > r.position.x + 0.01 and q.x < r.end.x - 0.01:
			perfil.append(q)
	perfil.append(Vector2(r.end.x, _alto_perfil(pts, r.end.x)))
	c.perfil = perfil
	var pico := 0.0
	for q in perfil:
		pico = maxf(pico, q.y)
	c.top = pico
	c.tops = [pico, pico, maxf(perfil[-1].y, c.y + 0.3), maxf(perfil[0].y, c.y + 0.3)]


func _alto_perfil(pts: Array[Vector2], x: float) -> float:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if x >= minf(a.x, b.x) - 0.001 and x <= maxf(a.x, b.x) + 0.001 and absf(b.x - a.x) > 0.001:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return pts[0].y


func _abrir(clase: String, idx: int, c: Dictionary, l: int, a: float, ancho: float, y0: float, y1: float, p: Vector3) -> void:
	var r: Rect2 = c.rect
	var mitad := _borde(r, l) + (MURO / 2 if l == Lado.S or l == Lado.E else -MURO / 2)
	var centro := Vector3(a, (y0 + y1) / 2, mitad) if l <= Lado.S else Vector3(mitad, (y0 + y1) / 2, a)
	var ab := {clase = clase, idx = idx, estancia = c.i, piso = c.piso, lado = l, a0 = a - ancho / 2, a1 = a + ancho / 2, y0 = y0, y1 = y1, centro = centro, plano = p}
	_aberturas.append(ab)
	elementos[clase + "s" if clase != "paso" else "pasos"].append(ab)


func _preparar_escalera(i: int) -> void:
	var s: Dictionary = plano.escaleras[i]
	var d := Vector2(sin(s.giro), cos(s.giro))
	var pie := de_casa(s.pie)
	var pie2 := Vector2(pie.x, pie.z)
	var largo: float = s.largo * K
	var ancho: float = s.ancho * K
	var fin := pie2 + d * largo
	var lado := Vector2(-d.y, d.x)
	var esquinas := [pie2 + lado * ancho / 2, pie2 - lado * ancho / 2, fin + lado * ancho / 2, fin - lado * ancho / 2]
	var r := Rect2(esquinas[0], Vector2.ZERO)
	for q: Vector2 in esquinas:
		r = r.expand(q)
	var de_y: float = pisos_y[s.de]
	var sube: float = pisos_y[s.a] - de_y
	var e := {idx = i, de = s.de, a = s.a, dir = d, lado = lado, pie = pie2, fin = fin, ancho = ancho, largo = largo, rect = r, y_de = de_y, y_a = pisos_y[s.a], sube = sube}
	_huecos[s.a].append(r)
	_bloqueos[s.de].append(r)
	_bloqueos[s.a].append(r)
	elementos.escaleras.append(e)
	# Dónde se aparece al subir y al bajar: el primer sitio libre junto a cada extremo.
	var m := ancho / 2 + 0.6
	e.llega_arriba = _libre(s.a, [fin + d * 0.7, fin + lado * m - d * 0.4, fin - lado * m - d * 0.4, fin + d * 0.7 + lado * m, fin + d * 0.7 - lado * m, fin + lado * m - d * 1.2, fin - lado * m - d * 1.2])
	e.llega_abajo = _libre(s.de, [pie2 - d * 0.8, pie2 + lado * m + d * 0.4, pie2 - lado * m + d * 0.4, pie2 - d * 0.8 + lado * m, pie2 - d * 0.8 - lado * m, pie2 + lado * m + d * 1.2, pie2 - lado * m + d * 1.2])
	e.arriba_y = pisos_y[s.a]
	e.abajo_y = de_y


## El primer punto de la lista dentro de una estancia del piso, a más de 0,4 m de los muros y de lo que estorba.
func _libre(p: int, puntos: Array) -> Vector2:
	for q: Vector2 in puntos:
		var dentro := false
		for c in cuartos:
			if c.piso == p and (c.rect.grow(-0.4)).has_point(q):
				dentro = true
		for b: Rect2 in _bloqueos[p]:
			if b.grow(0.4).has_point(q):
				dentro = false
		if dentro:
			return q
	return puntos[0]


func _preparar_hogar(i: int) -> void:
	var h: Dictionary = plano.chimeneas[i]
	var c: Dictionary = cuartos[h.estancia]
	var r: Rect2 = c.rect
	var p := de_casa(h.pie)
	var q := Vector2(p.x, p.z)
	# Pegado al muro más cercano si está a menos de 2 m; si no, de cara a la puerta, donde está.
	var cerca := -1
	var d_lado := [q.y - r.position.y, r.end.y - q.y, r.end.x - q.x, q.x - r.position.x]
	# Mejor en el muro norte u oeste, que son los que se ven de frente con la cámara de siempre; si no, el más cercano.
	var dist := 2.4
	for l: int in [Lado.N, Lado.W]:
		if d_lado[l] < dist:
			dist = d_lado[l]
			cerca = l
	if cerca < 0:
		dist = 2.0
		for l in 4:
			if d_lado[l] < dist:
				dist = d_lado[l]
				cerca = l
	var f := Vector2(0, 1)
	var ancho := 1.4
	var fondo := 0.9
	if cerca >= 0:
		f = -NORMALES[cerca]
		match cerca:
			Lado.N: q.y = r.position.y + fondo / 2
			Lado.S: q.y = r.end.y - fondo / 2
			Lado.E: q.x = r.end.x - fondo / 2
			Lado.W: q.x = r.position.x + fondo / 2
	q = q.clamp(r.position + Vector2(0.9, 0.9), r.end - Vector2(0.9, 0.9)) if cerca < 0 else q
	var lat := Vector2(-f.y, f.x)
	var zona := Rect2(q - Vector2(absf(f.x) * fondo + absf(lat.x) * ancho, absf(f.y) * fondo + absf(lat.y) * ancho) / 2, Vector2(absf(f.x) * fondo + absf(lat.x) * ancho, absf(f.y) * fondo + absf(lat.y) * ancho))
	_bloqueos[c.piso].append(zona)
	# La chimenea sigue como columna en las plantas de arriba.
	for cu in cuartos:
		if cu.piso > c.piso and cu.rect.has_point(q):
			_bloqueos[cu.piso].append(zona)
	elementos.chimeneas.append({idx = i, estancia = h.estancia, piso = c.piso, pos = Vector3(q.x, c.y, q.y), dir = f, lat = lat, ancho = ancho, fondo = fondo, color = h.color, zona = zona, luz = null, luz_en = Vector3.ZERO})


func _franja_paso(a: Dictionary) -> Rect2:
	var r: Rect2 = cuartos[a.estancia].rect
	var l: int = a.lado
	var borde := _borde(r, l)
	var fuera := MURO if l == Lado.S or l == Lado.E else -MURO
	if l <= Lado.S:
		return Rect2(Vector2(a.a0, minf(borde, borde + fuera)), Vector2(a.a1 - a.a0, MURO))
	return Rect2(Vector2(minf(borde, borde + fuera), a.a0), Vector2(MURO, a.a1 - a.a0))


static func _lado_de(giro: float) -> int:
	var n := Vector2(sin(giro), cos(giro))
	var mejor := 0
	for l in 4:
		if NORMALES[l].dot(n) > NORMALES[mejor].dot(n):
			mejor = l
	return mejor


static func _opuesto(l: int) -> int:
	return [Lado.S, Lado.N, Lado.W, Lado.E][l]


static func _borde(r: Rect2, l: int) -> float:
	return [r.position.y, r.end.y, r.end.x, r.position.x][l]


static func _con_borde(r: Rect2, l: int, v: float) -> Rect2:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	match l:
		Lado.N: z0 = v
		Lado.S: z1 = v
		Lado.E: x1 = v
		Lado.W: x0 = v
	return Rect2(x0, z0, x1 - x0, z1 - z0)


## La coordenada que corre a lo largo del muro: x en N y S, z en E y W.
static func _a_lo_largo(l: int, p: Vector3) -> float:
	return p.x if l <= Lado.S else p.z


# --- Mallas

## Dónde se dibuja cada cosa. `parte`: fijo (siempre), baja o alta (muro), det (huecos y marcos de un muro) o techo.
func _malla(p: int, parte: String, lado := -1, brilla := false) -> SurfaceTool:
	var k := "%d|%s|%d|%s" % [p, parte, lado, brilla]
	if not _mallas.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_mallas[k] = {st = st, piso = p, parte = parte, lado = lado, brilla = brilla, n = 0}
	_mallas[k].n += 1
	return _mallas[k].st


func _cerrar_mallas() -> void:
	for k: String in _mallas:
		var m: Dictionary = _mallas[k]
		var inst := MeshInstance3D.new()
		inst.mesh = (m.st as SurfaceTool).commit()
		if inst.mesh.get_surface_count() == 0:
			continue
		var mat := StandardMaterial3D.new()
		mat.resource_name = "brillo" if m.brilla else ""
		mat.vertex_color_use_as_albedo = true
		inst.mesh.surface_set_material(0, mat)
		inst.name = "%s%s" % [m.parte, "" if m.lado < 0 else "NSEW"[m.lado]]
		inst.set_meta("interior", true)
		_nodos[m.piso].add_child(inst)
		inst.set_meta("parte", m.parte)
		inst.set_meta("lado", m.lado)
		_partes.append({nodo = inst, piso = m.piso, parte = m.parte, lado = m.lado})


func _caja(st: SurfaceTool, c: Vector3, tam: Vector3, hex: String, textura: int, giro := Vector3.ZERO) -> void:
	Geometria.prisma(st, c, tam, Geometria.color(hex, textura), Basis.from_euler(giro))


func _brillo(st: SurfaceTool, c: Vector3, tam: Vector3, hex: String) -> void:
	Geometria.prisma(st, c, tam, Color(hex), Basis.IDENTITY, true)


## Caja pegada a un muro. `a`: coordenada a lo largo; `p`: hacia dentro desde el plano interior (negativo, dentro del grueso);
## `y`: centro; `tam`: a lo largo, alto y de fondo.
func _caja_muro(st: SurfaceTool, c: Dictionary, l: int, a: float, p: float, y: float, tam: Vector3, hex: String, textura: int) -> void:
	var q: float = _borde(c.rect, l) - (NORMALES[l].x + NORMALES[l].y) * p
	if l <= Lado.S:
		_caja(st, Vector3(a, y, q), tam, hex, textura)
	else:
		_caja(st, Vector3(q, y, a), Vector3(tam.z, tam.y, tam.x), hex, textura)


func _brillo_muro(st: SurfaceTool, c: Dictionary, l: int, a: float, p: float, y: float, tam: Vector3, hex: String) -> void:
	var q: float = _borde(c.rect, l) - (NORMALES[l].x + NORMALES[l].y) * p
	if l <= Lado.S:
		_brillo(st, Vector3(a, y, q), tam, hex)
	else:
		_brillo(st, Vector3(q, y, a), Vector3(tam.z, tam.y, tam.x), hex)


## Un trozo de muro, cortado a la altura de `CORTE` si la cruza: lo de abajo se ve siempre y lo de arriba, solo si el muro no da a la cámara.
func _trozo(c: Dictionary, l: int, a0: float, a1: float, y0: float, y1: float, hex: String, textura: int) -> void:
	if a1 - a0 < 0.01 or y1 - y0 < 0.01:
		return
	var corte: float = pisos_y[c.piso] + CORTE
	for tramo: Array in [[y0, minf(y1, corte), "baja"], [maxf(y0, corte), y1, "alta"]]:
		if tramo[1] - tramo[0] > 0.005:
			_caja_muro(_malla(c.piso, tramo[2], l), c, l, (a0 + a1) / 2, -MURO / 2, (tramo[0] + tramo[1]) / 2, Vector3(a1 - a0, tramo[1] - tramo[0], MURO), hex, textura)


func _muro(c: Dictionary, l: int) -> void:
	var r: Rect2 = c.rect
	var e: Dictionary = c.e
	var textura: int = _textura_muro(e)
	var hex: String = _color_muro(e)
	var lo := r.position.x - MURO if l <= Lado.S else r.position.y
	var hi := r.end.x + MURO if l <= Lado.S else r.end.y
	var base: float = c.y - LOSA
	var top: float = c.tops[l]
	var ops := _aberturas.filter(func(a: Dictionary) -> bool: return a.estancia == c.i and a.lado == l)
	ops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.a0 < b.a0)
	var cursor := lo
	for a in ops:
		if a.a0 > cursor:
			_trozo(c, l, cursor, a.a0, base, top, hex, textura)
			_rodapie(c, l, cursor, a.a0)
		var y1: float = a.y1
		_trozo(c, l, a.a0, a.a1, base, a.y0, hex, textura)
		_trozo(c, l, a.a0, a.a1, minf(y1, top), top, hex, textura)
		cursor = a.a1
	if hi > cursor:
		_trozo(c, l, cursor, hi, base, top, hex, textura)
		_rodapie(c, l, cursor, hi)
	# Viga que corona el muro por dentro.
	_caja_muro(_malla(c.piso, "alta", l), c, l, (maxf(lo, _a_min(r, l)) + minf(hi, _a_max(r, l))) / 2, 0.08, top - 0.09, Vector3(minf(hi, _a_max(r, l)) - maxf(lo, _a_min(r, l)), 0.18, 0.16), VIGA, LISA)
	if c.e.techo == "dos_aguas" and _es_hastial(c, l):
		_hastial(c, l, hex, textura)


static func _a_min(r: Rect2, l: int) -> float:
	return r.position.x if l <= Lado.S else r.position.y


static func _a_max(r: Rect2, l: int) -> float:
	return r.end.x if l <= Lado.S else r.end.y


func _rodapie(c: Dictionary, l: int, a0: float, a1: float) -> void:
	var r: Rect2 = c.rect
	a0 = maxf(a0, _a_min(r, l))
	a1 = minf(a1, _a_max(r, l))
	if a1 - a0 > 0.05:
		_caja_muro(_malla(c.piso, "baja", l), c, l, (a0 + a1) / 2, 0.025, c.y + 0.07, Vector3(a1 - a0, 0.14, 0.05), VIGA, TABLAS)


## Interior de un muro: el del plano, y en la piedra o el ladrillo de planta baja, el mismo.
func _textura_muro(e: Dictionary) -> int:
	return e.textura


func _color_muro(e: Dictionary) -> String:
	return e.muro


## Suelo de cada estancia: tablas, losa o tierra según el tipo. `{hex, tex}`.
func _material_suelo(c: Dictionary) -> Dictionary:
	var e: Dictionary = c.e
	var losa := {hex = "#7b766c", tex = SILLERIA}
	var tablas := {hex = "#7a5c40", tex = TABLAS}
	var tierra := {hex = "#4f3d2b", tex = LISA}
	match tipo:
		Casa.Tipo.PIEDRA, Casa.Tipo.ENCALADA: return losa
		Casa.Tipo.ENTRAMADO: return losa if c.piso == 0 else tablas
		Casa.Tipo.TORRE: return losa if c.piso == 0 else tablas
		Casa.Tipo.PAJA: return tierra
		Casa.Tipo.GRANERO: return tierra if c.piso == 0 else tablas
	return tablas


func _suelo(c: Dictionary) -> void:
	var m := _material_suelo(c)
	var st := _malla(c.piso, "fijo")
	var yy: float = c.y
	for q in _rect_menos(c.rect, _huecos[c.piso]):
		_caja(st, Vector3(q.get_center().x, yy - LOSA / 2, q.get_center().y), Vector3(q.size.x, LOSA, q.size.y), m.hex, m.tex)
	# El hueco de la escalera, visto desde arriba, es un pozo oscuro y no el vacío.
	for h: Rect2 in _huecos[c.piso]:
		if c.rect.intersects(h):
			_cajon(st, h, c.y - 0.7, c.y, false)
	# Bajo el muro de un paso hay que pisar.
	for a in _aberturas:
		if a.clase == "paso" and a.estancia == c.i:
			var f := _franja_paso(a)
			_caja(st, Vector3(f.get_center().x, yy - LOSA / 2, f.get_center().y), Vector3(f.size.x, LOSA, f.size.y), m.hex, m.tex)


## El rectángulo sin los huecos (rectángulos) dados, en trozos.
func _rect_menos(r: Rect2, huecos: Array) -> Array[Rect2]:
	var piezas: Array[Rect2] = [r]
	for h: Rect2 in huecos:
		var nuevas: Array[Rect2] = []
		for q in piezas:
			if not q.intersects(h):
				nuevas.append(q)
				continue
			var x := q.intersection(h)
			if x.position.x > q.position.x + 0.001:
				nuevas.append(Rect2(q.position, Vector2(x.position.x - q.position.x, q.size.y)))
			if x.end.x < q.end.x - 0.001:
				nuevas.append(Rect2(Vector2(x.end.x, q.position.y), Vector2(q.end.x - x.end.x, q.size.y)))
			if x.position.y > q.position.y + 0.001:
				nuevas.append(Rect2(Vector2(x.position.x, q.position.y), Vector2(x.size.x, x.position.y - q.position.y)))
			if x.end.y < q.end.y - 0.001:
				nuevas.append(Rect2(Vector2(x.position.x, x.end.y), Vector2(x.size.x, q.end.y - x.end.y)))
		piezas = nuevas
	return piezas


# --- Techos

func _es_hastial(c: Dictionary, l: int) -> bool:
	return (l == Lado.N or l == Lado.S) if c.e.de_frente else (l == Lado.E or l == Lado.W)


## Triángulo de muro bajo el tejado, en el muro del extremo de la cumbrera.
func _hastial(c: Dictionary, l: int, hex: String, textura: int) -> void:
	var r: Rect2 = c.rect
	var st := _malla(c.piso, "alta", l)
	var col := Geometria.color(hex, textura)
	var alto: float = c.e.alto_techo * K
	var top: float = c.top
	if l <= Lado.S:
		var z: float = r.position.y if l == Lado.N else r.end.y
		Geometria.poligono(st, [Vector3(r.position.x, top, z), Vector3(r.end.x, top, z), Vector3(r.get_center().x, top + alto, z)], col, Vector3(r.get_center().x, top, r.get_center().y))
	else:
		var x: float = r.end.x if l == Lado.E else r.position.x
		Geometria.poligono(st, [Vector3(x, top, r.position.y), Vector3(x, top, r.end.y), Vector3(x, top + alto, r.get_center().y)], col, Vector3(r.get_center().x, top, r.get_center().y))


func _techo(c: Dictionary) -> void:
	var e: Dictionary = c.e
	var r: Rect2 = c.rect
	var st := _malla(c.piso, "techo")
	var top: float = c.top
	var madera := "#5a4636"
	var hacia := Vector3(r.get_center().x, top - 0.5, r.get_center().y)
	if c.piso < pisos - 1 or e.techo == "plano":
		# Techo plano: la losa del piso de arriba o el techo de la estancia.
		var col := Geometria.color("#65503c", TABLAS)
		for q in _rect_menos(r, _huecos[c.piso + 1] if c.piso < pisos - 1 else []):
			Geometria.poligono(st, [Vector3(q.position.x, top, q.position.y), Vector3(q.end.x, top, q.position.y), Vector3(q.end.x, top, q.end.y), Vector3(q.position.x, top, q.end.y)], col, hacia)
		if c.piso < pisos - 1:
			for h: Rect2 in _huecos[c.piso + 1]:
				if r.intersects(h):
					_cajon(st, h, top, pisos_y[c.piso + 1] + 1.0, true)
		_vigas(c, st, top)
		return
	var alto: float = e.alto_techo * K
	var col := Geometria.color("#a38346", PAJA) if tipo == Casa.Tipo.PAJA else Geometria.color(madera, TABLAS)
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var zc := r.get_center().y
	var xc := r.get_center().x
	match e.techo:
		"dos_aguas":
			if e.de_frente:
				Geometria.poligono(st, [Vector3(x0, top, z0), Vector3(x0, top, z1), Vector3(xc, top + alto, z1), Vector3(xc, top + alto, z0)], col, hacia)
				Geometria.poligono(st, [Vector3(x1, top, z1), Vector3(x1, top, z0), Vector3(xc, top + alto, z0), Vector3(xc, top + alto, z1)], col, hacia)
				_caja(st, Vector3(xc, top + alto - 0.1, zc), Vector3(0.22, 0.2, z1 - z0), VIGA, LISA)
			else:
				Geometria.poligono(st, [Vector3(x0, top, z0), Vector3(x1, top, z0), Vector3(x1, top + alto, zc), Vector3(x0, top + alto, zc)], col, hacia)
				Geometria.poligono(st, [Vector3(x1, top, z1), Vector3(x0, top, z1), Vector3(x0, top + alto, zc), Vector3(x1, top + alto, zc)], col, hacia)
				_caja(st, Vector3(xc, top + alto - 0.1, zc), Vector3(x1 - x0, 0.2, 0.22), VIGA, LISA)
		"cuatro_aguas":
			var mitad: float = e.cumbrera * K / 2
			var a := Vector3(xc - mitad, top + alto, zc)
			var b := Vector3(xc + mitad, top + alto, zc)
			Geometria.poligono(st, [Vector3(x0, top, z1), Vector3(x1, top, z1), b, a], col, hacia)
			Geometria.poligono(st, [Vector3(x1, top, z0), Vector3(x0, top, z0), a, b], col, hacia)
			Geometria.poligono(st, [Vector3(x1, top, z1), Vector3(x1, top, z0), b], col, hacia)
			Geometria.poligono(st, [Vector3(x0, top, z0), Vector3(x0, top, z1), a], col, hacia)
			if mitad > 0.0:
				_caja(st, Vector3(xc, top + alto - 0.1, zc), Vector3(mitad * 2, 0.2, 0.22), VIGA, LISA)
			# Viguetas de las esquinas a la cumbrera.
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var desde := Vector3(xc + sx * (r.size.x / 2 - 0.05), top, zc + sz * (r.size.y / 2 - 0.05))
					var hasta := Vector3(xc + sx * mitad, top + alto, zc)
					var m := (desde + hasta) / 2
					var dir := (hasta - desde)
					var b2 := Basis.looking_at(dir, Vector3.UP)
					Geometria.prisma(st, m, Vector3(0.12, 0.14, dir.length()), Geometria.color(VIGA, LISA), b2)
		"quebrado":
			var perfil: Array[Vector2] = c.perfil
			for i in perfil.size() - 1:
				var p := perfil[i]
				var q := perfil[i + 1]
				Geometria.poligono(st, [Vector3(p.x, p.y, z0), Vector3(q.x, q.y, z0), Vector3(q.x, q.y, z1), Vector3(p.x, p.y, z1)], col, hacia + Vector3(0, -2, 0))
			for p in perfil:
				if absf(p.x - xc) < 0.01:
					_caja(st, Vector3(p.x, p.y - 0.1, zc), Vector3(0.22, 0.2, z1 - z0), VIGA, LISA)
	if e.techo != "cuatro_aguas":
		_vigas(c, st, top)


## Vigas de madera que cruzan la estancia a la altura del muro.
func _vigas(c: Dictionary, st: SurfaceTool, top: float) -> void:
	var r: Rect2 = c.rect
	var a_lo_largo := r.size.x >= r.size.y
	var largo := r.size.y if a_lo_largo else r.size.x
	var huecos: Array = _huecos[c.piso + 1] if c.piso < pisos - 1 else []
	var n := maxi(1, roundi((r.size.x if a_lo_largo else r.size.y) / 1.7))
	for i in n:
		var t := (i + 0.5) / n
		var centro := Vector3(r.position.x + r.size.x * t, top - 0.12, r.get_center().y) if a_lo_largo else Vector3(r.get_center().x, top - 0.12, r.position.y + r.size.y * t)
		var tam := Vector3(0.2, 0.24, largo) if a_lo_largo else Vector3(largo, 0.24, 0.2)
		var viga := Rect2(Vector2(centro.x, centro.z) - Vector2(tam.x, tam.z) / 2, Vector2(tam.x, tam.z))
		var tapada := false
		for h: Rect2 in huecos:
			tapada = tapada or h.intersects(viga)
		if not tapada:
			_caja(st, centro, tam, VIGA, LISA)


## Cajón oscuro de las paredes de un hueco de escalera y su fondo o su tapa, mirando hacia dentro.
func _cajon(st: SurfaceTool, h: Rect2, y0: float, y1: float, tapa_arriba: bool) -> void:
	var col := Geometria.color("#2a2018", LISA)
	var centro := Vector3(h.get_center().x, (y0 + y1) / 2, h.get_center().y)
	var e: Array[Vector2] = [h.position, Vector2(h.end.x, h.position.y), h.end, Vector2(h.position.x, h.end.y)]
	for i in 4:
		var a := e[i]
		var b := e[(i + 1) % 4]
		Geometria.poligono(st, [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)], col, centro)
	var y := y1 if tapa_arriba else y0
	Geometria.poligono(st, [Vector3(e[0].x, y, e[0].y), Vector3(e[1].x, y, e[1].y), Vector3(e[2].x, y, e[2].y), Vector3(e[3].x, y, e[3].y)], col, centro)


# --- Huecos y marcos

func _detalle(a: Dictionary) -> void:
	var c: Dictionary = cuartos[a.estancia]
	var l: int = a.lado
	var st := _malla(c.piso, "det", l)
	var ac: float = (a.a0 + a.a1) / 2
	var w: float = a.a1 - a.a0
	var h: float = a.y1 - a.y0
	var yc: float = (a.y0 + a.y1) / 2
	match a.clase:
		"puerta":
			var d: Dictionary = plano.puertas[a.idx]
			for s: float in [-1.0, 1.0]:
				_caja_muro(st, c, l, ac + s * (w / 2 - 0.05), -MURO / 2 + 0.02, yc, Vector3(0.1, h, MURO + 0.04), MARCO, SILLERIA)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.02, a.y1 - 0.06, Vector3(w, 0.12, MURO + 0.04), MARCO, SILLERIA)
			_caja_muro(st, c, l, ac, -MURO / 2, yc - 0.04, Vector3(w - 0.2, h - 0.08, 0.08), d.color, TABLAS)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.05, yc - 0.04, Vector3(w - 0.2, 0.1, 0.04), "#2b2019", LISA)
			_caja_muro(st, c, l, ac + w / 2 - 0.3, -MURO / 2 + 0.07, a.y0 + 1.0, Vector3(0.1, 0.1, 0.06), "#d9b25a", LISA)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.1, a.y0 + 0.02, Vector3(w + 0.3, 0.04, 0.5), PIEDRA, SILLERIA)
		"ventana":
			var v: Dictionary = plano.ventanas[a.idx]
			for s: float in [-1.0, 1.0]:
				_caja_muro(st, c, l, ac + s * (w / 2 - 0.04), -MURO / 2 + 0.02, yc, Vector3(0.08, h, MURO + 0.04), MARCO, LISA)
				_caja_muro(st, c, l, ac, -MURO / 2 + 0.02, yc + s * (h / 2 - 0.04), Vector3(w, 0.08, MURO + 0.04), MARCO, LISA)
			_brillo_muro(_malla(c.piso, "det", l, true), c, l, ac, -MURO / 2, yc, Vector3(w - 0.1, h - 0.1, 0.03), "#3a5688")
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.06, yc, Vector3(0.05, h - 0.08, 0.05), VIGA, LISA)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.06, yc, Vector3(w - 0.08, 0.05, 0.05), VIGA, LISA)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.08, yc - h / 2 - 0.035, Vector3(w + 0.3, 0.07, 0.46), PIEDRA, SILLERIA)
			for s: float in [-1.0, 1.0]:
				_caja_muro(st, c, l, ac + s * (w / 2 + 0.2), 0.03, yc, Vector3(0.36, h, 0.05), v.hojas, TABLAS)
		"paso":
			for s: float in [-1.0, 1.0]:
				_caja_muro(st, c, l, ac + s * (w / 2 - 0.06), -MURO / 2 + 0.02, yc, Vector3(0.12, h, MURO + 0.04), VIGA, LISA)
			_caja_muro(st, c, l, ac, -MURO / 2 + 0.02, a.y1 - 0.08, Vector3(w, 0.16, MURO + 0.04), VIGA, LISA)


# --- Hogares y escaleras

func _hogar(h: Dictionary) -> void:
	var c: Dictionary = cuartos[h.estancia]
	var f: Vector2 = h.dir
	var lat: Vector2 = h.lat
	var base: Vector3 = h.pos
	var st := _malla(c.piso, "fijo")
	var alto: float = c.top - c.y
	var punto := func(l: float, p: float, y: float) -> Vector3:
		return base + Vector3(lat.x, 0, lat.y) * l + Vector3(f.x, 0, f.y) * p + Vector3(0, y, 0)
	var orient := func(l: float, y: float, p: float) -> Vector3:
		return Vector3(l, y, p) if absf(f.y) > 0.5 else Vector3(p, y, l)
	_caja(st, punto.call(0, 0, alto / 2), orient.call(h.ancho, alto, h.fondo), h.color, LADRILLO)
	var delante: float = h.fondo / 2
	_caja(st, punto.call(0, delante - 0.02, 0.4), orient.call(0.8, 0.7, 0.06), "#16110e", LISA)
	_caja(st, punto.call(0, delante + 0.02, 1.05), orient.call(1.6, 0.16, 0.14), VIGA, LISA)
	_caja(st, punto.call(0, delante + 0.4, 0.04), orient.call(1.9, 0.08, 0.8), PIEDRA, SILLERIA)
	for s: float in [-1.0, 1.0]:
		_caja(st, punto.call(s * 0.28, delante - 0.2, 0.1), orient.call(0.1, 0.12, 0.5), "#6a4c34", TRONCOS)
	# En las plantas de arriba, la chimenea sigue como una columna.
	for cu in cuartos:
		if cu.piso > c.piso and cu.rect.has_point(Vector2(base.x, base.z)):
			_caja(_malla(cu.piso, "fijo"), Vector3(base.x, cu.y + (cu.top - cu.y) / 2, base.z), orient.call(h.ancho, cu.top - cu.y, h.fondo), h.color, LADRILLO)
	if habitada:
		var luz := _malla(c.piso, "fijo", -1, true)
		_brillo(luz, punto.call(0, delante - 0.15, 0.2), orient.call(0.5, 0.05, 0.18), "#ff5a1a")
		_brillo(luz, punto.call(-0.06, delante - 0.15, 0.32), orient.call(0.14, 0.3, 0.12), "#ff8a2a")
		_brillo(luz, punto.call(0.1, delante - 0.15, 0.36), orient.call(0.12, 0.4, 0.1), "#ffc24a")
		_brillo(luz, punto.call(0.0, delante - 0.15, 0.27), orient.call(0.1, 0.5, 0.08), "#ffd98a")
		h.luz_en = base + Vector3(f.x, 0, f.y) * (delante + 0.8) + Vector3(0, 0.8, 0)
	else:
		_caja(st, punto.call(0, delante - 0.15, 0.05), orient.call(0.5, 0.05, 0.18), "#3a342f", LISA)


func _peldanos(s: Dictionary) -> void:
	var de: int = s.de
	var d: Vector2 = s.dir
	var n := maxi(2, roundi(s.sube / PELDANO))
	var m := {tex = TABLAS}
	for c in cuartos:
		if c.piso == de:
			m = _material_suelo(c)
			break
	# Escalera de madera, salvo si el suelo es de losa: entonces de piedra.
	var piedra: bool = m.tex == SILLERIA
	var hex: String = "#7b766c" if piedra else "#6d5240"
	var tex: int = SILLERIA if piedra else TABLAS
	var along := absf(d.x) > 0.5
	for destino: int in [s.de, s.a]:
		var st := _malla(destino, "fijo")
		for i in n:
			var alto: float = s.sube * (i + 1) / n
			# Desde el piso de arriba solo se ven los peldaños que asoman por el hueco.
			if destino == s.a and alto < s.sube - 0.45:
				continue
			var c2: Vector2 = s.pie + d * (s.largo * (i + 0.5) / n)
			var paso: float = s.largo / n
			var huella := Vector3(paso, 0.08, s.ancho) if along else Vector3(s.ancho, 0.08, paso)
			_caja(st, Vector3(c2.x, s.y_de + alto - 0.04, c2.y), huella, hex, tex)
			var q: Vector2 = c2 - d * (paso / 2 - 0.02)
			var contra := Vector3(0.04, s.sube / n, s.ancho) if along else Vector3(s.ancho, s.sube / n, 0.04)
			_caja(st, Vector3(q.x, s.y_de + alto - s.sube / n / 2, q.y), contra, hex, tex)
		if destino == s.de:
			# Zancas: dos tablones en diagonal bajo los peldaños.
			var arriba := Vector3(s.fin.x, s.y_a, s.fin.y)
			var abajo := Vector3(s.pie.x, s.y_de, s.pie.y)
			var dir3 := arriba - abajo
			for lado: float in [-1.0, 1.0]:
				var desv: Vector3 = Vector3(s.lado.x, 0, s.lado.y) * lado * (s.ancho / 2 - 0.04)
				Geometria.prisma(st, (abajo + arriba) / 2 + desv + Vector3(0, -0.14, 0), Vector3(0.07, 0.3, dir3.length()), Geometria.color(VIGA, LISA), Basis.looking_at(dir3, Vector3.UP))
		# Barandilla al borde del hueco de arriba.
		if destino == s.a:
			var h := 0.9
			for lado: float in [-1.0, 1.0]:
				var q: Vector2 = s.pie + d * (s.largo / 2) + s.lado * lado * (s.ancho / 2 - 0.03)
				var t := Vector3(s.largo, 0.06, 0.06) if along else Vector3(0.06, 0.06, s.largo)
				_caja(st, Vector3(q.x, s.y_a + h, q.y), t, VIGA, LISA)
				for k in 4:
					var qq: Vector2 = s.pie + d * (s.largo * (k + 0.5) / 4) + s.lado * lado * (s.ancho / 2 - 0.03)
					_caja(st, Vector3(qq.x, s.y_a + h / 2, qq.y), Vector3(0.06, h, 0.06), VIGA, LISA)


# --- Cuerpos, luces y accesos (solo al jugar)

func _choque(p: int, c: Vector3, tam: Vector3) -> void:
	var cuerpo := _cuerpo_de(p)
	var forma := BoxShape3D.new()
	forma.size = tam
	var n := CollisionShape3D.new()
	n.shape = forma
	n.position = c
	cuerpo.add_child(n)


func _cuerpo_de(p: int) -> StaticBody3D:
	while _cuerpos.size() <= p:
		var b := StaticBody3D.new()
		b.name = "Cuerpo%d" % _cuerpos.size()
		b.set_meta("interior", true)
		_nodos[_cuerpos.size()].add_child(b)
		_cuerpos.append(b)
	return _cuerpos[p]


func _solidos() -> void:
	for c in cuartos:
		var r: Rect2 = c.rect
		var y0: float = c.y - 0.15
		var y1: float = c.top
		var alto := y1 - y0
		for l in 4:
			if l == c.omite:
				continue
			var lo := r.position.x - MURO if l <= Lado.S else r.position.y
			var hi := r.end.x + MURO if l <= Lado.S else r.end.y
			var cortes := _aberturas.filter(func(a: Dictionary) -> bool: return a.estancia == c.i and a.lado == l and a.clase == "paso")
			cortes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.a0 < b.a0)
			var cursor := lo
			var tramos: Array = []
			for a in cortes:
				tramos.append([cursor, a.a0])
				cursor = a.a1
			tramos.append([cursor, hi])
			for t: Array in tramos:
				if t[1] - t[0] > 0.01:
					var q := _borde(r, l) + (MURO / 2 if l == Lado.S or l == Lado.E else -MURO / 2)
					var centro := Vector3((t[0] + t[1]) / 2, y0 + alto / 2, q) if l <= Lado.S else Vector3(q, y0 + alto / 2, (t[0] + t[1]) / 2)
					var tam := Vector3(t[1] - t[0], alto, MURO) if l <= Lado.S else Vector3(MURO, alto, t[1] - t[0])
					_choque(c.piso, centro, tam)
		# Donde el tejado quebrado deja menos de 1,5 m de altura no se puede estar.
		if c.e.techo == "quebrado":
			var perfil: Array[Vector2] = c.perfil
			var limite_i := r.position.x
			var limite_d := r.end.x
			for q in perfil:
				if q.y - c.y < 1.5:
					if q.x < r.get_center().x:
						limite_i = maxf(limite_i, q.x)
					else:
						limite_d = minf(limite_d, q.x)
			# Se corta donde el perfil pasa de 1,5 m: se interpola entre vértices.
			for i in perfil.size() - 1:
				var p := perfil[i]
				var q := perfil[i + 1]
				if (p.y - c.y < 1.5) != (q.y - c.y < 1.5):
					var x := lerpf(p.x, q.x, (c.y + 1.5 - p.y) / (q.y - p.y))
					if x < r.get_center().x:
						limite_i = maxf(limite_i, x)
					else:
						limite_d = minf(limite_d, x)
			if limite_i > r.position.x:
				_choque(c.piso, Vector3((r.position.x + limite_i) / 2, y0 + alto / 2, r.get_center().y), Vector3(limite_i - r.position.x, alto, r.size.y))
			if limite_d < r.end.x:
				_choque(c.piso, Vector3((limite_d + r.end.x) / 2, y0 + alto / 2, r.get_center().y), Vector3(r.end.x - limite_d, alto, r.size.y))
	for p in pisos:
		for b: Rect2 in _bloqueos[p]:
			var y0: float = pisos_y[p] - 0.15
			var y1: float = pisos_y[p] + 3.0
			_choque(p, Vector3(b.get_center().x, (y0 + y1) / 2, b.get_center().y), Vector3(b.size.x, y1 - y0, b.size.y))


func _lamparas() -> void:
	var luna := Color("#a8d8ff")
	for h in elementos.chimeneas:
		if habitada:
			var l := Lampara.new()
			l.set_meta("interior", true)
			l.light_color = Color("#ffa650")
			l.light_energy = 6.0
			l.omni_range = 9.0
			l.parpadea = true
			l.halo = 0.9
			l.position = h.luz_en
			h.luz = l
			_luces.append([h.piso, l])
	for a in _aberturas:
		if a.clase != "ventana":
			continue
		var n: Vector2 = NORMALES[a.lado]
		var c: Dictionary = cuartos[a.estancia]
		var centro: Vector3 = a.centro
		var desde := centro + Vector3(n.x, 0, n.y) * 2.0 + Vector3(0, 1.4, 0)
		var hasta := centro - Vector3(n.x, 0, n.y) * 2.2
		hasta.y = c.y
		var luz := SpotLight3D.new()
		luz.set_meta("interior", true)
		luz.light_color = luna
		luz.light_energy = 2.2
		luz.spot_range = 14.0
		luz.spot_angle = 26.0
		luz.spot_angle_attenuation = 1.2
		luz.transform = Transform3D(Basis.looking_at(hasta - desde, Vector3.UP), desde)
		_luces.append([c.piso, luz])
	# Una casa habitada sin hogar enciende un farol en su estancia principal.
	if habitada and elementos.chimeneas.is_empty():
		var c: Dictionary = cuartos[0]
		var l := Lampara.new()
		l.set_meta("interior", true)
		l.light_color = Color("#ffb766")
		l.light_energy = 5.0
		l.omni_range = 9.0
		l.halo = 0.7
		l.parpadea = true
		l.position = Vector3(c.rect.get_center().x, c.top - 0.7, c.rect.get_center().y)
		_luces.append([0, l])
		var st := _malla(0, "fijo", -1, true)
		_brillo(st, l.position + Vector3(0, -0.12, 0), Vector3(0.16, 0.22, 0.16), "#ffc977")
	for q in _luces:
		_nodos[q[0]].add_child(q[1])


func _accesos() -> void:
	var d: Dictionary = elementos.puertas[0]
	var salir := Investigable.new()
	salir.set_meta("interior", true)
	salir.accion = "Salir"
	salir.alcance = 1.9
	salir.altura = 1.5
	salir.position = Vector3(d.centro.x, d.y0, d.centro.z) + Vector3(-NORMALES[d.lado].x, 0, -NORMALES[d.lado].y) * 0.5
	salir.usado.connect(_salir)
	_nodos[0].add_child(salir)
	d.acceso = salir
	for s in elementos.escaleras:
		var sube := Investigable.new()
		sube.set_meta("interior", true)
		sube.accion = "Subir"
		sube.alcance = 1.7
		sube.altura = 1.4
		sube.position = Vector3(s.pie.x, s.y_de, s.pie.y) + Vector3(s.dir.x, 0, s.dir.y) * 0.3
		sube.usado.connect(ir_por_escalera.bind(s.idx, true))
		_nodos[s.de].add_child(sube)
		s.subir = sube
		var baja := Investigable.new()
		baja.set_meta("interior", true)
		baja.accion = "Bajar"
		baja.alcance = 1.7
		baja.altura = 1.4
		baja.position = Vector3(s.fin.x, s.y_a, s.fin.y) - Vector3(s.dir.x, 0, s.dir.y) * 0.3
		baja.usado.connect(ir_por_escalera.bind(s.idx, false))
		_nodos[s.a].add_child(baja)
		s.baja = baja


func _terreno_plano() -> void:
	var m := MapaCasa.new()
	var mayor := 0.0
	for c in cuartos:
		for v: Vector2 in [c.rect.position, c.rect.end]:
			mayor = maxf(mayor, maxf(absf(v.x), absf(v.y)))
	var n := int(ceilf((mayor + MURO + 3.0) * 2.0 / 2.0)) * 2
	m.tamano = n
	m.semilla = semilla
	m.alturas.resize((n + 1) * (n + 1))
	m.suelo.resize(n * n)
	m.plantas.resize(n * n)
	m.paso.resize(n * n)
	m.paso.fill(1)
	_mapa = m
	_terreno = TerrenoLimpio.new()
	_terreno.set_meta("interior", true)
	_terreno.mapa = m
	_terreno.visible = false
	_terreno.add_to_group("terreno")
	add_child(_terreno, false, Node.INTERNAL_MODE_BACK)


# --- Muebles con cuerpo

## Da cuerpo a cada mueble de `Muebles`, ajustado a su base y solo en su piso. No cuentan las partes móviles (extras
## `mueve`), los modelos puestos sobre el mueble, lo que ya tenga cuerpo, el grupo `pasable`, ni lo pequeño, lo fino
## o lo que no toca el suelo (`PEQUENO`, `FINO`, `ALZADO`). Se puede repetir: rehace los suyos.
func cuerpos_de_muebles() -> void:
	_huellas.clear()
	var muebles := get_node_or_null("Muebles")
	if muebles == null or Engine.is_editor_hint():
		return
	for b in muebles.find_children("*", "StaticBody3D", true, false):
		if b.has_meta("cuerpo_mueble"):
			b.get_parent().remove_child(b)
			b.free()
	for h in muebles.get_children():
		if h is Node3D:
			_dar_cuerpo(h)


func _dar_cuerpo(h: Node3D) -> void:
	if h.is_in_group("pasable") or not h.find_children("*", "CollisionObject3D", true, false).is_empty():
		return
	var caja := _caja_de(h)
	if caja.size == Vector3.ZERO:
		return
	var p := piso_en(to_local(h.global_position).y)
	var pie := to_local(h.global_transform * Vector3(0, caja.position.y, 0)).y
	if maxf(caja.size.x, caja.size.z) < PEQUENO or caja.size.y < FINO or pie - pisos_y[p] > ALZADO:
		return
	# Solo en su piso: ni bajo el suelo ni a través del techo.
	var techo := pisos_y[p + 1] - LOSA if p < pisos - 1 else INF
	var y0 := maxf(pie, pisos_y[p])
	var y1 := minf(pie + caja.size.y, techo)
	if y1 - y0 < FINO:
		return
	var forma := BoxShape3D.new()
	forma.size = Vector3(caja.size.x, y1 - y0, caja.size.z)
	var n := CollisionShape3D.new()
	n.shape = forma
	n.position = Vector3(caja.get_center().x, caja.position.y + (y0 - pie) + (y1 - y0) / 2, caja.get_center().z)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "CuerpoMueble"
	cuerpo.set_meta("cuerpo_mueble", true)
	cuerpo.add_to_group("mueble")
	cuerpo.add_child(n)
	h.add_child(cuerpo)
	var r := Rect2()
	for i in 8:
		var v := Vector3(caja.position.x + caja.size.x * (i & 1), 0, caja.position.z + caja.size.z * ((i >> 1) & 1))
		var q := to_local(h.global_transform * v)
		r = Rect2(q.x, q.z, 0, 0) if i == 0 else r.expand(Vector2(q.x, q.z))
	_huellas.append({piso = p, rect = r})


## La caja del mueble en su propio espacio, sin partes móviles ni modelos que lleve encima.
func _caja_de(h: Node3D) -> AABB:
	var total := AABB()
	var primera := true
	var mallas := h.find_children("*", "MeshInstance3D", true, false)
	if h is MeshInstance3D:
		mallas.append(h)
	for m: MeshInstance3D in mallas:
		var ajeno := false
		var n: Node = m
		while n != null and n != h:
			if (n.has_meta("extras") and n.get_meta("extras") is Dictionary and n.get_meta("extras").has("mueve")) or n.scene_file_path != "":
				ajeno = true
			n = n.get_parent()
		if ajeno or m.mesh == null:
			continue
		var a: AABB = h.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		total = a if primera else total.merge(a)
		primera = false
	return total


## Si el personaje queda dentro de un mueble (o pegado a él), lo lleva al sitio libre más cercano de su piso.
func desatascar(c: Node3D) -> bool:
	var q := to_local(c.global_position)
	var p := piso_en(q.y)
	var aqui := Vector2(q.x, q.z)
	if _libre_de_muebles(p, aqui):
		return false
	for k in range(1, 40):
		for d in 16:
			var s := aqui + Vector2.from_angle(TAU * d / 16.0) * (0.1 * k)
			if _libre_de_muebles(p, s):
				c.global_position = to_global(Vector3(s.x, q.y, s.y))
				return true
	return false


func _libre_de_muebles(p: int, s: Vector2) -> bool:
	var dentro := false
	for r: Rect2 in zonas[p]:
		dentro = dentro or (minf(r.size.x, r.size.y) > 0.7 and r.grow(-0.35).has_point(s)) # la franja de un paso es más estrecha
	if not dentro:
		return false
	for h in _huellas:
		if h.piso == p and (h.rect as Rect2).grow(RADIO).has_point(s):
			return false
	for b: Rect2 in _bloqueos[p]:
		if b.grow(RADIO).has_point(s):
			return false
	return true


# --- Pisos y vista

## Pasa a ver ese piso y a pisar su suelo. No mueve al personaje.
func mostrar_piso(p: int) -> void:
	piso = clampi(p, 0, pisos - 1)
	if _mapa:
		_mapa.nivel = pisos_y[piso]
		var z: Array[Rect2] = []
		z.assign(zonas[piso])
		_mapa.zonas_piso = z
	_aplicar_visibilidad()
	piso_cambiado.emit(piso)


## Sube o baja por una escalera con un fundido corto y deja al personaje junto a su otro extremo.
func ir_por_escalera(i: int, arriba: bool) -> void:
	if Viaje.viajando() or not caminante:
		return
	var s: Dictionary = elementos.escaleras[i]
	var destino: int = s.a if arriba else s.de
	var q: Vector2 = s.llega_arriba if arriba else s.llega_abajo
	var puesto := func() -> void:
		caminante.global_position = Vector3(q.x, pisos_y[destino] + 0.05, q.y)
		caminante.velocity = Vector3.ZERO
		mostrar_piso(destino)
		if _pintor:
			_pintor.foco = caminante.global_position
	Viaje.transicion(get_tree(), caminante, puesto)


func _salir() -> void:
	Viaje.salir(self)


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or not _listo:
		return
	if not _pintor or not is_instance_valid(_pintor):
		_pintor = Pintor.de(self)
		if not _pintor:
			return
	if _pintor.archivo_estilo != _estilo_visto:
		_ajustar_estilo()
	var persp := _pintor.perspectiva
	var cam := Vector2(-_pintor.derecha.z, _pintor.derecha.x)
	var cortes: Array = [false, false, false, false]
	if not persp:
		for l in 4:
			cortes[l] = NORMALES[l].dot(cam) > CERCA
	if persp != _persp or cortes != _cortes:
		_persp = persp
		_cortes = cortes
		_aplicar_visibilidad()


## Dentro no hay niebla de suelo ni cierre, el exterior es casi negro y la luz del estilo baja a lo justo para leer la habitación.
func _ajustar_estilo() -> void:
	var e := _pintor.estilo
	_estilo_visto = _pintor.archivo_estilo
	_pintor.ajustes = {
		"niebla": 0.0,
		"capas": 0.0,
		"cierre": 150.0,
		"nieblaColor": "#" + Color(e.nieblaColor).darkened(0.88).to_html(false),
		"ambienteFuerza": e.ambienteFuerza * 0.7,
		"luzFuerza": e.luzFuerza * 0.3,
	}
	_pintor.aplicar()


func _aplicar_visibilidad() -> void:
	var editor := Engine.is_editor_hint()
	for p in _nodos.size():
		_nodos[p].visible = editor or p == piso
	for q in _partes:
		var m: MeshInstance3D = q.nodo
		match q.parte:
			"alta", "det":
				m.visible = editor or not _cortes[q.lado]
			"techo":
				m.visible = _persp and not editor
			_:
				m.visible = true
	var muebles := get_node_or_null("Muebles")
	if muebles and not editor:
		for h in muebles.get_children():
			if h is Node3D:
				Vista.ocultar(h, "piso", piso_en(h.position.y) != piso)
