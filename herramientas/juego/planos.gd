extends SceneTree
## Comprueba que el plano de cada tipo de casa es coherente: puertas y ventanas sobre su muro,
## chimeneas en su planta, pasos y escaleras bien puestos, y todas las estancias alcanzables.
## Lo lanza herramientas/juego.mjs (en `revisar`).

const TOL := 0.05
## Lo que ocupa delante de un muro lo que lo atraviesa: una puerta y una ventana.
const FONDO_PUERTA := 0.9
const FONDO_VENTANA := 0.3
const ANCHO_VENTANA := 1.0
const MEDIA_VENTANA := 0.475

var _fallos := 0
var _quien := ""


func _initialize() -> void:
	for t: int in Casa.Tipo.values():
		for habitada: bool in [true, false]:
			_quien = "%s%s" % [Casa.Tipo.keys()[t].to_lower(), "" if habitada else " (vacía)"]
			_plano(PlanoCasa.de(t, 1, habitada), habitada)
	print("> FIN")
	quit(1 if _fallos else 0)


func _mal(texto: String) -> void:
	_fallos += 1
	print("> ✗ %s: %s" % [_quien, texto])


func _plano(p: PlanoCasa, habitada: bool) -> void:
	if p.estancias.is_empty() or p.puertas.is_empty() or p.cuerpos.is_empty():
		_mal("faltan estancias, puertas o sólidos")
		return
	for i in p.estancias.size():
		var e := p.estancias[i]
		if e.tam.x <= 0 or e.tam.y <= 0 or e.tam.z <= 0:
			_mal("la estancia %d no tiene medida" % i)
		if not e.techo in ["plano", "dos_aguas", "cuatro_aguas", "quebrado"]:
			_mal("la estancia %d tiene un techo que no existe: %s" % [i, e.techo])
		if e.techo == "quebrado" and e.perfil.size() < 3:
			_mal("la estancia %d es quebrada y no trae perfil" % i)
	for d in p.puertas:
		if _estancia_mala(p, d.estancia, "una puerta"):
			continue
		var e := p.estancias[d.estancia]
		if not _en_muro(d.pie, d.giro, e, d.ancho):
			_mal("la puerta en %s no está sobre el muro de «%s»" % [d.pie, e.nombre])
		if absf(d.pie.y - e.pie.y) > 0.15 or d.pie.y + d.alto > e.pie.y + e.tam.y + TOL:
			_mal("la puerta en %s no cabe en la altura de «%s»" % [d.pie, e.nombre])
	for v in p.ventanas:
		if _estancia_mala(p, v.estancia, "una ventana"):
			continue
		var e := p.estancias[v.estancia]
		if not _en_muro(v.centro, v.giro, e, ANCHO_VENTANA):
			_mal("la ventana en %s no está sobre el muro de «%s»" % [v.centro, e.nombre])
		if v.centro.y - MEDIA_VENTANA < e.pie.y - TOL or v.centro.y + MEDIA_VENTANA > e.pie.y + e.tam.y + TOL:
			_mal("la ventana en %s se sale de la altura de «%s»" % [v.centro, e.nombre])
		if v.encendida and not habitada:
			_mal("una ventana encendida en una casa vacía")
	for c in p.chimeneas:
		if _estancia_mala(p, c.estancia, "una chimenea"):
			continue
		var e := p.estancias[c.estancia]
		var pie := Rect2(Vector2(c.pie.x, c.pie.z) - Vector2(0.3, 0.3), Vector2(0.6, 0.6))
		var planta := _planta(e)
		if not pie.intersects(planta) or not planta.grow(0.3).encloses(Rect2(Vector2(c.pie.x, c.pie.z), Vector2.ZERO)):
			_mal("la chimenea en %s no está en la planta de «%s» ni pegada a su muro" % [c.pie, e.nombre])
		if c.pie.y < e.pie.y - TOL or c.alto <= 0.0:
			_mal("la chimenea en %s arranca por debajo del suelo o no tiene alto" % c.pie)
	for s in p.pasos:
		_paso(p, s)
	for s in p.escaleras:
		_escalera(p, s)
	_alcance(p)
	if habitada:
		print("> %s: %d estancias, %d puertas, %d ventanas, %d chimeneas, %d pasos, %d escaleras" % [_quien, p.estancias.size(), p.puertas.size(), p.ventanas.size(), p.chimeneas.size(), p.pasos.size(), p.escaleras.size()])


func _estancia_mala(p: PlanoCasa, i: int, que: String) -> bool:
	if i < 0 or i >= p.estancias.size():
		_mal("%s apunta a una estancia que no existe (%d)" % [que, i])
		return true
	return false


## Hacia dónde mira un `giro`, en (x, z); solo valen los cuartos de vuelta.
func _dir(giro: float) -> Vector2:
	return Vector2(roundf(sin(giro)), roundf(cos(giro)))


func _planta(e: Dictionary) -> Rect2:
	return Rect2(Vector2(e.pie.x - e.tam.x / 2, e.pie.z - e.tam.z / 2), Vector2(e.tam.x, e.tam.z))


## ¿Está `p` sobre el muro de `e` que mira hacia `giro`, con `ancho` de hueco dentro del muro?
func _en_muro(p: Vector3, giro: float, e: Dictionary, ancho: float) -> bool:
	var d := _dir(giro)
	var de_lado := absf(d.x) > 0.5
	var mitad_d: float = e.tam.x / 2 if de_lado else e.tam.z / 2
	var mitad_l: float = e.tam.z / 2 if de_lado else e.tam.x / 2
	var plano_muro: float = (e.pie.x if de_lado else e.pie.z) + (d.x if de_lado else d.y) * mitad_d
	var fuera: float = (p.x if de_lado else p.z) - plano_muro
	var a_lo_largo: float = (p.z - e.pie.z) if de_lado else (p.x - e.pie.x)
	return absf(fuera) <= TOL and absf(a_lo_largo) + ancho / 2 <= mitad_l + TOL


## Lo que un hueco ocupa dentro de la estancia, delante de su muro.
func _zona_hueco(c: Vector3, giro: float, ancho: float, fondo: float) -> Rect2:
	return _rect_hacia(Vector2(c.x, c.z), giro, ancho, fondo, -0.5)


## Rectángulo de `ancho` y `largo` que empieza en `desde` y sigue hacia `giro` (`sentido` 0.5) o hacia atrás (-0.5).
func _rect_hacia(desde: Vector2, giro: float, ancho: float, largo: float, sentido: float) -> Rect2:
	var d := _dir(giro)
	var centro := desde + d * largo * sentido
	var tam := Vector2(largo, ancho) if absf(d.x) > 0.5 else Vector2(ancho, largo)
	return Rect2(centro - tam / 2, tam)


func _huecos(p: PlanoCasa, estancia: int, con_puertas: bool) -> Array[Rect2]:
	var r: Array[Rect2] = []
	if con_puertas:
		for d in p.puertas:
			if d.estancia == estancia:
				r.append(_zona_hueco(d.pie, d.giro, d.ancho, FONDO_PUERTA))
	for v in p.ventanas:
		if v.estancia == estancia:
			r.append(_zona_hueco(v.centro, v.giro, ANCHO_VENTANA, FONDO_VENTANA))
	return r


func _choca(r: Rect2, otros: Array[Rect2]) -> bool:
	for o in otros:
		if r.grow(-0.01).intersects(o.grow(-0.01)):
			return true
	return false


func _paso(p: PlanoCasa, s: Dictionary) -> void:
	if _estancia_mala(p, s.a, "un paso") or _estancia_mala(p, s.b, "un paso"):
		return
	var a := p.estancias[s.a]
	var b := p.estancias[s.b]
	if s.a == s.b or a.piso != b.piso:
		_mal("un paso une estancias que no están en el mismo piso (%d y %d)" % [s.a, s.b])
		return
	# Un paso es un hueco en el muro compartido: de `ancho` a lo largo del muro y 0,8 m hacia cada lado.
	var hueco := _rect_hacia(Vector2(s.centro.x, s.centro.z), s.giro, s.ancho, 0.8, 0.0)
	if not _planta(a).grow(TOL).intersects(_planta(b).grow(TOL)):
		_mal("el paso entre «%s» y «%s» une estancias que no se tocan" % [a.nombre, b.nombre])
	var d := _dir(s.giro)
	var largo := Vector2(s.ancho, 0.0) if absf(d.y) > 0.5 else Vector2(0.0, s.ancho)
	for e: Dictionary in [a, b]:
		for extremo: Vector2 in [Vector2(s.centro.x, s.centro.z) - largo / 2, Vector2(s.centro.x, s.centro.z) + largo / 2]:
			if not _planta(e).grow(TOL).has_point(extremo):
				_mal("el paso en %s no cabe en el muro compartido con «%s»" % [s.centro, e.nombre])
	if absf(s.centro.y - a.pie.y) > TOL:
		_mal("el paso en %s no está a la altura del suelo" % s.centro)
	for i: int in [s.a, s.b]:
		if _choca(hueco, _huecos(p, i, true)):
			_mal("el paso en %s tapa una puerta o ventana de «%s»" % [s.centro, p.estancias[i].nombre])


func _escalera(p: PlanoCasa, s: Dictionary) -> void:
	if _estancia_mala(p, s.de, "una escalera") or _estancia_mala(p, s.a, "una escalera"):
		return
	var de := p.estancias[s.de]
	var a := p.estancias[s.a]
	if a.piso != de.piso + 1:
		_mal("una escalera no sube un solo piso (de %d a %d)" % [de.piso, a.piso])
		return
	var subida: float = a.pie.y - de.pie.y
	if s.largo < subida:
		_mal("la escalera de «%s» a «%s» es más empinada que 45º (%.2f m para subir %.2f)" % [de.nombre, a.nombre, s.largo, subida])
	if absf(s.pie.y - de.pie.y) > TOL:
		_mal("la escalera de «%s» no arranca a la altura del suelo" % de.nombre)
	var ocupa := _rect_hacia(Vector2(s.pie.x, s.pie.z), s.giro, s.ancho, s.largo, 0.5)
	for e: Dictionary in [de, a]:
		if not _planta(e).grow(TOL).encloses(ocupa):
			_mal("la escalera de «%s» a «%s» se sale de la planta de «%s»" % [de.nombre, a.nombre, e.nombre])
	var estorbos: Array[Rect2] = _huecos(p, s.de, true) + _huecos(p, s.a, false)
	for c in p.chimeneas:
		estorbos.append(Rect2(Vector2(c.pie.x, c.pie.z) - Vector2(0.3, 0.3), Vector2(0.6, 0.6)))
	if _choca(ocupa, estorbos):
		_mal("la escalera de «%s» a «%s» tapa una puerta, una ventana o una chimenea" % [de.nombre, a.nombre])


## Toda estancia se alcanza desde una puerta, por pasos y escaleras.
func _alcance(p: PlanoCasa) -> void:
	var visto := {}
	var cola: Array[int] = []
	for d in p.puertas:
		if d.estancia >= 0 and d.estancia < p.estancias.size() and not visto.has(d.estancia):
			visto[d.estancia] = true
			cola.append(d.estancia)
	while not cola.is_empty():
		var i: int = cola.pop_back()
		var vecinos: Array[int] = []
		for s in p.pasos:
			if s.a == i:
				vecinos.append(s.b)
			elif s.b == i:
				vecinos.append(s.a)
		for s in p.escaleras:
			if s.de == i:
				vecinos.append(s.a)
			elif s.a == i:
				vecinos.append(s.de)
		for k in vecinos:
			if not visto.has(k):
				visto[k] = true
				cola.append(k)
	for i in p.estancias.size():
		if not visto.has(i):
			_mal("no se llega a «%s» desde ninguna puerta" % p.estancias[i].nombre)
