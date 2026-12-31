extends SceneTree
## Comprueba los interiores de las casas y el viaje de entrada y salida, con físicas de verdad. Lo lanza herramientas/juego.mjs.
##   1. Por cada tipo: cada puerta, ventana, chimenea, paso y escalera del plano está en el interior y en su pared; se llega
##      caminando a todas las estancias y pisos; no se sale por ningún muro empujando en todas direcciones.
##   2. El viaje: entrar, guardar y cargar, y salir por la misma puerta aunque dos casas compartan interior.
##   3. Entrar y salir de las 8 casas de prueba-casas pulsando F con el Interactor de verdad, y cambiar de piso.
##   4. Lo cogido no reaparece al cambiar de piso, y quien está en otro piso no se ve.
##   5. El pueblo vivo (mundo/prueba-pueblo-vivo.tscn): puerta con llave y el granero lleno recorrido entero.
## Los avisos de Viaje y Memoria que provoca a propósito los cuenta herramientas/juego.mjs (`previstos`).

const CARPETA := "user://partidas-prueba-interiores"
const TEMPORAL := "user://viaje-prueba.tscn"
const NOMBRES := ["piedra", "entramado", "troncos", "encalada", "torre", "paja", "granero", "horreo"]
const CELDA := 0.25
const RADIO := 0.3
const DIRECCIONES := 24

var _fallos := 0
var _hechas := 0
var _previstos := 0
var _mallas := {}


func _initialize() -> void:
	Memoria.carpeta = CARPETA
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	_hacer()


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


func _hacer() -> void:
	# Para mirar uno solo (o «viaje»): SOLO=torre node herramientas/juego.mjs suelto -- --headless --fixed-fps 60 --path . -s herramientas/juego/interiores.gd
	var solo := OS.get_environment("SOLO")
	for i in NOMBRES.size():
		if solo == "" or solo == NOMBRES[i]:
			await _tipo(i)
	if solo == "" or solo == "lleno":
		await _tipo(Casa.Tipo.GRANERO, "granero-lleno")
	if solo == "":
		await _vacias()
	if solo == "" or solo == "efe":
		await _efe()
	if solo == "" or solo == "reaparece":
		await _reaparece()
	if solo == "" or solo == "pueblo":
		await _pueblo()
	if solo == "" or solo == "viaje":
		await _viaje()
	Memoria.nueva()
	Memoria.borrar_partida(1)
	DirAccess.remove_absolute(CARPETA)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMPORAL))
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> previstos ", _previstos)
	print("> FIN")
	quit(1 if _fallos else 0)


func _cargar(ruta: String) -> bool:
	if change_scene_to_file(ruta) != OK:
		_ok(false, "no se abre %s" % ruta)
		return false
	for i in 4:
		await physics_frame
	await process_frame
	return current_scene != null and current_scene.scene_file_path == ruta


# --- Un tipo

func _tipo(t: int, archivo := "") -> void:
	var nombre: String = archivo if archivo != "" else NOMBRES[t]
	if not await _cargar("res://mundo/interiores/%s.tscn" % nombre):
		return
	var it := current_scene as Interior
	if not it or it.tipo != t:
		_ok(false, "%s: la escena no es el interior de su tipo" % nombre)
		return
	var c := it.caminante
	c.set_physics_process(false)
	var p := it.plano
	var q := "%s" % nombre
	var e := it.elementos
	_ok(e.puertas.size() == p.puertas.size() and e.ventanas.size() == p.ventanas.size() and e.chimeneas.size() == p.chimeneas.size() \
		and e.pasos.size() == p.pasos.size() and e.escaleras.size() == p.escaleras.size(), "%s: faltan puertas, ventanas, chimeneas, pasos o escaleras" % q)
	_ok(it.cuartos.size() == p.estancias.size(), "%s: faltan estancias" % q)
	_huecos(it, q)
	_hogares(it, q)
	_escaleras_hechas(it, q)
	var resumen := await _recorrer(it, c, q)
	if archivo == "granero-lleno":
		await _lleno(it, c, q)
	_empujar(it, c, q)
	print("> %s: %d estancias, %d puertas, %d ventanas, %d chimeneas, %d pasos, %d escaleras; %s" % [q, p.estancias.size(), p.puertas.size(), p.ventanas.size(), p.chimeneas.size(), p.pasos.size(), p.escaleras.size(), resumen])



## Cada puerta, ventana y paso del plano: en el muro de su estancia, en su sitio a lo largo del muro, con un hueco por el que se
## ve (un segmento a través no choca con el muro) y muro a un lado (otro segmento un poco más allá sí).
func _huecos(it: Interior, q: String) -> void:
	var p := it.plano
	for clase: String in ["puertas", "ventanas", "pasos"]:
		var origen: Array[Dictionary] = p.get(clase)
		for a: Dictionary in it.elementos[clase]:
			var o: Dictionary = origen[a.idx]
			var punto: Vector3 = o.centro if clase == "ventanas" else (o.pie if clase == "puertas" else o.centro)
			var interior := it.de_casa(punto)
			var cu: Dictionary = it.cuartos[a.estancia]
			var lado: int = a.lado
			var borde: float = Interior._borde(cu.rect, lado)
			var plano_c: float = interior.z if lado <= Interior.Lado.S else interior.x
			_ok(absf(plano_c - borde) < 0.12, "%s: %s %d no está sobre el muro de «%s» (a %.2f m)" % [q, clase, a.idx, cu.e.nombre, absf(plano_c - borde)])
			var largo: float = interior.x if lado <= Interior.Lado.S else interior.z
			_ok(absf(largo - (a.a0 + a.a1) / 2) < 0.01, "%s: %s %d no queda en su sitio a lo largo del muro" % [q, clase, a.idx])
			_ok(a.a0 > Interior._a_min(cu.rect, lado) - 0.01 and a.a1 < Interior._a_max(cu.rect, lado) + 0.01, "%s: %s %d se sale del muro" % [q, clase, a.idx])
			var n: Vector2 = Interior.NORMALES[lado]
			var fuera := Vector3(n.x, 0, n.y)
			var y: float = (a.y0 + a.y1) / 2
			var c: Vector3 = a.centro
			c.y = y
			var lateral := Vector3(1, 0, 0) if lado <= Interior.Lado.S else Vector3(0, 0, 1)
			_ok(not _choca(it, a.piso, c - fuera * 0.8, c + fuera * 0.8), "%s: %s %d no tiene hueco en el muro" % [q, clase, a.idx])
			var al_lado: Vector3 = c + lateral * ((a.a1 - a.a0) / 2 + 0.4)
			_ok(_choca(it, a.piso, al_lado - fuera * 0.8, al_lado + fuera * 0.8), "%s: junto a %s %d no hay muro" % [q, clase, a.idx])
			# Debajo y encima del hueco, también.
			var arriba: Vector3 = c + Vector3(0, (a.y1 - a.y0) / 2 + 0.12, 0)
			if a.y1 + 0.2 < it.cuartos[a.estancia].tops[lado]:
				_ok(_choca(it, a.piso, arriba - fuera * 0.8, arriba + fuera * 0.8), "%s: sobre %s %d no hay dintel" % [q, clase, a.idx])
			if clase == "ventanas":
				_ok(a.y0 > it.pisos_y[a.piso] + 0.39 and a.y1 < it.cuartos[a.estancia].top, "%s: la ventana %d no cabe en la altura de la estancia" % [q, a.idx])
				_ok(_choca(it, a.piso, Vector3(c.x, a.y0 - 0.15, c.z) - fuera * 0.8, Vector3(c.x, a.y0 - 0.15, c.z) + fuera * 0.8), "%s: bajo la ventana %d no hay antepecho" % [q, a.idx])
			if clase == "puertas":
				_ok(a.y1 - a.y0 >= 1.95 and a.a1 - a.a0 >= 1.0, "%s: la puerta %d es demasiado pequeña para una persona" % [q, a.idx])
	# Un paso deja dos estancias del mismo piso a los lados de su muro.
	for a: Dictionary in it.elementos.pasos:
		var s: Dictionary = p.pasos[a.idx]
		_ok(it.cuartos[s.a].piso == it.cuartos[s.b].piso, "%s: el paso %d une estancias de pisos distintos" % [q, a.idx])


## ¿Corta el segmento algún muro (sus mallas de abajo y de arriba) del piso?
func _choca(it: Interior, piso: int, desde: Vector3, hasta: Vector3) -> bool:
	for parte: Dictionary in it._partes:
		if parte.piso != piso or not parte.parte in ["baja", "alta"]:
			continue
		var m: MeshInstance3D = parte.nodo
		if not _mallas.has(m):
			_mallas[m] = m.mesh.generate_triangle_mesh()
		if not (_mallas[m] as TriangleMesh).intersect_segment(desde, hasta).is_empty():
			return true
	return false


func _hogares(it: Interior, q: String) -> void:
	for h: Dictionary in it.elementos.chimeneas:
		var o: Dictionary = it.plano.chimeneas[h.idx]
		var cu: Dictionary = it.cuartos[h.estancia]
		var pos: Vector3 = h.pos
		var debajo := it.de_casa(o.pie)
		_ok(cu.rect.grow(0.05).has_point(Vector2(pos.x, pos.z)), "%s: el hogar %d está fuera de su estancia" % [q, h.idx])
		_ok(Vector2(pos.x, pos.z).distance_to(Vector2(debajo.x, debajo.z)) < 2.7, "%s: el hogar %d queda lejos de su chimenea" % [q, h.idx])
		_ok(is_equal_approx(pos.y, it.pisos_y[cu.piso]), "%s: el hogar %d no está en el suelo" % [q, h.idx])
		if it.habitada:
			_ok(h.luz != null and is_instance_valid(h.luz) and (h.luz as Node).is_inside_tree(), "%s: el hogar %d habitado no tiene fuego" % [q, h.idx])
			# El fuego está en el sitio del hogar y no es un halo suelto en el aire.
			_ok(Vector2(h.luz.position.x, h.luz.position.z).distance_to(Vector2(pos.x, pos.z)) < 2.0, "%s: la luz del hogar %d está lejos de él" % [q, h.idx])
		# El hogar corta el paso.
		_ok(it._bloqueos[cu.piso].has(h.zona), "%s: el hogar %d no corta el paso" % [q, h.idx])


func _escaleras_hechas(it: Interior, q: String) -> void:
	for s: Dictionary in it.elementos.escaleras:
		_ok(is_instance_valid(s.subir) and s.subir.accion == "Subir" and is_instance_valid(s.baja) and s.baja.accion == "Bajar", "%s: la escalera %d no tiene Subir y Bajar" % [q, s.idx])
		_ok(s.subir.get_parent() == it._nodos[s.de] and s.baja.get_parent() == it._nodos[s.a], "%s: la escalera %d tiene los botones en el piso que no es" % [q, s.idx])
		var arriba := false
		for c: Dictionary in it.cuartos:
			if c.piso == s.a and c.rect.has_point(s.llega_arriba):
				arriba = true
		_ok(arriba, "%s: al subir por la escalera %d se aparece fuera de las estancias" % [q, s.idx])
		_ok(it._huecos[s.a].has(s.rect), "%s: la escalera %d no deja hueco en el piso de arriba" % [q, s.idx])
		_ok(absf(s.y_a - s.y_de - s.sube) < 0.001 and s.sube > 2.0, "%s: la escalera %d no llega al piso de arriba" % [q, s.idx])


# --- Caminar

class Rejilla:
	var origen := Vector2.ZERO
	var ancho := 0
	var alto := 0
	var libre := PackedByteArray()
	var visto := PackedInt32Array()


func _forma() -> CylinderShape3D:
	var f := CylinderShape3D.new()
	f.radius = RADIO
	f.height = 1.6
	return f


func _rejilla(it: Interior, c: Caminante, piso: int) -> Rejilla:
	var zona := Rect2(it.cuartos[0].rect)
	for r: Rect2 in it.zonas[piso]:
		zona = zona.merge(r)
	zona = zona.grow(0.5)
	var g := Rejilla.new()
	g.origen = zona.position
	g.ancho = ceili(zona.size.x / CELDA)
	g.alto = ceili(zona.size.y / CELDA)
	g.libre.resize(g.ancho * g.alto)
	g.visto.resize(g.ancho * g.alto)
	g.visto.fill(-1)
	var forma := _forma()
	var par := PhysicsShapeQueryParameters3D.new()
	par.shape = forma
	par.exclude = [c.get_rid()]
	var espacio := c.get_world_3d().direct_space_state
	for i in g.ancho * g.alto:
		var d := g.origen + Vector2((i % g.ancho + 0.5) * CELDA, (i / g.ancho + 0.5) * CELDA)
		# Solo dentro de las estancias de ese piso.
		var dentro := false
		for r: Rect2 in it.zonas[piso]:
			dentro = dentro or r.has_point(d)
		if not dentro:
			continue
		par.transform.origin = Vector3(d.x, it.pisos_y[piso] + 0.05 + 0.85, d.y)
		if espacio.intersect_shape(par, 1).is_empty():
			g.libre[i] = 1
	return g


func _celda(g: Rejilla, p: Vector3) -> int:
	var x := floori((p.x - g.origen.x) / CELDA)
	var y := floori((p.z - g.origen.y) / CELDA)
	return y * g.ancho + x if x >= 0 and y >= 0 and x < g.ancho and y < g.alto else -1


func _centro(g: Rejilla, i: int, y: float) -> Vector3:
	return Vector3(g.origen.x + (i % g.ancho + 0.5) * CELDA, y, g.origen.y + (i / g.ancho + 0.5) * CELDA)


## Rellena desde donde está el personaje. `visto[i]` es la celda de la que se llegó (o la misma, si es el origen).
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


## Camina de verdad (con los cuerpos de la casa) hasta la celda, siguiendo el camino que dio el relleno.
func _andar_a(it: Interior, c: Caminante, g: Rejilla, destino: int) -> bool:
	var camino: Array[int] = []
	var k := destino
	while k >= 0 and g.visto[k] != k:
		camino.append(k)
		k = g.visto[k]
	camino.reverse()
	var y := it.pisos_y[it.piso] + 0.05
	for n in range(1, camino.size(), 2):
		var d := _centro(g, camino[n], y)
		for paso in 200:
			var f := d - c.global_position
			f.y = 0
			if f.length() < 0.12:
				break
			c._andar(f.normalized(), true, 1.0 / 60.0)
	var f := _centro(g, destino, y) - c.global_position
	f.y = 0
	return f.length() < 0.45


## Todas las estancias del piso, los pasos y las escaleras: desde la puerta, caminando.
func _recorrer(it: Interior, c: Caminante, q: String) -> String:
	var e := it.entrada()
	c.global_position = e.posicion + Vector3(0, 0.05, 0)
	it.mostrar_piso(0)
	var salas := [0]
	var pisos := [0]
	await _piso(it, c, q, 0, salas, pisos)
	return "se llega a %d estancias en %d pisos" % [salas.size(), pisos.size()]


func _piso(it: Interior, c: Caminante, q: String, piso: int, salas: Array, pisos: Array) -> void:
	var g := _rejilla(it, c, piso)
	_rellenar(g, _celda(g, c.global_position))
	_ok(g.visto.count(-1) < g.visto.size(), "%s: el personaje empieza donde no se puede pisar (piso %d)" % [q, piso])
	var y := it.pisos_y[piso] + 0.05
	for cu: Dictionary in it.cuartos:
		if cu.piso != piso:
			continue
		# La celda alcanzada más cercana al centro de la estancia.
		var mejor := -1
		var d_mejor := INF
		var centro: Vector2 = cu.rect.get_center()
		for i in g.visto.size():
			if g.visto[i] >= 0:
				var d := Vector2(_centro(g, i, 0).x, _centro(g, i, 0).z).distance_to(centro)
				if d < d_mejor and cu.rect.grow(-0.3).has_point(Vector2(_centro(g, i, 0).x, _centro(g, i, 0).z)):
					d_mejor = d
					mejor = i
		_ok(mejor >= 0, "%s: no se llega a «%s» (piso %d)" % [q, cu.e.nombre, piso])
		if mejor >= 0:
			_ok(_andar_a(it, c, g, mejor), "%s: caminando no se llega al centro de «%s»" % [q, cu.e.nombre])
			if not cu.i in salas:
				salas.append(cu.i)
		# Qué parte de la estancia se pisa: por si algo la parte en dos.
		var total := 0
		var llega := 0
		var falta := Vector3.ZERO
		for i in g.visto.size():
			var pp := _centro(g, i, 0)
			if cu.rect.grow(-0.35).has_point(Vector2(pp.x, pp.z)):
				if g.libre[i]:
					total += 1
					if g.visto[i] >= 0:
						llega += 1
					else:
						falta = _centro(g, i, 0)
		_ok(total == 0 or llega == total, "%s: parte de «%s» no se alcanza (%d de %d celdas; por ejemplo, x %.1f z %.1f)" % [q, cu.e.nombre, llega, total, falta.x, falta.z])
	# Los pasos, caminando de verdad por el hueco.
	for a: Dictionary in it.elementos.pasos:
		if a.piso != piso:
			continue
		var cc: Vector3 = a.centro
		var celda := _celda(g, Vector3(cc.x, 0, cc.z))
		_ok(celda >= 0 and g.visto[celda] >= 0, "%s: no se pasa por el paso %d" % [q, a.idx])
		if celda >= 0 and g.visto[celda] >= 0:
			_ok(_andar_a(it, c, g, celda), "%s: caminando no se atraviesa el paso %d" % [q, a.idx])
			# Y se llega al otro lado.
			var otro: Dictionary = it.cuartos[it.plano.pasos[a.idx].b]
			var al_otro := false
			for i in g.visto.size():
				var pp := _centro(g, i, 0)
				if g.visto[i] >= 0 and otro.rect.has_point(Vector2(pp.x, pp.z)):
					al_otro = true
					break
			_ok(al_otro, "%s: el paso %d no lleva a la otra estancia" % [q, a.idx])
	# Las escaleras: se camina hasta el botón, se sube con el fundido y se recorre el piso de arriba.
	for s: Dictionary in it.elementos.escaleras:
		if s.de != piso or pisos.has(s.a):
			continue
		var cerca := _cerca_de(g, s.subir.position, s.subir.alcance - 0.2)
		_ok(cerca >= 0, "%s: no se llega al botón de subir de la escalera %d" % [q, s.idx])
		if cerca < 0:
			continue
		_ok(_andar_a(it, c, g, cerca), "%s: caminando no se llega al botón de subir %d" % [q, s.idx])
		s.subir.usado.emit()
		await Viaje.avisos.terminado
		_ok(it.piso == s.a and absf(c.global_position.y - (it.pisos_y[s.a] + 0.05)) < 0.01, "%s: al subir por la escalera %d no se está en el piso %d" % [q, s.idx, s.a])
		_ok(not Viaje.viajando() and (Viaje._velo.modulate.a == 0.0) and not c.bloqueado, "%s: tras subir queda el velo o el personaje bloqueado" % q)
		pisos.append(s.a)
		await _piso(it, c, q, s.a, salas, pisos)
		# De vuelta: hasta el botón de bajar y abajo.
		var g2 := _rejilla(it, c, it.piso)
		_rellenar(g2, _celda(g2, c.global_position))
		var cb := _cerca_de(g2, s.baja.position, s.baja.alcance - 0.2)
		_ok(cb >= 0 and _andar_a(it, c, g2, cb), "%s: no se llega al botón de bajar de la escalera %d" % [q, s.idx])
		s.baja.usado.emit()
		await Viaje.avisos.terminado
		_ok(it.piso == s.de, "%s: al bajar por la escalera %d no se vuelve al piso %d" % [q, s.idx, s.de])
		g = _rejilla(it, c, piso)
		_rellenar(g, _celda(g, c.global_position))
		_ok(g.visto.count(-1) < g.visto.size(), "%s: al bajar por la escalera %d se aparece en un sitio sin suelo libre" % [q, s.idx])


## La celda alcanzada más cercana a un punto, a menos de `radio` en planta.
func _cerca_de(g: Rejilla, p: Vector3, radio: float) -> int:
	var mejor := -1
	var d_mejor := radio
	for i in g.visto.size():
		if g.visto[i] >= 0:
			var pp := _centro(g, i, 0)
			var d := Vector2(pp.x - p.x, pp.z - p.z).length()
			if d < d_mejor:
				d_mejor = d
				mejor = i
	return mejor


## Empuja en todas direcciones desde varios sitios de cada estancia: no se puede salir de lo pisable.
func _empujar(it: Interior, c: Caminante, q: String) -> void:
	var empujes := 0
	var fugas := 0
	for piso in it.pisos:
		it.mostrar_piso(piso)
		var y := it.pisos_y[piso] + 0.05
		for cu: Dictionary in it.cuartos:
			if cu.piso != piso:
				continue
			var r: Rect2 = cu.rect
			var salidas: Array[Vector2] = [r.get_center()]
			for l in 4:
				var n: Vector2 = Interior.NORMALES[l]
				var contra := r.get_center() + Vector2(n.x * (r.size.x / 2 - 0.4), n.y * (r.size.y / 2 - 0.4))
				salidas.append(contra)
			# Y junto a cada paso y a la puerta.
			for a: Dictionary in it._aberturas:
				if a.estancia == cu.i and a.clase != "ventana":
					var n: Vector2 = Interior.NORMALES[a.lado]
					salidas.append(Vector2(a.centro.x, a.centro.z) - n * 0.5)
			for s: Vector2 in salidas:
				# Una escalera, un hogar o un mueble ocupan sitio: no se empieza dentro de ellos.
				var tapado := false
				for b: Rect2 in it._bloqueos[piso]:
					tapado = tapado or b.grow(RADIO + 0.05).has_point(s)
				for h: Dictionary in it._huellas:
					tapado = tapado or (h.piso == piso and (h.rect as Rect2).grow(RADIO + 0.05).has_point(s))
				if tapado:
					continue
				for k in DIRECCIONES:
					var ang := TAU * k / DIRECCIONES
					var d := Vector3(sin(ang), 0, cos(ang))
					c.global_position = Vector3(s.x, y, s.y)
					for paso in 90:
						# Sin pasar por Caminante._pisable: son los cuerpos de la casa los que tienen que parar.
						c.velocity = d * c.deprisa
						c.move_and_slide()
						c.global_position.y = y
					empujes += 1
					var p := Vector2(c.global_position.x, c.global_position.z)
					var dentro := false
					for z: Rect2 in it.zonas[piso]:
						dentro = dentro or z.grow(0.02).has_point(p)
					if not dentro:
						fugas += 1
						if fugas < 6:
							print("> ✗ %s: se sale por el muro desde (%.1f, %.1f) hacia %d° y llega a (%.2f, %.2f)" % [q, s.x, s.y, roundi(rad_to_deg(ang)), p.x, p.y])
	_ok(fugas == 0, "%s: %d de %d empujes se salen de la casa" % [q, fugas, empujes])
	print(">   %s: %d empujes en %d direcciones, ninguno sale" % [q, empujes, DIRECCIONES] if fugas == 0 else ">   %s: %d fugas" % [q, fugas])
	it.mostrar_piso(0)


## Una casa vacía: sin fuego ni luces, pero con todo lo demás.
func _vacias() -> void:
	for t in NOMBRES.size():
		var it := Interior.new()
		it.tipo = t
		it.habitada = false
		root.add_child(it)
		var p := it.plano
		_ok(it.elementos.puertas.size() == p.puertas.size() and it.elementos.ventanas.size() == p.ventanas.size() and it.elementos.chimeneas.size() == p.chimeneas.size() \
			and it.elementos.pasos.size() == p.pasos.size() and it.elementos.escaleras.size() == p.escaleras.size(), "%s vacía: faltan elementos" % NOMBRES[t])
		for h: Dictionary in it.elementos.chimeneas:
			_ok(h.luz == null, "%s vacía: el hogar tiene fuego" % NOMBRES[t])
		_ok(it.find_children("*", "Lampara", true, false).is_empty(), "%s vacía: hay lámparas encendidas" % NOMBRES[t])
		root.remove_child(it)
		it.free()
	await process_frame


# --- Viaje

func _viaje() -> void:
	Memoria.nueva()
	# Una escena con dos casas del mismo interior, para saber por cuál se sale.
	var base := (load("res://mundo/prueba-casas.tscn") as PackedScene).instantiate()
	var otra := Casa.new()
	otra.name = "PiedraB"
	otra.tipo = Casa.Tipo.PIEDRA
	otra.interior = "res://mundo/interiores/piedra.tscn"
	otra.position = Vector3(0, 0, 13)
	base.get_node("Pueblo").add_child(otra)
	otra.owner = base
	var ps := PackedScene.new()
	_ok(ps.pack(base) == OK and ResourceSaver.save(ps, TEMPORAL) == OK, "no se puede guardar la escena de prueba del viaje")
	base.free()
	if not await _cargar(TEMPORAL):
		return
	var fuera := current_scene
	var pintor: Pintor = get_first_node_in_group("pintor")
	var c: Caminante = pintor.seguir as Caminante
	var a := fuera.get_node("Pueblo/Piedra") as Casa
	var b := fuera.get_node("Pueblo/PiedraB") as Casa
	var probador := fuera.find_children("*", "Probador", true, false)[0] as Probador
	# El estilo y el personaje elegidos en el probador.
	var estilo := ""
	for r in probador.estilos():
		if r != pintor.archivo_estilo and not estilo.contains("pegado"):
			estilo = r
	var modelo := ""
	for r in probador.personajes():
		if r != c.modelo.scene_file_path:
			modelo = r
			break
	pintor.cargar(estilo)
	c.cambiar_modelo((load(modelo) as PackedScene).instantiate())
	_ok(estilo != "" and modelo != "", "no hay otro estilo u otro personaje con que probar")

	# Sin escena: no pasa nada, no se queda en negro y se suelta al personaje.
	var rota := Casa.new()
	rota.interior = "res://mundo/interiores/no-existe.tscn"
	fuera.add_child(rota)
	await process_frame
	var boton := _boton(rota)
	_ok(not Viaje.entrar(rota), "entrar en una casa sin escena no debería viajar")
	boton.usado.emit()
	_ok(not boton.lineas.is_empty() and not Viaje.viajando() and not c.bloqueado, "con la escena que falta, el botón debería avisar y no bloquear")
	for i in 20:
		await process_frame
	_ok(current_scene == fuera and (not Viaje._velo or Viaje._velo.modulate.a == 0.0), "con la escena que falta se queda en negro o cambia de escena")
	rota.queue_free()

	# Una cutscene que manda en la cámara impide viajar.
	var otro := Node.new()
	_ok(pintor.tomar(otro), "no se puede dar el mando de la cámara")
	_ok(not Viaje.entrar(b), "no se debería viajar con una cutscene en marcha")
	pintor.soltar(otro)
	otro.free()

	# Puerta con llave.
	a.llave = "lleva:llave-prueba"
	a.texto_cerrada = "Cerrada."
	var boton_a := _boton(a)
	_ok(boton_a.accion == "Probar la puerta", "la puerta cerrada debería ofrecer «Probar la puerta», no «%s»" % boton_a.accion)
	boton_a.usado.emit()
	_ok(boton_a.lineas == PackedStringArray(["Cerrada."]) and not Viaje.viajando(), "la puerta cerrada tiene que decirlo y no viajar")
	Memoria.coger("llave-prueba")
	_ok(boton_a.accion == "Entrar", "con la llave la puerta debería ofrecer «Entrar»")
	a.llave = ""
	_ok(Memoria.soltar("llave-prueba"), "no se pudo soltar la llave de prueba")

	# Primera persona: se entra y se conserva.
	var pp := fuera.find_children("*", "PrimeraPersona", true, false)[0] as PrimeraPersona
	pp.capturar_raton = false
	c.global_position = b.to_global(b.plano.puertas[0].pie + Vector3(0, 0, 1.2))
	pintor.foco = c.global_position
	_ok(pp.entrar(), "no se puede entrar en primera persona")
	await process_frame

	# La ida, con doble pulsación.
	var boton_b := _boton(b)
	_ok(boton_b.accion == "Entrar", "la puerta abierta debería ofrecer «Entrar»")
	var primera := Viaje.entrar(b)
	var segunda := Viaje.entrar(b)
	_ok(primera and not segunda, "la doble pulsación debería viajar una sola vez")
	var bien: bool = await Viaje.avisos.terminado
	_ok(bien, "el viaje de entrada no ha salido bien")
	var dentro := current_scene as Interior
	_ok(dentro != null and dentro.scene_file_path == "res://mundo/interiores/piedra.tscn", "tras entrar no se está en el interior de la piedra")
	if not dentro:
		return
	var p2: Pintor = get_first_node_in_group("pintor")
	var c2: Caminante = p2.seguir as Caminante
	var e := dentro.entrada()
	_ok(Vector2(c2.global_position.x - e.posicion.x, c2.global_position.z - e.posicion.z).length() < 0.15, "tras entrar no se está junto a la puerta, sino en %s" % c2.global_position)
	_ok(absf(angle_difference(c2.modelo.rotation.y, e.giro)) < 0.05, "tras entrar no se mira hacia dentro")
	_ok(p2.archivo_estilo == estilo, "el estilo elegido no ha pasado al interior (%s)" % p2.archivo_estilo)
	_ok(c2.modelo.scene_file_path == modelo, "el personaje elegido no ha pasado al interior (%s)" % c2.modelo.scene_file_path)
	_ok(not c2.bloqueado and not Viaje.viajando() and Viaje._velo.modulate.a == 0.0, "tras entrar queda el velo, el personaje bloqueado o el viaje abierto")
	var pp2 := dentro.find_children("*", "PrimeraPersona", true, false)[0] as PrimeraPersona
	_ok(pp2.dentro(), "la primera persona no ha pasado al interior")
	pp2.capturar_raton = false
	pp2.salir()
	var salida: Dictionary = Memoria.leer(Viaje.SALIDA, {})
	_ok(salida.get("casa") == "Pueblo/PiedraB" and salida.get("escena") == TEMPORAL, "la memoria no apunta a la puerta de la casa B: %s" % salida)
	_ok(Memoria.sitio.get("escena") == "res://mundo/interiores/piedra.tscn", "Memoria.sitio no dice que se está en el interior")

	# Guardar, vaciar, cargar y reanudar.
	_ok(Memoria.guardar(1), "no se puede guardar la partida")
	Memoria.nueva()
	_ok(Memoria.leer(Viaje.SALIDA) == null, "nueva() no vacía la memoria del viaje")
	_ok(Memoria.cargar(1) and Memoria.sitio.get("escena") == "res://mundo/interiores/piedra.tscn", "no se carga el sitio de la partida")
	var antes := Memoria.sitio.duplicate()
	_ok(Viaje.reanudar(self), "no se puede reanudar")
	bien = await Viaje.avisos.terminado
	dentro = current_scene as Interior
	_ok(bien and dentro != null, "reanudar no ha dejado en el interior")
	if not dentro:
		return
	c2 = (get_first_node_in_group("pintor") as Pintor).seguir as Caminante
	_ok(Vector2(c2.global_position.x - antes.x, c2.global_position.z - antes.z).length() < 0.05, "reanudar no ha dejado al personaje donde estaba")

	# La vuelta: a la puerta de la casa B, no a la de la A.
	var salir: Investigable = dentro.elementos.puertas[0].acceso
	_ok(salir.accion == "Salir", "la puerta del interior no ofrece «Salir»")
	salir.usado.emit()
	var otra_vez := Viaje.salir(dentro)
	_ok(not otra_vez, "salir dos veces seguidas debería viajar una sola")
	bien = await Viaje.avisos.terminado
	_ok(bien and current_scene.scene_file_path == TEMPORAL, "al salir no se vuelve a la escena de fuera")
	var p3: Pintor = get_first_node_in_group("pintor")
	var c3: Caminante = p3.seguir as Caminante
	var casa_b := current_scene.get_node("Pueblo/PiedraB") as Casa
	var casa_a := current_scene.get_node("Pueblo/Piedra") as Casa
	var puerta_b := casa_b.to_global(casa_b.plano.puertas[0].pie + Vector3(0, 0, 1.0))
	_ok(Vector2(c3.global_position.x - puerta_b.x, c3.global_position.z - puerta_b.z).length() < 0.2, "al salir no se está en la puerta de la casa B, sino en %s" % c3.global_position)
	_ok(c3.global_position.distance_to(casa_a.to_global(casa_a.plano.puertas[0].pie)) > 5.0, "al salir se aparece en la casa A")
	_ok(absf(angle_difference(c3.modelo.rotation.y, 0.0)) < 0.05, "al salir no se mira hacia fuera")
	_ok(p3.archivo_estilo == estilo and c3.modelo.scene_file_path == modelo, "al salir no se conservan el estilo y el personaje")
	_ok(not c3.bloqueado and not Viaje.viajando() and Viaje._velo.modulate.a == 0.0, "al salir queda el velo, el personaje bloqueado o el viaje abierto")
	_ok(Memoria.sitio.get("escena") == TEMPORAL, "Memoria.sitio no dice que se está fuera")
	_ok((current_scene.find_children("*", "PrimeraPersona", true, false)[0] as PrimeraPersona).dentro() == false, "la primera persona no debería seguir tras salir si se dejó antes")

	# Sin nada en la memoria, «Salir» usa la escena de fuera del interior, y sin ella no hace nada.
	await _cargar("res://mundo/interiores/piedra.tscn")
	var suelto := current_scene as Interior
	Memoria.nueva()
	_ok(not Viaje.salir(suelto), "sin a dónde ir, salir no debería viajar")
	suelto.exterior = "res://mundo/prueba-casas.tscn"
	_ok(Viaje.salir(suelto), "con la escena de fuera, salir debería viajar")
	await Viaje.avisos.terminado
	_ok(current_scene.scene_file_path == "res://mundo/prueba-casas.tscn", "salir sin memoria no ha ido a la escena de fuera")


## El botón «Entrar» (o su variante cerrada) de una casa.
func _boton(casa: Casa) -> Investigable:
	for h in casa.get_children(true):
		if h is Investigable:
			return h
	return null


# --- Entrar y salir pulsando F (el Interactor de verdad)

func _pulsar() -> void:
	for abajo: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_F
		e.physical_keycode = KEY_F
		e.pressed = abajo
		Input.parse_input_event(e)
		await process_frame


func _espera(s: float) -> void:
	await create_timer(s).timeout


## El texto del botón que enseña el Interactor ahora.
func _texto_boton() -> String:
	var i := current_scene.find_children("*", "Interactor", true, false)[0] as Interactor
	return i._elegido.texto(i._acciones[0]) if i._elegido and not i._acciones.is_empty() else "(ninguno)"


func _efe() -> void:
	Memoria.nueva()
	# Las teclas simuladas necesitan que la ventana acepte entrada (sin ventana no hay quien las moleste).
	root.gui_disable_input = false
	var base := "res://mundo/prueba-casas.tscn"
	change_scene_to_file(base)
	await _espera(1.0)
	var nombres: Array = current_scene.find_children("*", "Casa", true, false).map(func(c: Node) -> NodePath: return current_scene.get_path_to(c))
	_ok(nombres.size() == 8, "efe: prueba-casas debería tener 8 casas (tiene %d)" % nombres.size())
	for ruta: NodePath in nombres:
		var casa := current_scene.get_node(ruta) as Casa
		var c := (get_first_node_in_group("pintor") as Pintor).seguir as Caminante
		var p: Dictionary = casa.plano.puertas[0]
		c.global_position = casa.to_global(p.pie + Vector3(0, 0, 1.3))
		c.modelo.rotation.y = atan2(-casa.global_basis.z.x, -casa.global_basis.z.z)
		await _espera(0.6)
		var b1 := _texto_boton()
		var interior := casa.interior.get_file()
		await _pulsar()
		await _espera(1.6)
		var dentro := current_scene.scene_file_path.get_file()
		# Sube y baja si hay escalera, llevándolo hasta ella como haría quien juega.
		var pisos := ""
		c = (get_first_node_in_group("pintor") as Pintor).seguir as Caminante
		for n in get_nodes_in_group("investigable"):
			if (n as Investigable).accion == "Subir" and n.is_visible_in_tree():
				var aqui := c.global_position
				c.global_position = Vector3(n.global_position.x, c.global_position.y, n.global_position.z)
				await _espera(0.6)
				var sube := _texto_boton()
				await _pulsar()
				await _espera(1.0)
				var arriba := c.global_position.y
				for m in get_nodes_in_group("investigable"): # se gira hacia el hueco
					if (m as Investigable).accion == "Bajar" and m.is_visible_in_tree():
						c.modelo.rotation.y = atan2(m.global_position.x - c.global_position.x, m.global_position.z - c.global_position.z)
				await _espera(0.4)
				var baja := _texto_boton()
				await _pulsar()
				await _espera(1.0)
				pisos = "%s -> y %.1f, %s -> y %.1f" % [sube, arriba, baja, c.global_position.y]
				_ok(sube == "Subir" and arriba > 2.0 and baja == "Bajar" and c.global_position.y < 0.5, "efe %s: F en la escalera no cambia de piso (%s)" % [interior, pisos])
				c.global_position = aqui
				await _espera(0.6)
				break
		c.modelo.rotation.y = 0.0
		await _espera(0.5)
		var b3 := _texto_boton()
		await _pulsar()
		await _espera(1.6)
		var fuera := current_scene.scene_file_path.get_file()
		c = (get_first_node_in_group("pintor") as Pintor).seguir as Caminante
		var vuelve := c.global_position.distance_to((current_scene.get_node(ruta) as Casa).to_global(p.pie)) if fuera == "prueba-casas.tscn" else 99.0
		var bien := b1 == "Entrar" and dentro == interior and b3 == "Salir" and vuelve < 2.5 and not c.bloqueado
		_ok(bien, "efe %s: entra con «%s» y está en %s; sale con «%s» a %s, a %.1f m de su puerta" % [interior, b1, dentro, b3, fuera, vuelve])
		print(">   F en %s: %s, dentro %s / %s, fuera a %.1f m %s" % [interior, b1, dentro, b3, vuelve, pisos])
		if fuera != "prueba-casas.tscn":
			change_scene_to_file(base)
			await _espera(1.0)
	root.gui_disable_input = true


# --- Lo cogido no reaparece y quien está en otro piso no se ve

func _reaparece() -> void:
	Memoria.nueva()
	change_scene_to_file("res://mundo/interiores/entramado.tscn")
	await _espera(0.8)
	var i := current_scene as Interior
	var caja := Node3D.new()
	var co := Cogible.new()
	co.nombre = "Llave"
	caja.add_child(co)
	i.get_node("Muebles").add_child(caja)
	var arriba := Npc.new()
	arriba.personaje = "tobias"
	arriba.position.y = i.pisos_y[1]
	i.get_node("Muebles").add_child(arriba)
	await process_frame
	i.mostrar_piso(0)
	_ok(caja.visible and not arriba.visible, "reaparece: abajo se ve la llave (%s) y no el Tobías de arriba (%s)" % [caja.visible, arriba.visible])
	co.usar_accion(0)
	_ok(not caja.visible and not arriba.visible, "reaparece: cogida la llave, ni ella (%s) ni Tobías de arriba (%s) se ven" % [caja.visible, arriba.visible])
	i.mostrar_piso(1)
	_ok(arriba.visible, "reaparece: arriba se ve a Tobías")
	i.mostrar_piso(0)
	_ok(not caja.visible and Memoria.lleva("llave"), "reaparece: de vuelta abajo la llave cogida no reaparece (visible %s, lleva %s)" % [caja.visible, Memoria.lleva("llave")])
	_ok(is_equal_approx(arriba.position.y, i.pisos_y[1]), "reaparece: Tobías ha cambiado de altura (%s)" % arriba.position.y)
	Memoria.nueva()


# --- El pueblo vivo

func _pueblo() -> void:
	Memoria.nueva()
	var ruta := "res://mundo/prueba-pueblo-vivo.tscn"
	if not await _cargar(ruta):
		return
	var fuera := current_scene
	var c: Caminante = (get_first_node_in_group("pintor") as Pintor).seguir as Caminante
	var cerrada := fuera.get_node("Pueblo/Encalada") as Casa
	_ok(cerrada.llave == "lleva:llave-casa-azul", "pueblo: la casa encalada no está cerrada con su llave")
	var boton := _boton(cerrada)
	_ok(boton != null and boton.accion == "Probar la puerta", "pueblo: la puerta cerrada debería ofrecer «Probar la puerta», no «%s»" % (boton.accion if boton else "nada"))
	boton.usado.emit()
	_ok(boton.lineas == PackedStringArray([cerrada.texto_cerrada]) and not Viaje.viajando() and current_scene == fuera, "pueblo: la puerta cerrada tiene que decirlo y no viajar")
	# La llave está a la vista en la plaza, es destacada y se coge.
	var llave := fuera.get_node("Pueblo/LlaveTorre") as Node3D
	var cog := llave.get_node("Cogible") as Cogible
	_ok(llave.visible and llave.is_in_group("destacado") and cog.en_bolsa() == "llave-casa-azul", "pueblo: la llave de la plaza no se ve, no es destacada o no es la llave-casa-azul")
	_ok(not Memoria.lleva("llave-casa-azul"), "pueblo: ya se lleva la llave antes de cogerla")
	var banco := fuera.get_node("Pueblo/BancoPlaza") as Node3D
	_ok(llave.global_position.distance_to(banco.global_position) < 1.0 and llave.global_position.y > 0.3, "pueblo: la llave no está sobre el banco de la plaza")
	c.global_position = llave.global_position + Vector3(0, -0.5, 1.2)
	await _espera(0.2)
	cog.usar_accion(0)
	_ok(Memoria.lleva("llave-casa-azul") and not llave.visible, "pueblo: coger la llave no la pasa a la bolsa y la esconde")
	_ok(boton.accion == "Entrar", "pueblo: con la llave la puerta debería ofrecer «Entrar», no «%s»" % boton.accion)
	# Y ahora se abre: entra en la encalada y sale por la misma puerta.
	var entro := Viaje.entrar(cerrada)
	_ok(entro, "pueblo: con la llave no se puede entrar")
	if entro:
		await _fin_viaje()
	_ok(current_scene.scene_file_path == "res://mundo/interiores/encalada.tscn", "pueblo: tras entrar con la llave no se está en la encalada")
	var salio := current_scene is Interior and Viaje.salir(current_scene as Interior)
	_ok(salio, "pueblo: no se puede salir de la encalada")
	if salio:
		await _fin_viaje()
	_ok(current_scene.scene_file_path == ruta, "pueblo: al salir no se vuelve al pueblo")
	# Lo cogido sigue cogido al volver.
	var vuelta := current_scene.get_node_or_null("Pueblo/LlaveTorre") as Node3D
	_ok(vuelta != null and not vuelta.visible, "pueblo: la llave cogida reaparece al volver al pueblo")
	# Las casas con interior enlazado: los que existen, cargan (casa-tobias la hace otro agente).
	for casa: Casa in current_scene.find_children("*", "Casa", true, false):
		if casa.interior != "res://mundo/interiores/casa-tobias.tscn":
			_ok(ResourceLoader.exists(casa.interior), "pueblo: la casa %s apunta a %s, que no existe" % [casa.name, casa.interior])
	Memoria.nueva()


## Espera a que acabe el viaje en marcha, como mucho 6 s: si no acaba, la comprobación siguiente lo dirá en vez de colgar la prueba.
func _fin_viaje() -> void:
	for i in 360:
		await process_frame
		if not Viaje.viajando():
			break
	await _espera(0.2)


## El granero lleno: muebles con cuerpo, lo que se puede mirar se alcanza andando, y el quinqué se enciende.
func _lleno(it: Interior, c: Caminante, q: String) -> void:
	var muebles := it.get_node("Muebles")
	for n: String in ["AperosA", "BarrilA", "HenoE1", "Arcon", "PajarHeno1", "PajarBarril"]:
		_ok(muebles.get_node(n).get_node_or_null("CuerpoMueble") != null, "%s: «%s» debería tener cuerpo solo" % [q, n])
	for n: String in ["HenoSuelto1", "PajarSuelto1", "Quinque", "Cuaderno"]:
		_ok(muebles.get_node(n).get_node_or_null("CuerpoMueble") == null, "%s: «%s» no debería tener cuerpo" % [q, n])
	var enc := muebles.get_node("Quinque/Encendible") as Encendible
	var luz := muebles.get_node("Quinque").find_children("*", "Light3D", true, false)[0] as Light3D
	_ok(not luz.visible, "%s: el quinqué empieza encendido" % q)
	enc.usar_accion(0)
	_ok(luz.visible and enc.texto(0) == "Apagar", "%s: el quinqué no se enciende" % q)
	enc.usar_accion(0)
	_ok(not luz.visible, "%s: el quinqué no se apaga" % q)
	_ok(is_equal_approx(muebles.get_node("Cuaderno").global_position.y, 4.35) and not (muebles.get_node("Cuaderno/Investigable") as Investigable).lineas.is_empty(), "%s: el cuaderno del pajar no tiene texto" % q)
	# Cada cosa que se mira se alcanza caminando desde la puerta o la escalera.
	for piso in it.pisos:
		it.mostrar_piso(piso)
		if piso == 0:
			c.global_position = it.entrada().posicion + Vector3(0, 0.05, 0)
		else:
			var s: Dictionary = it.elementos.escaleras[0]
			c.global_position = Vector3(s.llega_arriba.x, it.pisos_y[piso] + 0.05, s.llega_arriba.y)
		var g := _rejilla(it, c, piso)
		_rellenar(g, _celda(g, c.global_position))
		for n: Investigable in muebles.find_children("*", "Investigable", true, false):
			if it.piso_en(it.to_local(n.global_position).y) != piso:
				continue
			var cerca := _cerca_de(g, n.global_position, n.alcance - 0.2)
			_ok(cerca >= 0 and _andar_a(it, c, g, cerca), "%s: no se llega a «%s» (piso %d)" % [q, n.get_parent().name, piso])
	it.mostrar_piso(0)
