extends SceneTree
## Comprueba cómo anda y cómo se sienta el personaje, en mundo/prueba-objetos.tscn. Lo lanza herramientas/juego.mjs.
##
## Andar: para cada personaje, caminando y corriendo, con estilos a 60 cuadros por segundo y a 15 (que solo mueven el viento y el agua a saltos),
## mide en el juego cuánto patina el pie de apoyo en cada paso y cuánto se hunde o flota. Se siguen tres puntos de la malla de cada
## pie (talón, bola y punta, como los dibuja la piel): un punto «apoya» mientras está a menos de 4 mm de la altura que tiene de pie
## y, entonces, tiene que estar quieto en el mundo. Patinar es lo que se mueve. Cuenta el peor punto de cada apoyo.
## Sentarse: sentarse, levantarse, asiento ocupado o borrado, hablar sentado y asientos de otras alturas, con pulsaciones simuladas.
##
## Con `medir` solo se miden y se cuentan los pasos, sin topes: sirve para comparar con otras versiones.

const ESCENA := "res://mundo/prueba-objetos.tscn"
## Un punto del pie apoya si está a menos de esto de la altura que tiene de pie y quieto.
const APOYA := 0.004
## Topes en centímetros. Se aplican en las velocidades «con tope» (las que el juego usa de verdad).
const TOPE_PATINA_MEDIA := 2.5
const TOPE_PATINA_MAXIMA := 4.0
const TOPE_HUNDE := 1.5
const TOPE_FLOTA := 3.0

var _fallos := 0
var _hechas := 0
var _dir := ""
var _pedido: Dictionary
var _c: Caminante
var _p: Pintor
var _tabla: Array[Dictionary] = []


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_pedido = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	_dir = a[1]
	Memoria.carpeta = "user://partidas-prueba-andar"
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.gui_disable_input = true
	_hacer.call_deferred()


func _ok(cond: bool, texto: String) -> void:
	_hechas += 1
	if not cond:
		_fallos += 1
		print("> ✗ ", texto)


func _dato(texto: String) -> void:
	print("> ", texto)


func _hacer() -> void:
	if _pedido.get("andar", true):
		await _andar()
	if _pedido.get("sentar", true):
		await _sentar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partidas-prueba-andar"))
	print("> %d comprobaciones, %d fallos" % [_hechas, _fallos])
	print("> FIN")
	quit(1 if _fallos else 0)


func _cargar() -> void:
	change_scene_to_file(ESCENA)
	for i in 4:
		await process_frame
	for i in 4:
		await physics_frame
	_c = current_scene.find_child("Caminante", true, false) as Caminante
	_p = get_first_node_in_group("pintor") as Pintor


func _ruta(nombre: String) -> String:
	var suyo := Personaje.ruta_modelo(nombre)
	return suyo if ResourceLoader.exists(suyo) else "res://assets/modelos/%s.glb" % nombre


# ---------- Andar ----------

## Avisa al final de cada cuadro, cuando todos han colocado ya lo que se va a dibujar.
class Final extends Node:
	signal cuadro
	func _process(_delta: float) -> void:
		cuadro.emit()


## Con un estilo a 15 cuadros por segundo, el personaje avanza lo mismo en cada cuadro del juego y no se queda congelado entre medias.
func _fluidez() -> void:
	await _cargar()
	_p.estilo["cuadros"] = 15.0
	_c.global_position = Vector3(-30.0, 0.05, 20.0)
	_c.ir_a(Vector3(60.0, 0.05, 20.0))
	for i in 120:
		await process_frame
	var f := Final.new()
	f.process_priority = 1000
	root.add_child(f)
	await f.cuadro
	var x := _c.modelo.global_position.x
	var avances: Array[float] = []
	for i in 120:
		await f.cuadro
		avances.append((_c.modelo.global_position.x - x) * 1000.0)
		x = _c.modelo.global_position.x
	_c.parar()
	f.queue_free()
	_dato("fluidez: avanza entre %.1f y %.1f mm por cuadro" % [avances.min(), avances.max()])
	_ok(avances.min() > 0.0 and avances.max() < avances.min() * 1.2, "andar va a tirones: avanza entre %.1f y %.1f mm por cuadro" % [avances.min(), avances.max()])


func _andar() -> void:
	await _fluidez()
	_dato("%-22s %-8s %6s %5s  %-26s %7s %8s %6s" % ["personaje", "andar", "m/s", "cuad.", "patina cm/paso (media, máx)", "hunde", "flota", "ritmo"])
	for nombre: String in _pedido.personajes:
		if _c == null:
			await _cargar()
		var m := (load(_ruta(nombre)) as PackedScene).instantiate() as Node3D
		root.add_child(m)
		var a := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var corre := a.has_animation("correr")
		var ref := Marcha.velocidad(m, a, "caminar")
		_dato("%s: velocidad del pie de apoyo en la animación: caminar %.2f m/s, correr %.2f m/s" % [nombre, ref, Marcha.velocidad(m, a, "correr")])
		m.free()
		for modo: String in ["caminar", "correr"]:
			if modo == "correr" and not corre:
				continue
			var velocidades: Array = _pedido.velocidades[modo]
			if not corre:
				# Un animal solo tiene un paso, y va a la velocidad que le toca: se mide ahí, un poco por encima de como se hizo.
				velocidades = [{"v": snappedf(ref * 1.25, 0.01), "tope": true}]
			for v: Dictionary in velocidades:
				for cuadros: int in _pedido.cuadros:
					var r := await _medir(nombre, modo == "correr", float(v.v), cuadros)
					if r.is_empty():
						continue # no sabe correr
					var linea := "%-22s %-8s %6.2f %5d  %5.2f, %5.2f (%2d pasos)       %5.2f   %5.2f  %5.2f" % [nombre, modo, v.v, cuadros if cuadros > 0 else 60, r.media, r.maxima, r.pasos, r.hunde, r.flota, r.ritmo]
					_dato(linea + ("" if v.get("tope", false) else "  (no se comprueba)"))
					if v.get("tope", false) and not _pedido.get("solo_medir", false):
						var quien := "%s %s a %.1f m/s, %d cuadros" % [nombre, modo, v.v, cuadros if cuadros > 0 else 60]
						_ok(r.pasos >= 3, "%s: se han medido %d pasos" % [quien, r.pasos])
						_ok(r.media <= TOPE_PATINA_MEDIA, "%s: patina %.2f cm por paso (tope %.1f)" % [quien, r.media, TOPE_PATINA_MEDIA])
						_ok(r.maxima <= TOPE_PATINA_MAXIMA, "%s: un paso patina %.2f cm (tope %.1f)" % [quien, r.maxima, TOPE_PATINA_MAXIMA])
						_ok(r.hunde <= TOPE_HUNDE, "%s: el pie se hunde %.2f cm (tope %.1f)" % [quien, r.hunde, TOPE_HUNDE])
						if modo == "caminar":
							_ok(r.flota <= TOPE_FLOTA, "%s: ningún pie toca el suelo hasta %.2f cm (tope %.1f)" % [quien, r.flota, TOPE_FLOTA])


## Camina (o corre) en línea recta sobre suelo llano y mide los pies durante cuatro segundos, ya a ritmo.
func _medir(nombre: String, corre: bool, velocidad: float, cuadros: int) -> Dictionary:
	await _cargar()
	_p.estilo["cuadros"] = float(cuadros)
	var modelo := (load(_ruta(nombre)) as PackedScene).instantiate() as Node3D
	_c.cambiar_modelo(modelo)
	if corre and not _c._anima.has_animation("correr"):
		return {}
	_c.paso = velocidad
	_c.deprisa = velocidad
	_c.global_position = Vector3(-30.0, 0.05, 20.0)
	_c.modelo.rotation.y = PI / 2.0
	_c.velocity = Vector3.ZERO
	var puntos := Marcha.apoyos(_c.modelo)
	if puntos.is_empty():
		return {}
	# El suelo es lo más bajo que llega un pie de pie, quieto; y cada punto apoya cuando vuelve a la altura que tiene en reposo.
	var suelo := INF
	var bases := PackedFloat32Array()
	_c._anima.play("quieto")
	_c._anima.seek(0.0, true)
	_c._anima.advance(0.0)
	for p in puntos:
		var y := Marcha.en_mundo(p).y
		bases.append(y)
		suelo = minf(suelo, y)
	_c.ir_a(Vector3(60.0, 0.05, 20.0), corre)
	for i in 120:
		await process_frame
	var cuadros_n := int(4.0 * 60.0)
	var trazas: Array = []
	var ritmo := 0.0
	for i in cuadros_n:
		await process_frame
		var fila: Array[Vector3] = []
		for p in puntos:
			fila.append(Marcha.en_mundo(p))
		trazas.append(fila)
		ritmo += _c._anima.speed_scale
	_c.parar()
	var r := _analizar(puntos, trazas, suelo, bases)
	r.ritmo = ritmo / cuadros_n
	return r


## Con los puntos de cada cuadro: patinaje por paso, hundimiento y flotación (centímetros).
func _analizar(puntos: Array[Dictionary], trazas: Array, suelo: float, bases: PackedFloat32Array) -> Dictionary:
	var pies: Array[String] = []
	for p in puntos:
		if p.pie not in pies:
			pies.append(p.pie)
	var hunde := 0.0
	var flota := 0.0
	for fila: Array in trazas:
		var bajo := INF
		for q: Vector3 in fila:
			bajo = minf(bajo, q.y - suelo)
		hunde = maxf(hunde, -bajo)
		flota = maxf(flota, bajo)
	var pasos: Array[float] = []
	var n := trazas.size()
	for pie in pies:
		var idx: Array[int] = []
		for i in puntos.size():
			# Solo los puntos que de pie tocan el suelo: la punta de una bota levanta unos centímetros y no es un apoyo.
			if puntos[i].pie == pie and bases[i] - suelo < 0.012:
				idx.append(i)
		var i := 0
		while i < n:
			if not _apoya(trazas[i], idx, bases):
				i += 1
				continue
			var j := i
			while j + 1 < n and _apoya(trazas[j + 1], idx, bases):
				j += 1
			# Un apoyo que empieza o acaba con la medición no cuenta: está cortado.
			if i > 0 and j < n - 1 and j - i >= 6:
				var peor := 0.0
				for k in idx:
					var largo := 0.0
					for f in range(i + 2, j - 2): # sin los dos cuadros de cada extremo: tocar el suelo y despegar no son patinar
						var a: Vector3 = trazas[f][k]
						var b: Vector3 = trazas[f + 1][k]
						if a.y - bases[k] < APOYA and b.y - bases[k] < APOYA:
							largo += Vector2(b.x - a.x, b.z - a.z).length()
					peor = maxf(peor, largo)
				pasos.append(peor * 100.0)
			i = j + 1
	var media := 0.0
	var maxima := 0.0
	for s in pasos:
		media += s
		maxima = maxf(maxima, s)
	return {"media": media / maxf(pasos.size(), 1), "maxima": maxima, "pasos": pasos.size(), "hunde": hunde * 100.0, "flota": flota * 100.0, "ritmo": 1.0}


func _apoya(fila: Array, idx: Array[int], bases: PackedFloat32Array) -> bool:
	for k in idx:
		if (fila[k] as Vector3).y - bases[k] < APOYA:
			return true
	return false


# ---------- Sentarse ----------

func _hasta(cond: Callable, seg := 6.0) -> bool:
	var t := 0.0
	while t < seg:
		if cond.call():
			return true
		await process_frame
		t += 1.0 / 60.0
	return cond.call()


func _esperar(seg: float) -> void:
	await _hasta(func() -> bool: return false, seg)


func _tecla(k: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await process_frame
	var u := e.duplicate() as InputEventKey
	u.pressed = false
	Input.parse_input_event(u)
	Input.flush_buffered_events()
	await process_frame


## Una silla de 42 cm (o la altura dada) en ese sitio, mirando hacia `yaw`, con un Asiento.
func _silla(pos: Vector3, yaw: float, altura := 0.42, nombre := "Silla") -> Asiento:
	var n := Node3D.new()
	n.name = nombre
	n.position = pos
	n.rotation.y = yaw
	current_scene.add_child(n)
	var a := Asiento.new()
	a.altura_asiento = altura
	n.add_child(a)
	return a


func _cargar_con(nombre: String) -> void:
	await _cargar()
	_c.cambiar_modelo((load(_ruta(nombre)) as PackedScene).instantiate())
	_c.bloqueado = false
	_p.estilo["cuadros"] = 15.0


func _a_la_vista(a: Asiento) -> void:
	# El personaje, a dos metros por delante del asiento, de cara a él.
	var d := Vector3(sin(a.rumbo_global()), 0.0, cos(a.rumbo_global()))
	_c.global_position = a.punto_global() + d * 2.5
	_c.global_position.y = 0.05
	_c.modelo.rotation.y = a.rumbo_global() + PI
	_c.velocity = Vector3.ZERO


func _sentado(a: Asiento) -> bool:
	return a.sentado_aqui()


func _libre(a: Asiento) -> bool:
	return a._estado == Asiento.LIBRE and not _c.sentado


func _cadera_y() -> float:
	var esq := _c.modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	return (esq.global_transform * esq.get_bone_global_pose(esq.find_bone("cadera")).origin).y - _c.global_position.y


func _sentar() -> void:
	_dato("--- sentarse ---")
	root.gui_disable_input = false # hacen falta las pulsaciones simuladas
	# 1. Sentarse y levantarse con una dirección.
	await _cargar_con("marga")
	var a := _silla(Vector3(12, 0, 12), 0.0)
	_a_la_vista(a)
	await _esperar(0.2)
	_ok(a.ofrecidas() == [0] and a.texto(0) == "Sentarse", "un asiento libre ofrece «Sentarse»")
	a.usar_accion(0)
	_ok(_c.bloqueado, "al empezar a sentarse queda bloqueado")
	_ok(await _hasta(func() -> bool: return _sentado(a), 8.0), "camina hasta el asiento, se gira y se sienta")
	_ok(_c.sentado and _c.postura == "sentado" and a.ocupante == _c, "queda sentado y el asiento sabe quién lo ocupa")
	var dist := Vector2(_c.global_position.x - a.punto_de_pie().x, _c.global_position.z - a.punto_de_pie().z).length()
	_ok(dist < 0.05, "se sienta en su sitio, delante del asiento (a %.3f m)" % dist)
	_ok(absf(angle_difference(_c.modelo.rotation.y, a.rumbo_global())) < 0.1, "mira hacia donde mira el asiento")
	var y := _cadera_y()
	_dato("cadera sentada a %.3f m (asiento 0.42)" % y)
	_ok(y > 0.45 and y < 0.60, "la cadera queda sobre el asiento (%.3f m)" % y)
	_ok(a.ofrecidas() == [0] and a.texto(0) == "Levantarse", "sentado se ofrece «Levantarse»")
	await _esperar(0.7)
	var delante := _c.global_position
	Input.action_press("ui_left")
	_ok(await _hasta(func() -> bool: return not _c.sentado, 4.0), "una dirección lo levanta")
	Input.action_release("ui_left")
	await _esperar(0.3)
	_ok(not _c.bloqueado and a.libre() and _libre(a), "de pie queda libre, el asiento libre y el personaje desbloqueado")
	_ok(_c.global_position.distance_to(delante) < 0.05, "se levanta donde estaba de pie, sin saltos")
	_ok(_c.postura == "", "ya no tiene postura de sentado")
	# 2. Si otro lo tenía bloqueado, lo sigue teniendo; F también levanta.
	_c.bloqueado = true
	a.usar_accion(0)
	_ok(await _hasta(func() -> bool: return _sentado(a), 8.0), "se sienta también con el personaje ya bloqueado")
	await _esperar(0.7)
	await _tecla(KEY_F)
	_ok(await _hasta(func() -> bool: return not _c.sentado, 4.0), "F lo levanta")
	await _esperar(0.3)
	_ok(_c.bloqueado, "si otro lo tenía bloqueado, lo sigue estando al levantarse")
	_c.bloqueado = false
	# 3. Asiento ocupado por un Npc: no se ofrece, y el Npc está sentado y no se gira al hablarle.
	var b := _silla(Vector3(16, 0, 12), PI, 0.45, "Banco")
	var npc := Npc.new()
	npc.personaje = "tobias"
	npc.asiento = b
	current_scene.add_child(npc)
	await _esperar(0.3)
	_ok(npc.esta_sentado() and b.ocupante == npc, "un Npc con asiento empieza sentado en él")
	_ok(b.ofrecidas().is_empty(), "un asiento ocupado no se ofrece")
	_ok(npc.animacion() == "sentado", "el Npc sentado anima «sentado» (anima «%s»)" % npc.animacion())
	var giro_npc := npc.modelo.rotation.y
	_a_la_vista(b)
	_c.global_position = a.punto_global() + Vector3(0, 0.05, -3)
	npc.mirar_a(_c.global_position)
	await _esperar(0.3)
	_ok(absf(angle_difference(npc.modelo.rotation.y, giro_npc)) < 0.01, "el Npc sentado no se gira hacia quien le habla")
	npc.gesto("asentir")
	await _esperar(0.1)
	_ok(npc.animacion() == "sentado-asentir", "el gesto del Npc sentado es el de sentado (sale «%s»)" % npc.animacion())
	npc.dejar_de_hablar()
	# 4. Hablar sentado.
	_a_la_vista(a)
	a.usar_accion(0)
	_ok(await _hasta(func() -> bool: return _sentado(a), 8.0), "se sienta otra vez")
	var giro := _c.modelo.rotation.y
	var otro := Npc.new()
	otro.personaje = "tobias"
	otro.position = a.punto_global() + Vector3(0, 0.05, 1.2)
	current_scene.add_child(otro)
	await _esperar(0.3)
	otro._al_usar()
	await _esperar(0.5)
	var conv := Vista.primero(current_scene, "conversacion") as Conversacion
	_ok(conv != null and conv.interlocutor() == otro, "se puede hablar con alguien estando sentado")
	_ok(_c.sentado and _c.postura == "sentado", "hablando sigue sentado")
	_ok(absf(angle_difference(_c.modelo.rotation.y, giro)) < 0.01, "al hablar no gira el cuerpo hacia el otro")
	_c.gesto("hablar")
	await _esperar(0.2)
	_ok(_c._anima.current_animation == "sentado-hablar", "su gesto es «sentado-hablar» (sale «%s»)" % _c._anima.current_animation)
	_ok(_cadera_y() < 0.65, "el gesto no lo pone de pie (cadera a %.2f m)" % _cadera_y())
	if conv:
		conv.terminar()
	_c.gesto("")
	await _esperar(0.3)
	otro.queue_free()
	# 5. Salida con algo delante: se levanta a un lado, sin saltos.
	var bloque := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = Vector3(0.4, 2.0, 0.5)
	forma.shape = caja
	bloque.add_child(forma)
	bloque.position = a.punto_de_pie() + Vector3(0, 1.0, 0.3)
	current_scene.add_child(bloque)
	await _esperar(0.1)
	var salto := 0.0
	var antes := _c.global_position
	_ok(a.levantar(), "se levanta aunque haya algo delante (a un lado)")
	for i in 150:
		await process_frame
		salto = maxf(salto, _c.global_position.distance_to(antes))
		antes = _c.global_position
	_dato("salto máximo entre cuadros al levantarse de lado: %.3f m" % salto)
	_ok(salto < 0.03, "al levantarse hacia un lado no salta de golpe (%.3f m por cuadro)" % salto)
	_dato("tras levantarse de lado: sentado=%s, estado=%d, en %s, de pie en %s, bloque en %s" % [_c.sentado, a._estado, _c.global_position, a.punto_de_pie(), bloque.position])
	_ok(not _c.sentado and absf(_c.global_position.z - bloque.position.z) > 0.0 and Vector2(_c.global_position.x - bloque.position.x, _c.global_position.z - bloque.position.z).length() > 0.5, "queda en un sitio libre, no dentro de lo que había delante")
	bloque.queue_free()
	await _esperar(0.2)
	# 6. El asiento desaparece con alguien sentado.
	_a_la_vista(a)
	a.usar_accion(0)
	_ok(await _hasta(func() -> bool: return _sentado(a), 8.0), "se sienta para probar que el asiento desaparezca")
	var silla := a.get_parent()
	silla.queue_free()
	await _esperar(0.2)
	_ok(not _c.sentado and not _c.bloqueado and _c.postura == "", "si el asiento desaparece, se suelta y queda de pie")
	# 7. Cambio de escena sentado.
	var c2 := _c
	var a2 := _silla(Vector3(12, 0, 12), 0.0)
	_a_la_vista(a2)
	a2.usar_accion(0)
	_ok(await _hasta(func() -> bool: return _sentado(a2), 8.0), "se sienta para probar el cambio de escena")
	await _cargar()
	_ok(not is_instance_valid(c2) and _c != null and not _c.sentado and not _c.bloqueado, "al cambiar de escena sentado, la nueva empieza libre")
	# 8. Alturas de asiento y estaturas.
	_dato("%-22s %6s %9s %s" % ["personaje", "altura", "cadera", "pies"])
	for nombre: String in _pedido.personajes:
		if nombre in ["zorro", "ciervo-palido"]:
			continue
		for h: float in [0.35, 0.42, 0.45, 0.50]:
			await _cargar_con(nombre)
			var s := _silla(Vector3(12, 0, 12), 0.0, h)
			_a_la_vista(s)
			var puntos := Marcha.apoyos(_c.modelo)
			var suelo := INF
			for q in puntos:
				suelo = minf(suelo, Marcha.en_mundo(q).y)
			s.usar_accion(0)
			if not await _hasta(func() -> bool: return _sentado(s), 8.0):
				_ok(false, "%s no llega a sentarse a %.2f m" % [nombre, h])
				continue
			await _esperar(0.3)
			var bajo := INF
			for q in puntos:
				bajo = minf(bajo, Marcha.en_mundo(q).y)
			var hueco := (bajo - suelo) * 100.0
			var ch := _cadera_y()
			_dato("%-22s %6.2f %8.3f m  %s" % [nombre, h, ch, "apoyados" if hueco < 1.5 else "colgando a %.1f cm" % hueco])
			_ok(hueco > -1.2, "%s a %.2f m: los pies no atraviesan el suelo (%.1f cm)" % [nombre, h, hueco])
			_ok(absf(ch - (h + 0.075)) < 0.06, "%s a %.2f m: la cadera queda sobre el asiento (%.3f)" % [nombre, h, ch])
