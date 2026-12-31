extends SceneTree
## Comprueba la casa amueblada (mundo/interiores/casa-tobias.tscn) caminando con físicas y pulsaciones reales (WASD y F):
##   1. Los muebles: no se atraviesan entre sí, con los muros, con el hogar ni con la escalera; no tapan la puerta ni las
##      escaleras; todo lo que se puede pisar está unido (se llega a la puerta, a las dos escaleras y al sitio donde se aparece).
##   2. No se atraviesan caminando: se empuja contra cada mueble y contra los muros desde varios lados.
##   3. Cada interacción: se camina hasta ella, se comprueba que es la que sale y se usa. Los tres cajones se pueden elegir
##      uno a uno, la llave y la carta no se ofrecen con lo suyo cerrado y el cajón con llave no abre sin ella.
##   4. El camino del paraguas: cogerlo, hablar con Tobías, dárselo y volver a hablar, y que empiece distinto tras salir y
##      volver a la escena y tras guardar y cargar.
##   5. La luz: con todo encendido y con todo apagado se lee la habitación (sin quemar), y no cambia el número de luces al andar.
## Lo lanza herramientas/juego.mjs (con ventana: sin ella no hay Interactor ni cámara).

const CARPETA := "user://partidas-prueba-casa"
const ESCENA := "res://mundo/interiores/casa-tobias.tscn"
const P := "cosa/casa-tobias/"
const CELDA := 0.125
const RADIO := 0.3
const MARGEN := 0.04

class Rejilla:
	var origen := Vector2.ZERO
	var ancho := 0
	var alto := 0
	var libre := PackedByteArray()
	var visto := PackedInt32Array()

var _fallos := 0
var _hechas := 0
var _dir := ""
var _it: Interior
var _c: Caminante
var _i: Interactor
var _v: Vineta
var _p: Pintor
var _rej := {}
var _teclas := {}
var _no_llego := 0
var _intentos := ""
var _orientado_a_mano := 0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[1] if a.size() > 1 else ""
	Memoria.carpeta = CARPETA
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_hacer()


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


func _dato(texto: String) -> void:
	print("> ", texto)


func _hacer() -> void:
	Memoria.nueva()
	await _cargar()
	_muebles_quietos()
	await _cuerpos_y_desatascar()
	await _alcanzable()
	await _no_se_atraviesa()
	await _luces_y_vista()
	await _recorrido()
	await _persistencia()
	await _paraguas()
	Memoria.nueva()
	Memoria.borrar_partida(1)
	DirAccess.remove_absolute(CARPETA)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CARPETA))
	_dato("hubo que orientar a mano al personaje %d veces (no había recta hacia la cosa)" % _orientado_a_mano)
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> FIN")
	quit(1 if _fallos else 0)


# ---------- Ayudas ----------

func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _fis(n: int) -> void:
	for k in n:
		await physics_frame


func _espera_real(ms: int) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < ms:
		await process_frame


## Carga la escena (sin borrar la memoria) y deja al personaje en la puerta.
func _cargar(entrar := true) -> void:
	_teclas.clear()
	_rej.clear()
	change_scene_to_file(ESCENA)
	await _frames(5)
	await _fis(6)
	_it = current_scene as Interior
	_c = _it.find_child("Caminante", true, false) as Caminante
	_i = _it.find_child("Interactor", true, false) as Interactor
	_v = _it.find_child("Vineta", true, false) as Vineta
	_p = get_first_node_in_group("pintor") as Pintor
	var pp := _it.find_child("PrimeraPersona", true, false) as PrimeraPersona
	if pp:
		pp.capturar_raton = false
	if entrar:
		var e := _it.entrada()
		_c.global_position = e.posicion + Vector3(0, 0.05, 0)
		_c.modelo.rotation.y = e.giro
		_it.mostrar_piso(0)
	await _frames(20)


func _nodo(ruta: String) -> Node:
	return _it.get_node(ruta)


func _inv(ruta: String) -> Investigable:
	return _it.get_node("Muebles/" + ruta) as Investigable


func _evento(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tecla(k: Key, pulsada: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pulsada
	_evento(e)


func _pulsar(k: Key) -> void:
	_tecla(k, true)
	await process_frame
	_tecla(k, false)
	await _frames(3)


## Mantiene pulsadas (o suelta) las teclas de dirección que pide `d`, en el mundo. 8 direcciones, como en un teclado.
func _dirigir(d: Vector3) -> void:
	var der := _p.derecha
	var abajo := der.cross(Vector3.UP)
	var x := d.dot(der)
	var y := d.dot(abajo)
	var m := maxf(absf(x), absf(y))
	var quiere := {
		KEY_D: m > 0.0 and x > m * 0.4,
		KEY_A: m > 0.0 and x < -m * 0.4,
		KEY_S: m > 0.0 and y > m * 0.4,
		KEY_W: m > 0.0 and y < -m * 0.4,
	}
	for k: Key in quiere:
		if quiere[k] != _teclas.get(k, false):
			_tecla(k, quiere[k])
			_teclas[k] = quiere[k]


func _soltar() -> void:
	_dirigir(Vector3.ZERO)


func _hasta(cond: Callable, maximo := 240) -> bool:
	for k in maximo:
		if cond.call():
			return true
		await process_frame
	return cond.call()


## Camina en línea recta con las teclas hasta el punto. Falso si se atasca.
func _ir_recto(w: Vector3, tol := 0.18, maximo := 500) -> bool:
	var mejor := INF
	var sin := 0
	for k in maximo:
		var d := w - _c.global_position
		d.y = 0.0
		if d.length() < tol:
			_soltar()
			return true
		_dirigir(d)
		await physics_frame
		if d.length() < mejor - 0.01:
			mejor = d.length()
			sin = 0
		else:
			sin += 1
		if sin > 80:
			break
	_soltar()
	return false


# ---------- Rejilla de lo que se pisa ----------

func _forma() -> CylinderShape3D:
	var f := CylinderShape3D.new()
	f.radius = RADIO + MARGEN
	f.height = 1.6
	return f


func _rejilla(piso: int) -> Rejilla:
	if _rej.has(piso):
		return _rej[piso]
	var zona := Rect2(_it.zonas[piso][0])
	for r: Rect2 in _it.zonas[piso]:
		zona = zona.merge(r)
	var g := Rejilla.new()
	g.origen = zona.position
	g.ancho = ceili(zona.size.x / CELDA)
	g.alto = ceili(zona.size.y / CELDA)
	g.libre.resize(g.ancho * g.alto)
	g.visto.resize(g.ancho * g.alto)
	g.visto.fill(-1)
	var par := PhysicsShapeQueryParameters3D.new()
	par.shape = _forma()
	par.exclude = [_c.get_rid()]
	var espacio := _c.get_world_3d().direct_space_state
	for i in g.ancho * g.alto:
		var d := g.origen + Vector2((i % g.ancho + 0.5) * CELDA, (i / g.ancho + 0.5) * CELDA)
		var dentro := false
		for r: Rect2 in _it.zonas[piso]:
			dentro = dentro or r.has_point(d)
		if not dentro:
			continue
		par.transform.origin = Vector3(d.x, _it.pisos_y[piso] + 0.05 + 0.85, d.y)
		if espacio.intersect_shape(par, 1).is_empty():
			g.libre[i] = 1
	_rej[piso] = g
	return g


func _celda(g: Rejilla, p: Vector3) -> int:
	var x := floori((p.x - g.origen.x) / CELDA)
	var y := floori((p.z - g.origen.y) / CELDA)
	return y * g.ancho + x if x >= 0 and y >= 0 and x < g.ancho and y < g.alto else -1


func _centro(g: Rejilla, i: int, y: float) -> Vector3:
	return Vector3(g.origen.x + (i % g.ancho + 0.5) * CELDA, y, g.origen.y + (i / g.ancho + 0.5) * CELDA)


## La celda libre más cercana a un punto (o la misma, si está libre), o -1.
func _libre_cerca(g: Rejilla, p: Vector3, radio := 5) -> int:
	var c0 := _celda(g, p)
	if c0 >= 0 and g.libre[c0]:
		return c0
	var mejor := -1
	var d_mejor := INF
	for k in radio * 2 + 1:
		for j in radio * 2 + 1:
			var x := (c0 % g.ancho if c0 >= 0 else 0) + k - radio
			var y := (c0 / g.ancho if c0 >= 0 else 0) + j - radio
			if x < 0 or y < 0 or x >= g.ancho or y >= g.alto:
				continue
			var i := y * g.ancho + x
			if g.libre[i]:
				var d := _centro(g, i, 0).distance_to(Vector3(p.x, 0, p.z))
				if d < d_mejor:
					d_mejor = d
					mejor = i
	return mejor


func _rellenar(g: Rejilla, inicio: int) -> void:
	g.visto.fill(-1)
	if inicio < 0 or not g.libre[inicio]:
		return
	g.visto[inicio] = inicio
	var cola := PackedInt32Array([inicio])
	var i := 0
	while i < cola.size():
		var a := cola[i]
		i += 1
		var x := a % g.ancho
		for k: int in [a - 1 if x > 0 else -1, a + 1 if x < g.ancho - 1 else -1, a - g.ancho, a + g.ancho]:
			if k >= 0 and k < g.visto.size() and g.libre[k] and g.visto[k] < 0:
				g.visto[k] = a
				cola.append(k)


## Rellena desde donde está el personaje.
func _rellenar_desde_aqui(piso: int) -> Rejilla:
	var g := _rejilla(piso)
	_rellenar(g, _libre_cerca(g, _c.global_position))
	return g


## Camina con las teclas por el camino que dio el relleno hasta esa celda.
func _andar_a(g: Rejilla, destino: int, y: float) -> bool:
	var camino: Array[int] = []
	var k := destino
	while k >= 0 and g.visto[k] != k:
		camino.append(k)
		k = g.visto[k]
	camino.reverse()
	# Solo las esquinas: entre dos esquinas se va en línea recta.
	var puntos: Array[Vector3] = []
	for n in camino.size():
		var antes := camino[n - 1] if n > 0 else k
		var despues := camino[n + 1] if n + 1 < camino.size() else -1
		if despues < 0 or (camino[n] - antes) != (despues - camino[n]):
			puntos.append(_centro(g, camino[n], y))
	for w in puntos:
		if not await _ir_recto(w, 0.2):
			return false
	return true


func _piso_actual() -> int:
	return _it.piso


func _y_piso() -> float:
	return _it.pisos_y[_it.piso] + 0.05


## Va andando a un punto libre del piso.
func _ir_a(p: Vector3) -> bool:
	var g := _rellenar_desde_aqui(_piso_actual())
	var d := _libre_cerca(g, p, 4)
	if d < 0 or g.visto[d] < 0:
		return false
	return await _andar_a(g, d, _y_piso())


## Va junto a una cosa por el lado que mira el mueble y se queda mirándola. Prueba otros lados si no se puede.
func _junto(cosa: Node3D, dist := 0.9, giros := PackedFloat32Array()) -> bool:
	var g := _rellenar_desde_aqui(_piso_actual())
	var t := cosa.global_position
	var padre := cosa.get_parent() as Node3D
	var frente := Vector2(padre.global_basis.z.x, padre.global_basis.z.z).normalized() if padre else Vector2.DOWN
	var angulos: Array[float] = [0.0]
	for s in [15.0, 30.0, 45.0, 60.0, 90.0, 120.0, 150.0, 180.0]:
		angulos.append(s)
		angulos.append(-s)
	if not giros.is_empty():
		angulos = []
		for q in giros:
			angulos.append(q)
	var y := _y_piso()
	for a in angulos:
		var dir := frente.rotated(deg_to_rad(a))
		var parada := Vector3(t.x + dir.x * dist, y, t.z + dir.y * dist)
		var cs := _celda(g, parada)
		if cs < 0 or not g.libre[cs]:
			continue
		# Se llega por una recta hacia la cosa de al menos medio metro: así el personaje acaba mirándola.
		for tramo in [1.1, 0.8, 0.55]:
			var previa := Vector3(t.x + dir.x * (dist + tramo), y, t.z + dir.y * (dist + tramo))
			var cp := _celda(g, previa)
			if cp < 0 or not g.libre[cp] or g.visto[cp] < 0:
				continue
			var recto := true
			for q in 11:
				var cq := _celda(g, previa.lerp(parada, q / 10.0))
				recto = recto and cq >= 0 and g.libre[cq] == 1
			if not recto:
				continue
			if not await _andar_a(g, cp, y) or not await _ir_recto(previa, 0.1) or not await _ir_recto(parada, 0.1):
				break
			await _frames(45)
			return true
	# Sin una recta hacia la cosa (muebles de por medio): se va al sitio por donde se pueda y se mira a la cosa.
	for a in angulos:
		var dir := frente.rotated(deg_to_rad(a))
		var parada := Vector3(t.x + dir.x * dist, y, t.z + dir.y * dist)
		var cs := _celda(g, parada)
		if cs < 0 or not g.libre[cs] or g.visto[cs] < 0:
			continue
		if not await _andar_a(g, cs, y):
			continue
		_c.modelo.rotation.y = atan2(t.x - _c.global_position.x, t.z - _c.global_position.z)
		_orientado_a_mano += 1
		await _frames(45)
		return true
	return false


func _quien() -> String:
	return "nadie" if _i._elegido == null else str(_i._elegido.get_path()).replace("/root/Interior/", "")


## Qué puntúa cada cosa desde donde está el personaje (para entender por qué sale una y no otra).
func _puntos() -> String:
	var r := PackedStringArray()
	for n in get_nodes_in_group("investigable"):
		var cosa := n as Investigable
		if cosa == null or not _it.is_ancestor_of(cosa):
			continue
		var pt: float = _i._puntuar(cosa, cosa == _i._elegido)
		if pt < INF:
			r.append("%s %.2f" % [str(cosa.name), pt])
	return ", ".join(r)


func _elegida(cosa: Investigable) -> bool:
	return _i._elegido == cosa


## Pulsa F (o R) y espera a que se acabe lo que provoca.
func _usar(cosa: Investigable, segunda := false) -> void:
	await _pulsar(KEY_R if segunda else KEY_F)
	await _frames(40)


func _cerrar_vineta() -> void:
	for k in 40:
		if not _v.abierta():
			return
		await _pulsar(KEY_F)
		await _frames(4)


func _cerrar_lector(cosa: Legible) -> void:
	if cosa.leyendo():
		await _pulsar(KEY_ESCAPE)
		await _frames(10)


## Va junto a la cosa y se mueve (más cerca, más lejos, por otros lados) hasta que sale ella, como quien juega. Falso si
## ningún sitio sirve.
func _hasta_que_salga(cosa: Investigable, dist := 0.9, giros := PackedFloat32Array()) -> bool:
	var llego := false
	_intentos = ""
	for k in [1.0, 0.65, 1.3, 0.45, 1.7]:
		if await _junto(cosa, dist * k, giros):
			llego = true
			_intentos += " [%.2f,%.2f mira %.0f° →%s | %s]" % [_c.global_position.x, _c.global_position.z, rad_to_deg(_c.modelo.rotation.y), _quien().get_file(), _puntos()]
			if _elegida(cosa):
				return true
	if not llego:
		_no_llego += 1
	return false


## Va junto, comprueba que es la que sale y la usa. Devuelve si salió.
func _hacer_con(cosa: Investigable, texto: String, dist := 0.9, giros := PackedFloat32Array(), segunda := false) -> bool:
	var sale := await _hasta_que_salga(cosa, dist, giros)
	_ok(sale, "%s: se llega y es la cosa que sale (la cosa en %s; probado:%s; puntos: %s)" % [texto, cosa.global_position, _intentos, _puntos()])
	if sale:
		await _usar(cosa, segunda)
	return sale


# ---------- 1. Los muebles entre sí ----------

func _muebles_quietos() -> void:
	var hs := _it._huellas
	_ok(hs.size() >= 8, "hay cuerpos de muebles (%d)" % hs.size())
	for a in hs.size():
		var ra: Rect2 = hs[a].rect
		var zona: Rect2 = _it.zonas[hs[a].piso][0]
		_ok(zona.grow(0.01).encloses(ra), "un mueble sale del muro en el piso %d: %s en %s" % [hs[a].piso, ra, zona])
		for b in range(a + 1, hs.size()):
			if hs[a].piso == hs[b].piso:
				_ok(not ra.grow(-0.02).intersects((hs[b].rect as Rect2).grow(-0.02)), "dos muebles se atraviesan: %s y %s" % [ra, hs[b].rect])
		for bl: Rect2 in _it._bloqueos[hs[a].piso]:
			_ok(not ra.grow(-0.02).intersects(bl), "un mueble atraviesa el hogar o la escalera: %s con %s" % [ra, bl])
	# La puerta: la franja de un metro frente a ella queda libre.
	var d: Dictionary = _it.elementos.puertas[0]
	var n: Vector2 = Interior.NORMALES[d.lado]
	var plano := Vector2(d.plano.x, d.plano.z)
	var franja: Rect2
	if absf(n.y) > 0.5:
		franja = Rect2(d.a0, minf(plano.y, plano.y - n.y * 1.0), d.a1 - d.a0, 1.0)
	else:
		franja = Rect2(minf(plano.x, plano.x - n.x * 1.0), d.a0, 1.0, d.a1 - d.a0)
	for h in hs:
		_ok(h.piso != d.piso or not (h.rect as Rect2).intersects(franja), "un mueble tapa la puerta: %s con %s" % [h.rect, franja])
	# Las escaleras: ni un mueble en el hueco ni donde se aparece al subir o bajar.
	for s: Dictionary in _it.elementos.escaleras:
		for h in hs:
			for q in [[s.de, s.llega_abajo], [s.a, s.llega_arriba]]:
				if h.piso == q[0]:
					var llegada: Vector2 = q[1]
					_ok(not (h.rect as Rect2).intersects(Rect2(llegada - Vector2(0.4, 0.4), Vector2(0.8, 0.8))), "un mueble tapa donde se aparece por la escalera: %s con %s" % [h.rect, llegada])
	# Con físicas de verdad: ningún cuerpo de mueble toca otra cosa (muros, hogar, Tobías, otros muebles).
	var espacio := _c.get_world_3d().direct_space_state
	var cuerpos := _it.find_children("CuerpoMueble", "StaticBody3D", true, false)
	_ok(cuerpos.size() == hs.size(), "hay un cuerpo por cada huella (%d y %d)" % [cuerpos.size(), hs.size()])
	for cu: StaticBody3D in cuerpos:
		for f: CollisionShape3D in cu.find_children("*", "CollisionShape3D", false, false):
			var caja := (f.shape as BoxShape3D).duplicate() as BoxShape3D
			caja.size -= Vector3(0.06, 0.06, 0.06)
			var par := PhysicsShapeQueryParameters3D.new()
			par.shape = caja
			par.transform = f.global_transform
			par.exclude = [cu.get_rid(), _c.get_rid()]
			for r in espacio.intersect_shape(par, 8):
				var otro := r.collider as Node
				_ok(false, "el cuerpo de %s toca a %s" % [cu.get_parent().name, otro.get_path()])


## Qué muebles tienen cuerpo y cuáles no (lo pequeño, lo fino, lo colgado y lo puesto sobre otra cosa no), y que `desatascar`
## saca al personaje de dentro de un mueble.
func _cuerpos_y_desatascar() -> void:
	var con_cuerpo := ["Alacena", "Fogon", "Mesa", "SillaNorte", "SillaSur", "Butaca", "Armario", "MesillaCama", "Cama", "Arcon", "Escritorio", "Espejo", "ButacaArriba", "MesillaButaca"]
	var sin_cuerpo := ["Alfombra", "AlfombraArriba", "Paraguas", "Radio", "QuinqueMesa", "Vajilla", "Olla", "Vela", "Libro", "Telefono", "Cuadro", "RelojPared", "QuinqueButaca"]
	var muebles := _it.get_node("Muebles")
	for n in con_cuerpo:
		_ok(muebles.get_node(n).get_node_or_null("CuerpoMueble") != null, "%s tendría que tener cuerpo" % n)
	for n in sin_cuerpo:
		var m := muebles.get_node_or_null(n)
		_ok(m != null and m.get_node_or_null("CuerpoMueble") == null, "%s no tendría que tener cuerpo" % n)
	_ok((muebles.get_node("Tobias") as Node3D).get_node_or_null("CuerpoMueble") == null, "Tobías lleva su cuerpo y no el de mueble")
	# Dentro de la mesa, y dentro del armario de arriba: `desatascar` lo saca a un sitio libre.
	for q: Array in [["Mesa", 0], ["Armario", 1]]:
		var m := muebles.get_node(q[0]) as Node3D
		_it.mostrar_piso(q[1])
		_c.global_position = m.global_position + Vector3(0, 0.05, 0)
		await _fis(2)
		var movido := _it.desatascar(_c)
		var l := _it.to_local(_c.global_position)
		_ok(movido, "%s: dentro del mueble, desatascar lo mueve" % q[0])
		_ok(_it._libre_de_muebles(q[1], Vector2(l.x, l.z)) and absf(l.y - _it.pisos_y[q[1]]) < 0.3, "%s: desatascar lo deja en un sitio libre (%s)" % [q[0], l])
		_ok(not _it.desatascar(_c), "%s: ya libre, desatascar no lo vuelve a mover" % q[0])
	_it.mostrar_piso(0)
	_c.global_position = _it.entrada().posicion + Vector3(0, 0.05, 0)
	await _frames(3)


# ---------- 1b. Se llega a todo ----------

func _alcanzable() -> void:
	for p in 2:
		_it.mostrar_piso(p)
		var y := _it.pisos_y[p] + 0.05
		var g := _rejilla(p)
		# Desde donde se aparece en cada piso: al entrar (abajo), al subir (arriba) y al bajar (abajo).
		var inicios := {}
		if p == 0:
			inicios["la puerta"] = _it.entrada().posicion
		for s: Dictionary in _it.elementos.escaleras:
			if s.de == p:
				inicios["la escalera (al bajar)"] = Vector3(s.llega_abajo.x, y, s.llega_abajo.y)
			if s.a == p:
				inicios["la escalera (al subir)"] = Vector3(s.llega_arriba.x, y, s.llega_arriba.y)
		var total := 0
		for i in g.libre.size():
			total += g.libre[i]
		for q: String in inicios:
			var ini := _libre_cerca(g, inicios[q], 3)
			var junto := ini >= 0 and _centro(g, ini, 0).distance_to(Vector3(inicios[q].x, 0, inicios[q].z)) < 0.3
			_ok(junto, "piso %d: donde se aparece desde %s no hay donde pisar a menos de 30 cm" % [p, q])
			_rellenar(g, ini)
			var llega := g.visto.size() - g.visto.count(-1)
			var sin_llegar := ""
			if llega != total:
				for i in g.libre.size():
					if g.libre[i] and g.visto[i] < 0:
						sin_llegar += " (%.2f, %.2f)" % [_centro(g, i, 0).x, _centro(g, i, 0).z]
			if llega < total * 0.97:
				_dibujar(g)
			_ok(llega >= total * 0.97, "piso %d: desde %s solo se llega a %d de %d celdas libres; sin llegar:%s" % [p, q, llega, total, sin_llegar.substr(0, 400)])
			# Los botones: Salir, Subir y Bajar se alcanzan (a menos de su alcance).
			var botones: Array[Investigable] = []
			if p == 0:
				botones.append_array(_botones("Salir"))
			botones.append_array(_botones("Subir" if p == 0 else "Bajar"))
			for b in botones:
				var cerca := false
				for i in g.visto.size():
					if g.visto[i] >= 0 and Vector2(_centro(g, i, 0).x - b.global_position.x, _centro(g, i, 0).z - b.global_position.z).length() < b.alcance - 0.3:
						cerca = true
						break
				_ok(cerca, "piso %d: no se llega a «%s» desde %s" % [p, b.accion, q])
	_it.mostrar_piso(0)


## El mapa de lo que se pisa, para ver qué falla: «#» no se pisa, «.» se llega, «o» se pisaría pero no se llega.
func _dibujar(g: Rejilla) -> void:
	for y in g.alto:
		var fila := ""
		for x in g.ancho:
			var i := y * g.ancho + x
			fila += "#" if not g.libre[i] else ("." if g.visto[i] >= 0 else "o")
		print("> ", fila)


func _botones(accion: String) -> Array[Investigable]:
	var r: Array[Investigable] = []
	for n in get_nodes_in_group("investigable"):
		if n is Investigable and (n as Investigable).accion == accion and _it.is_ancestor_of(n):
			r.append(n)
	return r


# ---------- 2. No se atraviesa caminando ----------

func _no_se_atraviesa() -> void:
	var muebles_empujados := 0
	for p in 2:
		_it.mostrar_piso(p)
		var y := _it.pisos_y[p] + 0.05
		var aparece: Vector2 = _it.elementos.escaleras[0].llega_arriba if p == 1 else Vector2(_it.entrada().posicion.x, _it.entrada().posicion.z)
		_c.global_position = Vector3(aparece.x, y, aparece.y)
		await _fis(3)
		# Para cada mueble: empuja hacia su centro desde donde se puede, y comprueba que no entra en su caja.
		for cu: StaticBody3D in _it.find_children("CuerpoMueble", "StaticBody3D", true, false):
			if _it.piso_en(_it.to_local(cu.global_position).y) != p:
				continue
			var forma := (cu.get_child(0) as CollisionShape3D)
			var caja := (forma.shape as BoxShape3D).size
			var centro := forma.global_position
			var dentro := 0
			for a: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0.7, 0.7), Vector2(-0.7, 0.7), Vector2(0.7, -0.7), Vector2(-0.7, -0.7)]:
				var origen := Vector2(centro.x, centro.z) + a * (maxf(caja.x, caja.z) / 2.0 + 0.9)
				var g := _rellenar_desde_aqui(p)
				var cel := _celda(g, Vector3(origen.x, y, origen.y))
				if cel < 0 or g.visto[cel] < 0:
					continue
				if not await _andar_a(g, cel, y):
					continue
				var hacia := Vector3(centro.x - _c.global_position.x, 0, centro.z - _c.global_position.z)
				for k in 90:
					_dirigir(hacia)
					await physics_frame
					var l := forma.to_local(_c.global_position)
					if absf(l.x) < caja.x / 2.0 - 0.02 and absf(l.z) < caja.z / 2.0 - 0.02:
						dentro += 1
				_soltar()
				await _fis(2)
				muebles_empujados += 1
			_ok(dentro == 0, "un mueble se atraviesa caminando (%s, piso %d): %d cuadros dentro" % [cu.get_parent().name, p, dentro])
		# Contra los muros: hacia cada lado, desde el centro libre más cercano.
		var zona: Rect2 = _it.zonas[p][0]
		var fuera := 0
		for a: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			var g := _rellenar_desde_aqui(p)
			var cel := _libre_cerca(g, Vector3(zona.get_center().x, y, zona.get_center().y + 0.4))
			if cel < 0 or g.visto[cel] < 0 or not await _andar_a(g, cel, y):
				continue
			for k in 220:
				_dirigir(Vector3(a.x, 0, a.y))
				await physics_frame
				var q := Vector2(_c.global_position.x, _c.global_position.z)
				if not zona.grow(0.05).has_point(q):
					fuera += 1
			_soltar()
		_ok(fuera == 0, "se sale de la habitación empujando contra los muros (piso %d, %d cuadros)" % [p, fuera])
		_ok(absf(_c.global_position.y - y) < 0.5, "el personaje cambia de altura andando")
	_dato("se ha empujado %d veces contra muebles y muros" % muebles_empujados)
	_it.mostrar_piso(0)
	_c.global_position = _it.entrada().posicion + Vector3(0, 0.05, 0)
	await _frames(5)


# ---------- 5. La luz ----------

func _luminosidad(img: Image, zona: Rect2i) -> Dictionary:
	var suma := 0.0
	var quemado := 0
	var oscuro := 0
	var sat := 0.0
	var n := 0
	for y in range(zona.position.y, zona.end.y, 2):
		for x in range(zona.position.x, zona.end.x, 2):
			var c := img.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			suma += l
			sat += c.s
			n += 1
			if minf(c.r, minf(c.g, c.b)) > 0.93:
				quemado += 1
			if l < 0.06:
				oscuro += 1
	return {media = suma / maxf(n, 1), quemado = float(quemado) / maxf(n, 1), oscuro = float(oscuro) / maxf(n, 1), saturacion = sat / maxf(n, 1)}


func _encender_todo(encender: bool) -> void:
	for n in get_nodes_in_group("investigable"):
		if n is Encendible and _it.is_ancestor_of(n) and (n as Encendible).encendido() != encender:
			(n as Encendible).usar_accion(0)


func _luces_visibles() -> int:
	var k := 0
	for l in _it.find_children("*", "Light3D", true, false):
		if l.is_visible_in_tree() and (l is OmniLight3D or l is SpotLight3D):
			k += 1
	return k


func _luces_y_vista() -> void:
	var medidas := {}
	for p in 2:
		_it.mostrar_piso(p)
		var y := _it.pisos_y[p]
		# La cámara en el centro del piso, sin botones ni panel, con el personaje fuera del cuadro.
		_c.global_position = Vector3(0.0, y + 0.05, 2.3)
		_encuadrar(Vector3(0, y, 0.2))
		await _frames(30)
		for encendido in [false, true]:
			_encender_todo(encendido)
			await _frames(40)
			var img := root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var t := img.get_size()
			var m := _luminosidad(img, Rect2i(int(t.x * 0.3), int(t.y * 0.25), int(t.x * 0.4), int(t.y * 0.5)))
			var etiqueta := "piso %d, %s" % [p, "todo encendido" if encendido else "todo apagado"]
			medidas[etiqueta] = m
			_dato("luz %s: media %.3f, saturación %.2f, quemado %.2f%%, muy oscuro %.1f%%, %d luces" % [etiqueta, m.media, m.saturacion, m.quemado * 100.0, m.oscuro * 100.0, _luces_visibles()])
			_ok(m.quemado < 0.02, "%s: se quema el %.1f%% de la imagen" % [etiqueta, m.quemado * 100.0])
			_ok(m.media > 0.07 and m.media < 0.6, "%s: luminosidad media %.3f fuera de lo legible" % [etiqueta, m.media])
			_ok(m.oscuro < 0.45, "%s: el %.0f%% de la zona central está casi negro" % [etiqueta, m.oscuro * 100.0])
			_ok(_luces_visibles() <= 8, "%s: %d luces visibles a la vez, más de las 8 que admite Compatibility" % [etiqueta, _luces_visibles()])
			if _dir != "":
				img.save_png("%s/luz-piso%d-%s.png" % [_dir, p, "on" if encendido else "off"])
		# Que encendido se lea mejor, pero sin pasarse del doble.
		var a: Dictionary = medidas["piso %d, todo apagado" % p]
		var b: Dictionary = medidas["piso %d, todo encendido" % p]
		_ok(b.media >= a.media * 0.98 and b.media < a.media * 2.0 + 0.05, "piso %d: encendido %.3f contra apagado %.3f" % [p, b.media, a.media])
		_ok(b.quemado <= a.quemado + 0.005, "piso %d: encender las luces quema %.2f%% más de la imagen" % [p, (b.quemado - a.quemado) * 100.0])
		_encender_todo(false)
		# Sin parpadeos al andar: ni las luces visibles ni los halos que pinta el Pintor cambian mientras se camina.
		_encender_todo(true)
		await _frames(10)
		var base := _luces_visibles()
		var halos := _halos()
		var cambios := 0
		var g := _rellenar_desde_aqui(p)
		var recorrido := 0
		for i in range(0, g.visto.size(), 23):
			if g.visto[i] < 0 or recorrido >= 14:
				continue
			recorrido += 1
			if not await _andar_a(g, i, y + 0.05):
				break
			if _luces_visibles() != base or _halos() != halos:
				cambios += 1
			_rellenar(g, i)
		_ok(cambios == 0, "piso %d: cambian las luces o los halos al andar (%d veces)" % [p, cambios])
		_ok(halos <= 8, "piso %d: %d halos, el Pintor solo pinta 8" % [p, halos])
		_encender_todo(false)
	_it.mostrar_piso(0)
	_c.global_position = _it.entrada().posicion + Vector3(0, 0.05, 0)
	_p.seguir = _c
	await _frames(5)


## La cámara quieta mirando ese punto, a 8 m de alto, y sin el panel del probador ni el botón.
func _encuadrar(foco: Vector3) -> void:
	for n in _it.find_children("*", "CanvasLayer", true, false):
		if n is Probador:
			n.visible = false
	_i.visible = false
	_p.seguir = null
	_p.foco = foco
	_p.metros_min = minf(_p.metros_min, 8.0)
	_p.metros_max = maxf(_p.metros_max, 8.0)
	_p._metros_meta = 8.0
	_p.metros = 8.0


func _halos() -> int:
	var k := 0
	for f in _p._focos:
		if f.is_visible_in_tree():
			k += 1
	return k


# ---------- 3. Cada interacción ----------

func _recorrido() -> void:
	Memoria.nueva()
	await _cargar()
	# --- Planta baja: cocina y estar ---
	var llave := _inv("Alacena/CogerLlave") as Cogible
	var alacena := _inv("Alacena/AbrirAlacena") as Abrible
	var carta := _inv("Escritorio/escritorio/cuerpo/cajon3/Carta/LeerCarta") as Legible
	_ok(llave.ofrecidas().is_empty() and carta.ofrecidas().is_empty(), "la llave y la carta no se ofrecen con lo suyo cerrado")
	await _junto(llave, 0.6)
	_ok(not _elegida(llave), "con la alacena cerrada, de pie ante la llave no sale la llave (sale «%s»)" % _quien())
	await _hacer_con(alacena, "alacena", 0.9)
	_ok(alacena.abierto() and Memoria.leer(P + "alacena/abierto") == true, "la alacena se abre y lo recuerda")
	_ok(not llave.ofrecidas().is_empty(), "con la alacena abierta se ofrece la llave")
	var llego := await _junto(llave, 0.65, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0]))
	_ok(llego and _elegida(llave), "junto a la alacena abierta sale «Coger la llave» (sale «%s», en %s, puntos: %s)" % [_quien(), _c.global_position, _puntos()])
	_ok(not Memoria.lleva("llave"), "todavía no lleva la llave")
	var cerrar_antes := await _hasta_que_salga(alacena, 1.05, PackedFloat32Array([0.0, 20.0, -20.0, 45.0, -45.0]))
	_ok(cerrar_antes, "un paso atrás sale otra vez «Cerrar la alacena» (probado:%s; puntos: %s)" % [_intentos, _puntos()])
	await _junto(llave, 0.65, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0]))
	if _elegida(llave):
		await _usar(llave)
	_ok(Memoria.lleva("llave"), "se coge la llave")
	_ok(not llave.objetivo.visible, "la llave desaparece de la alacena")
	await _hacer_con(alacena, "alacena (cerrar)", 1.05, PackedFloat32Array([0.0, 20.0, -20.0]))
	_ok(not alacena.abierto(), "la alacena se cierra")

	await _hacer_con(_inv("Fogon/AbrirFogon"), "fogón", 0.4, PackedFloat32Array([0.0, 20.0, -20.0]))
	_ok((_inv("Fogon/AbrirFogon") as Abrible).abierto(), "la puerta del fogón se abre")
	await _hacer_con(_inv("Fogon/AbrirFogon"), "fogón (cerrar)", 0.4, PackedFloat32Array([0.0, 20.0, -20.0]))
	_ok(not (_inv("Fogon/AbrirFogon") as Abrible).abierto(), "la puerta del fogón se cierra")

	for q: Array in [["QuinqueMesa/EncenderQuinqueMesa", "quinqué de la mesa"], ["Radio/EncenderRadio", "radio"]]:
		var e := _inv(q[0]) as Encendible
		await _hacer_con(e, q[1], 0.7)
		_ok(e.encendido(), "%s: se enciende" % q[1])
		for l in e.get_parent().find_children("*", "Light3D", true, false):
			_ok(l.visible, "%s: su luz se enciende" % q[1])
		await _hacer_con(e, q[1] + " (apagar)", 0.7)
		_ok(not e.encendido(), "%s: se apaga" % q[1])
		for l in e.get_parent().find_children("*", "Light3D", true, false):
			_ok(not l.visible, "%s: su luz se apaga" % q[1])
	var cuadro := _inv("Cuadro/MirarCuadro")
	if await _hacer_con(cuadro, "cuadro", 0.6):
		_ok(_v.abierta(), "cuadro: sale el texto")
	await _cerrar_vineta()
	# Tobías se ofrece «Hablar» (la conversación entera se prueba aparte).
	var t := (_nodo("Muebles/Tobias") as Npc).investigable
	_ok(await _hasta_que_salga(t, 0.9, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0, 90.0, -90.0])), "junto a Tobías sale «Hablar» (probado:%s)" % _intentos)

	# --- Escalera: de verdad, hasta el botón y F ---
	await _subir(true)
	_ok(_it.piso == 1 and absf(_c.global_position.y - (_it.pisos_y[1] + 0.05)) < 0.02, "se sube por la escalera (piso %d, y %.2f)" % [_it.piso, _c.global_position.y])

	# --- Planta alta: sin llave ---
	var abajo := _inv("Escritorio/AbrirCajonAbajo") as Abrible
	_ok(await _junto(abajo, 0.45, PackedFloat32Array([0.0, 8.0, -8.0])) and _elegida(abajo), "el cajón de abajo sale junto a él (sale «%s», en %s, puntos: %s)" % [_quien(), _c.global_position, _puntos()])
	Memoria.soltar("llave") # se prueba sin llave aunque ya se haya cogido
	await _usar(abajo)
	_ok(not abajo.abierto(), "sin la llave el cajón de abajo no abre")
	_ok(_v.abierta(), "sin la llave dice que está cerrado con llave")
	await _cerrar_vineta()
	_ok(carta.ofrecidas().is_empty(), "con el cajón cerrado no se ofrece la carta")
	Memoria.coger("llave")

	# Los tres cajones, uno a uno, moviéndose: se anda de izquierda a derecha por delante del escritorio.
	var cajones: Array[Abrible] = [_inv("Escritorio/AbrirCajonArriba") as Abrible, _inv("Escritorio/AbrirCajonMedio") as Abrible, abajo]
	var visto := {}
	var escritorio := _inv("Escritorio/AbrirCajonArriba").get_parent() as Node3D
	var pasos_x := [-0.35, -0.1, 0.15, 0.4, 0.62, 0.85, 1.05]
	await _ir_a(escritorio.to_global(Vector3(pasos_x[0], 0, 1.2)))
	for px: float in pasos_x:
		await _ir_recto(escritorio.to_global(Vector3(px, 0, 0.8)), 0.1)
		await _frames(35)
		visto[_quien()] = true
	_dato("al andar por delante del escritorio salen: %s" % ", ".join(PackedStringArray(visto.keys())))
	for cj in cajones:
		_ok(visto.has(str(cj.get_path()).replace("/root/Interior/", "")), "andando se puede elegir «%s»" % cj.accion)
	# Cada uno, parado ante él, y se abre solo él.
	var nombres := ["cajon1", "cajon2", "cajon3"]
	for k in 3:
		var cj := cajones[k]
		var llego_k := await _junto(cj, 0.45, PackedFloat32Array([0.0, 8.0, -8.0]))
		_ok(llego_k and _elegida(cj), "parado ante «%s» sale él (sale «%s», en %s, puntos: %s)" % [cj.accion, _quien(), _c.global_position, _puntos()])
		await _usar(cj)
		_ok(cj.abierto(), "«%s» se abre" % cj.accion)
		for j in 3:
			var parte := escritorio.find_child(nombres[j], true, false) as Node3D
			var fuera := parte.position.z > 0.3 + 0.2
			_ok(fuera == (j == k), "al abrir «%s», el %s %s" % [cj.accion, nombres[j], "está fuera" if fuera else "sigue dentro"])
		_ok(not cj.ofrecidas().is_empty() and cj.texto(0).begins_with("Cerrar"), "«%s» ofrece cerrarse" % cj.accion)
		if k < 2:
			await _usar(cj)
			_ok(not cj.abierto(), "«%s» se cierra" % cj.accion)
	# El de abajo, abierto: ahora sí se ofrece la carta.
	_ok(not carta.ofrecidas().is_empty(), "con el cajón de abajo abierto se ofrece la carta")
	var l2 := await _junto(carta, 0.7, PackedFloat32Array([0.0, 15.0, -15.0, 30.0, -30.0]))
	_ok(l2 and _elegida(carta), "junto al cajón abierto sale «Leer la carta» (sale «%s»)" % _quien())
	if _elegida(carta):
		await _usar(carta)
		_ok(carta.leyendo() and _c.bloqueado, "la carta se lee y el personaje se queda quieto")
		await _cerrar_lector(carta)
		_ok(not carta.leyendo() and not _c.bloqueado, "la carta se cierra y el personaje se suelta")
	# Cerrar el de abajo: la carta deja de ofrecerse.
	_ok(await _hasta_que_salga(abajo, 1.2, PackedFloat32Array([0.0, 8.0, -8.0, 20.0, -20.0])), "se vuelve al cajón de abajo (para cerrarlo hay que apartarse de la carta; probado:%s)" % _intentos)
	if _elegida(abajo):
		await _usar(abajo)
	_ok(not abajo.abierto() and carta.ofrecidas().is_empty(), "cerrado otra vez, la carta no se ofrece")
	_ok(Memoria.leer(P + "carta/leido") == true, "la carta recuerda que se leyó")

	for q: Array in [["Telefono/MirarTelefono", "teléfono"], ["Espejo/MirarEspejo", "espejo"], ["RelojPared/MirarReloj", "reloj"]]:
		var m := _inv(q[0])
		if await _hacer_con(m, q[1]):
			_ok(_v.abierta(), "%s: sale el texto" % q[1])
		await _cerrar_vineta()
	for q: Array in [["Vela/EncenderVela", "vela"], ["QuinqueButaca/EncenderQuinqueButaca", "quinqué de la butaca"]]:
		var e := _inv(q[0]) as Encendible
		await _hacer_con(e, q[1])
		_ok(e.encendido(), "%s: se enciende" % q[1])
		for l in e.get_parent().find_children("*", "Light3D", true, false):
			_ok(l.visible, "%s: su luz se enciende" % q[1])
		await _hacer_con(e, q[1] + " (apagar)")
		_ok(not e.encendido(), "%s: se apaga" % q[1])
	var libro := _inv("Libro/LeerLibro") as Legible
	if await _hacer_con(libro, "libro"):
		_ok(libro.leyendo(), "el libro se lee")
		await _cerrar_lector(libro)
		_ok(not libro.leyendo() and not _c.bloqueado, "el libro se cierra y el personaje se suelta")
	for q: Array in [["Armario/AbrirArmario", "armario"], ["Arcon/AbrirArcon", "arcón"]]:
		var a := _inv(q[0]) as Abrible
		await _hacer_con(a, q[1])
		_ok(a.abierto(), "%s: se abre" % q[1])
		await _hacer_con(a, q[1] + " (cerrar)", 1.3, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0]))
		_ok(not a.abierto(), "%s: se cierra" % q[1])
	# Y se baja por la escalera.
	await _subir(false)
	_ok(_it.piso == 0, "se baja por la escalera (piso %d)" % _it.piso)
	_ok(_no_llego == 0, "no se ha podido llegar a %d sitios caminando" % _no_llego)


## Camina hasta el botón de subir (o bajar) y pulsa F.
func _subir(arriba: bool) -> void:
	var b: Investigable = _botones("Subir" if arriba else "Bajar")[0]
	var sale := await _hasta_que_salga(b, 1.3, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0, 90.0, -90.0]))
	_ok(sale, "junto a la escalera sale «%s» (sale «%s»)" % [b.accion, _quien()])
	await _pulsar(KEY_F)
	await _hasta(func() -> bool: return Viaje.viajando())
	await _hasta(func() -> bool: return not Viaje.viajando(), 400)
	await _frames(30)
	_ok(not _c.bloqueado, "tras la escalera el personaje no queda bloqueado")


## Lo que se abrió, encendió y cogió se guarda y vuelve al cargar la partida.
func _persistencia() -> void:
	Memoria.nueva()
	await _cargar()
	var abiertos := ["Arcon/AbrirArcon", "Escritorio/AbrirCajonAbajo", "Alacena/AbrirAlacena", "Armario/AbrirArmario"]
	var encendidos := ["Vela/EncenderVela", "QuinqueMesa/EncenderQuinqueMesa", "Radio/EncenderRadio"]
	_inv("Alacena/AbrirAlacena").usar_accion(0)
	(_inv("Alacena/CogerLlave") as Cogible).usar_accion(0)
	for ruta in abiertos:
		if not (_inv(ruta) as Abrible).abierto():
			_inv(ruta).usar_accion(0)
	for ruta in encendidos:
		_inv(ruta).usar_accion(0)
	await _frames(60)
	_ok(Memoria.guardar(2), "se guarda la partida con cosas abiertas y encendidas")
	Memoria.nueva()
	_ok(Memoria.cargar(2), "se carga")
	await _cargar()
	await _frames(20)
	for ruta in abiertos:
		_ok((_inv(ruta) as Abrible).abierto(), "tras cargar sigue abierto: %s" % ruta)
	for ruta in encendidos:
		var e := _inv(ruta) as Encendible
		_ok(e.encendido(), "tras cargar sigue encendido: %s" % ruta)
		for l in e.get_parent().find_children("*", "Light3D", true, false):
			_ok(l.visible, "tras cargar la luz sigue encendida: %s" % ruta)
	_ok(Memoria.lleva("llave") and not (_inv("Alacena/CogerLlave") as Cogible).objetivo.visible, "tras cargar la llave sigue cogida y no está en la alacena")
	_it.mostrar_piso(1)
	var cajon := _it.get_node("Muebles/Escritorio").find_child("cajon3", true, false) as Node3D
	_ok(cajon.position.z > 0.3 + 0.2, "tras cargar el cajón de abajo está fuera (z %.2f)" % cajon.position.z)
	_ok(not (_inv("Escritorio/escritorio/cuerpo/cajon3/Carta/LeerCarta") as Legible).ofrecidas().is_empty(), "tras cargar, con el cajón abierto se ofrece la carta")
	Memoria.nueva()
	Memoria.borrar_partida(2)


# ---------- 4. El camino del paraguas ----------

func _tobias() -> Npc:
	return _nodo("Muebles/Tobias") as Npc


func _conversacion() -> Conversacion:
	return _it.find_child("Conversacion", true, false) as Conversacion


## Habla con Tobías con F y devuelve el nodo con el que empezó.
func _empieza_a_hablar(texto: String) -> String:
	var t := _tobias()
	var sale := await _hasta_que_salga(t.investigable, 0.9, PackedFloat32Array([0.0, 20.0, -20.0, 40.0, -40.0, 90.0, -90.0]))
	_ok(sale, "%s: sale «Hablar» (probado:%s; puntos: %s)" % [texto, _intentos, _puntos()])
	await _pulsar(KEY_F)
	await _frames(10)
	var conv := _conversacion()
	_ok(conv != null and conv.esta_activa(), "%s: empieza la conversación" % texto)
	if conv == null or not conv.esta_activa():
		return ""
	return String(conv._dialogo.nodo)


func _hasta_respuestas() -> bool:
	var conv := _conversacion()
	for k in 80:
		if conv._respuestas.visibles():
			return true
		if not conv.esta_activa():
			return false
		await _pulsar(KEY_F)
	return false


func _elegir(id: String) -> bool:
	var conv := _conversacion()
	await _espera_real(int(Respuestas.GRACIA * 1000) + 120)
	for k in conv._respuestas._filas.size():
		var f: Dictionary = conv._respuestas._filas[k]
		if f.get("id", "") == id:
			if f.get("bloqueada", false):
				return false
			await _pulsar([KEY_1, KEY_2, KEY_3, KEY_4, KEY_5][k])
			await _frames(6)
			return true
	return false


func _despedirse() -> void:
	var conv := _conversacion()
	_ok(await _hasta_respuestas(), "al final salen las respuestas")
	_ok(await _elegir("adios"), "se elige despedirse")
	for k in 30:
		if not conv.esta_activa():
			break
		await _pulsar(KEY_F)
	_ok(not conv.esta_activa() and not _c.bloqueado and _i.activo, "la conversación acaba y todo se suelta")


func _paraguas() -> void:
	Memoria.nueva()
	await _cargar()
	var par := _inv("Paraguas/CogerParaguas") as Cogible
	# Sin el paraguas, la respuesta de dárselo sale apagada.
	var nodo := await _empieza_a_hablar("sin paraguas")
	_ok(nodo == "hola", "la primera vez empieza por «hola» (empieza por «%s»)" % nodo)
	_ok(await _hasta_respuestas(), "salen las respuestas")
	var conv := _conversacion()
	var apagada := false
	for f: Dictionary in conv._respuestas._filas:
		if f.get("id", "") == "paraguas":
			apagada = f.get("bloqueada", false)
	_ok(apagada, "sin paraguas, «Toma este paraguas» sale apagada")
	_ok(not await _elegir("paraguas"), "no se puede dar un paraguas que no se lleva")
	await _despedirse()

	# Coger el paraguas.
	_ok(await _hasta_que_salga(par, 0.9, PackedFloat32Array([0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 135.0, -135.0, 180.0])), "junto al paraguas sale «Coger el paraguas» (probado:%s)" % _intentos)
	await _usar(par)
	_ok(Memoria.lleva("paraguas") and not par.get_parent().visible, "se coge el paraguas y desaparece")
	_ok(Memoria.leer("npc/tobias/conocido") == true, "Tobías ya conocía a Marga")

	# Hablar y dárselo.
	nodo = await _empieza_a_hablar("con paraguas")
	_ok(nodo == "otra-vez", "tras la primera charla empieza por «otra-vez» (empieza por «%s»)" % nodo)
	_ok(await _hasta_respuestas(), "salen las respuestas (con paraguas)")
	var activa := true
	for f: Dictionary in conv._respuestas._filas:
		if f.get("id", "") == "paraguas":
			activa = not f.get("bloqueada", false)
	_ok(activa, "con el paraguas, «Toma este paraguas» se puede elegir")
	_ok(await _elegir("paraguas"), "se le da el paraguas")
	await _frames(10)
	_ok(not Memoria.lleva("paraguas"), "el paraguas sale de la bolsa")
	_ok(Memoria.leer("npc/tobias/tiene-paraguas") == true and Memoria.leer("npc/tobias/confianza") == 2, "Tobías tiene el paraguas y confía más (%s)" % str(Memoria.leer("npc/tobias/confianza")))
	await _despedirse()

	# Volver a hablar: empieza distinto.
	nodo = await _empieza_a_hablar("segunda vez")
	_ok(nodo == "otra-vez-paraguas", "dado el paraguas, empieza por «otra-vez-paraguas» (empieza por «%s»)" % nodo)
	await _despedirse()

	# Tras salir y volver a la escena: lo mismo.
	await _cargar()
	_ok(not Memoria.lleva("paraguas") and not (_inv("Paraguas/CogerParaguas") as Cogible).get_parent().visible, "al volver a la escena el paraguas no reaparece")
	nodo = await _empieza_a_hablar("tras salir y volver")
	_ok(nodo == "otra-vez-paraguas", "tras salir y volver empieza por «otra-vez-paraguas» (empieza por «%s»)" % nodo)
	await _despedirse()

	# Tras guardar y cargar.
	_ok(Memoria.guardar(1), "se guarda la partida")
	_ok(await _guardado_y_cargado(), "se guarda y se carga")
	nodo = await _empieza_a_hablar("tras guardar y cargar")
	_ok(nodo == "otra-vez-paraguas", "tras guardar y cargar empieza por «otra-vez-paraguas» (empieza por «%s»)" % nodo)
	await _despedirse()
	_ok(not (_inv("Paraguas/CogerParaguas") as Cogible).get_parent().visible, "tras cargar el paraguas sigue cogido")


## Borra la memoria, carga la partida 1 y recarga la escena como al continuar.
func _guardado_y_cargado() -> bool:
	Memoria.nueva()
	var ok := Memoria.cargar(1)
	await _cargar()
	return ok and Memoria.leer("npc/tobias/tiene-paraguas") == true
