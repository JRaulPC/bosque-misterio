class_name Cinematica
extends Node
## Una cutscene dentro del juego: una lista de `Plano`s que mueven la cámara del Pintor.
##
## Se monta desde el inspector (lista `planos` y cómo arranca) o por código: `empezar()`.
## Mientras dura, el personaje no se maneja, no hay botón de interactuar y la cámara es suya.
## Al acabar, saltarla o salir del árbol, todo vuelve a como estaba.
## Saltar: Esc o B del mando mantenido 0,6 s, o pulsado dos veces seguidas.

## Ha empezado la cutscene.
signal empezada
## Empieza el plano `indice` de la lista.
signal plano_cambiado(indice: int)
## Ha acabado. `saltada` es verdadero si se cortó con Esc, B o `saltar()`.
signal terminada(saltada: bool)

## Los planos, en orden.
@export var planos: Array[Plano] = []

@export_group("Cuándo arranca")
## Arranca al usar esta cosa (su señal `usado`). Mejor sin `lineas` propias, para que no se pisen.
@export var al_usar: Investigable
## Arranca cuando el protagonista está a menos de estos metros (en planta). 0: nunca por cercanía.
@export_range(0.0, 50.0, 0.5, "or_greater") var al_acercarse := 0.0
## De qué se mide la cercanía. Vacío: el nodo padre de este, si es un Node3D.
@export var acercarse_a: Node3D
## Solo se reproduce una vez, lo arranque quien lo arranque.
@export var una_vez := false

@export_group("Mientras dura")
## Se puede saltar con Esc o B.
@export var se_puede_saltar := true
## Bandas negras de cine arriba y abajo.
@export var franjas := true
## Al acabar, la cámara vuelve suave al juego. Si no, se queda en el último plano hasta `liberar_camara()`.
@export var volver := true

enum Fase { NADA, CRUCE, MOVER, ANDAR, DECIR, VIDEO, ESPERA, SALIDA }

## Lo que dura cada fundido a negro, en segundos. Es el único modo de pasar de ISO a perspectiva sin que la niebla
## (que en perspectiva se mide desde el ojo) lo tape todo, y el far de 190 m impide alejarse lo bastante.
const FUNDIDO := 0.25
const ENTRADA_FRANJAS := 0.6
## Cuánto de la altura de la ventana ocupa cada franja.
const FRANJA := 0.11
const MANTENER := 0.6
const DOBLE := 0.45
const ALTO_OJOS := 0.92

class Pose:
	var persp := false
	var foco := Vector3.ZERO
	var metros := 25.0
	var giro := 0.0
	var inc := 0.0
	var pos := Vector3.ZERO
	var rot := Quaternion.IDENTITY
	var fov := 50.0

	func copia() -> Pose:
		var c := Pose.new()
		c.persp = persp
		c.foco = foco
		c.metros = metros
		c.giro = giro
		c.inc = inc
		c.pos = pos
		c.rot = rot
		c.fov = fov
		return c

var _fase := Fase.NADA
var _i := 0
var _t := 0.0
var _plano: Plano
var _pintor: Pintor
var _cam: Caminante
var _inter: Interactor
var _vineta: Node
var _antes_bloq := false
var _antes_activo := true
var _hecha := false
var _saltada := false
var _armada := true

var _pose: Pose
var _ini: Pose
var _iso_ref: Pose
var _pre: Pose
var _pre_foco := Vector3.ZERO
## Si la perspectiva sigue la orientación de mirar en todo momento (tras un corte o un cruce).
var _corto := false
var _eye_def := Vector3.ZERO
var _alto := 1.5

## A qué se mira: un nodo (si se sigue) o los puntos congelados.
var _on: Node3D
var _on_base: Node3D
var _os := Vector3.ZERO
var _oc := Vector3.ZERO

var _andando := false
var _dicho := false
var _espera_hecha := false
var _vineta_mia := false
var _despeje := 1.0
var _pp: PrimeraPersona
var _pp_dentro := false
var _ocultos: Array = []

var _fundido := 0.0
var _fundido_meta := 0.0
var _franja := 0.0
var _franja_meta := 0.0
var _mantenido := false
var _mant_t := 0.0
var _ultima := -10000
var _aviso_t := 0.0

var _capa_fundido: CanvasLayer
var _negro: ColorRect
var _capa_franjas: CanvasLayer
var _arriba: ColorRect
var _abajo: ColorRect
var _medios: Medios
var _capa_aviso: CanvasLayer
var _texto: Label


func _ready() -> void:
	process_priority = -5 # antes que el Pintor, para que dibuje el mismo cuadro
	_montar()
	if al_usar:
		al_usar.usado.connect(_usado)


## Arranca la cutscene. No hace nada si ya va, si es `una_vez` y ya se vio, o si otro manda en la cámara.
func empezar() -> void:
	if en_marcha() or (una_vez and _hecha):
		return
	if planos.is_empty() or not is_inside_tree():
		push_warning("Cinematica: no hay planos que enseñar.")
		return
	_pintor = Pintor.de(self)
	if _pintor == null:
		push_warning("Cinematica: no hay Pintor en esta escena.")
		return
	# Si se juega en primera persona se sale ahora y se vuelve al acabar.
	_pp = _buscar_primera()
	_pp_dentro = _pp != null and _pp.dentro()
	if _pp_dentro:
		_pp.salir()
	var antes := _leer()
	var otro := _pintor.mando_de as Cinematica
	if otro and otro != self and not otro.en_marcha():
		otro.liberar_camara() # una cutscene anterior que se quedó con la cámara
	if not _pintor.tomar(self):
		push_warning("Cinematica: otro tiene la cámara, no arranca.")
		if _pp_dentro:
			_pp.entrar()
		return
	_cam = _buscar_caminante()
	_inter = _buscar_interactor()
	_vineta = Vista.primero(self, "vineta")
	_pre = antes.copia()
	_pre.persp = false
	_pre_foco = _pintor.seguir.global_position if _pintor.seguir else antes.foco
	_despeje = 1.0
	_pose = antes
	_iso_ref = antes.copia()
	_iso_ref.persp = false
	_on = null
	_on_base = _pintor.seguir
	_os = antes.foco
	_oc = antes.foco + Vector3.UP * 0.8
	if _cam:
		_antes_bloq = _cam.bloqueado
		_cam.bloqueado = true
	if _inter:
		_antes_activo = _inter.activo
		_inter.activo = false
	_saltada = false
	_mantenido = false
	_fundido_meta = 0.0
	_franja_meta = 1.0 if franjas else 0.0
	if se_puede_saltar:
		_aviso_t = 3.0
		_texto.text = "Mantén Esc o B para saltar"
	empezada.emit()
	_empezar_plano(0)


## Corta la cutscene: el personaje queda en el último destino de `caminar_hasta` y todo se restaura.
func saltar() -> void:
	if en_marcha():
		_cerrar(true, false)


func en_marcha() -> bool:
	return _fase != Fase.NADA


## Suelta la cámara si la cutscene acabó con `volver` falso.
func liberar_camara() -> void:
	if not en_marcha() and is_instance_valid(_pintor):
		_pintor.soltar(self)


func _exit_tree() -> void:
	if en_marcha():
		_cerrar(true, true)
	elif is_instance_valid(_pintor):
		_pintor.soltar(self)


func _usado() -> void:
	if not en_marcha():
		empezar.call_deferred()


# ---------- Planos ----------

func _empezar_plano(i: int) -> void:
	while i < planos.size() and planos[i] == null:
		i += 1
	if i >= planos.size():
		_cerrar(false, false)
		return
	_i = i
	_plano = planos[i]
	_dicho = false
	_espera_hecha = false
	_andando = false
	var p := _plano
	_medios.plano(p.medios)
	if p.objetivo != "":
		var n := _buscar(p.objetivo)
		if n:
			_on = n
		else:
			push_warning("Cinematica: no hay ningún nodo «%s»." % p.objetivo)
	elif p.punto != Vector3.ZERO:
		_on = null
		_os = p.punto
		_oc = p.punto
	elif p.seguir and _on == null and is_instance_valid(_on_base):
		_on = _on_base
	if not p.seguir:
		_os = _suelo()
		_oc = _centro_obj()
		_on = null
	plano_cambiado.emit(i)
	var persp := p.tipo != Plano.Tipo.ISO
	if persp != _pose.persp and not p.corte:
		_fase = Fase.CRUCE
		_fundido_meta = 1.0
	else:
		_arrancar(persp != _pose.persp)


func _arrancar(cruce: bool) -> void:
	var p := _plano
	var persp := p.tipo != Plano.Tipo.ISO
	_restaurar_ocultos()
	if p.tipo == Plano.Tipo.OJOS:
		_preparar_ojos()
	if persp and p.tipo == Plano.Tipo.LIBRE:
		if _pose.persp:
			_eye_def = _pose.pos
		else:
			_eye_def = _centro_obj() + _pintor.vista_iso().basis.z * 8.0
	_corto = p.corte or (cruce and persp)
	if persp:
		_ini = _destino(p) if _corto else _pose.copia()
		_ini.persp = true
	else:
		_ini = _iso_ref.copia()
		if cruce or p.corte:
			var d := _destino(p)
			_ini.foco = d.foco
			if p.corte:
				_ini = d
		_ini.persp = false
	_fundido_meta = 0.0
	_t = 0.0
	_fase = Fase.MOVER
	_aplicar(_pose_en(0.0))
	if p.caminar_hasta != "" and _cam:
		var n := _buscar(p.caminar_hasta)
		if n:
			_andando = true
			_cam.llegado.connect(_llegado, CONNECT_ONE_SHOT)
			_cam.ir_a(n.global_position, p.correr)
		else:
			push_warning("Cinematica: no hay ningún nodo «%s» al que caminar." % p.caminar_hasta)
	if not _andando and p.gesto != "" and _cam:
		_cam.gesto(p.gesto)


func _llegado() -> void:
	_andando = false


## Pasa a lo siguiente que le falte al plano: caminar, hablar, acabar el vídeo, esperar, y luego el plano siguiente.
func _avanzar() -> void:
	var p := _plano
	if _andando:
		_fase = Fase.ANDAR
		return
	if not _dicho and not p.lineas.is_empty():
		_dicho = true
		if _vineta and _cam:
			var quien := p.nombre if p.nombre != "" else (_inter.nombre if _inter else "")
			_vineta.call("decir", _cam.modelo, quien, p.lineas)
			_vineta_mia = true
			_fase = Fase.DECIR
			return
		push_warning("Cinematica: no hay Vineta o Caminante para decir las líneas.")
	if _medios.ocupado():
		_fase = Fase.VIDEO
		return
	if not _espera_hecha and p.espera > 0.0:
		_espera_hecha = true
		_t = 0.0
		_fase = Fase.ESPERA
		return
	_empezar_plano(_i + 1)


func _process(delta: float) -> void:
	_fundir(delta)
	_bandas(delta)
	_avisar(delta)
	if _fase == Fase.NADA:
		_vigilar()
		return
	if _mantenido:
		_mant_t += delta
		if _mant_t >= MANTENER:
			_mantenido = false
			saltar()
			return
	_cuidar_ojos()
	match _fase:
		Fase.CRUCE:
			if _fundido >= 1.0:
				_arrancar(true)
		Fase.MOVER:
			_t += delta
			var seg := _plano.segundos
			_aplicar(_pose_en(1.0 if seg <= 0.0 else clampf(_t / seg, 0.0, 1.0)))
			if _t >= seg:
				_avanzar()
		Fase.ANDAR:
			_aplicar(_pose_en(1.0))
			if not _andando:
				if _plano.gesto != "" and _cam:
					_cam.gesto(_plano.gesto)
				_avanzar()
		Fase.DECIR:
			_aplicar(_pose_en(1.0))
			if not is_instance_valid(_vineta) or not _vineta.call("abierta"):
				_vineta_mia = false
				_avanzar()
		Fase.VIDEO:
			_aplicar(_pose_en(1.0))
			if not _medios.ocupado():
				_avanzar()
		Fase.ESPERA:
			_aplicar(_pose_en(1.0))
			_t += delta
			if _t >= _plano.espera:
				_avanzar()
		Fase.SALIDA:
			if _fundido >= 1.0:
				_fin()


## Pose del plano cuando ha avanzado `x` (0 a 1) del tiempo, sin la curva.
func _pose_en(x: float) -> Pose:
	var p := _plano
	var e := _curva(x, p.curva)
	var d := _destino(p)
	var r := Pose.new()
	r.persp = d.persp
	if not d.persp:
		r.foco = _ini.foco.lerp(d.foco, e)
		r.metros = _ini.metros * pow(d.metros / maxf(_ini.metros, 0.01), e)
		r.giro = lerpf(_ini.giro, d.giro, e)
		r.inc = lerpf(_ini.inc, d.inc, e)
		return r
	var base := _ini.pos.lerp(d.pos, e)
	if p.tipo == Plano.Tipo.LIBRE and p.orbita != 0.0:
		base = d.foco + Basis(Vector3.UP, deg_to_rad(p.orbita) * e) * (base - d.foco)
	if p.tipo == Plano.Tipo.LIBRE:
		base = _despejar(d.foco, base)
	r.pos = base
	r.rot = _mirar(base, d.foco)
	if not _corto:
		r.rot = _ini.rot.slerp(r.rot, e)
	r.fov = lerpf(_ini.fov, d.fov, e)
	return r


## Dónde acaba el plano ahora mismo, sin órbita. En perspectiva `foco` es el punto que se mira.
func _destino(p: Plano) -> Pose:
	var d := Pose.new()
	if p.tipo == Plano.Tipo.ISO:
		d.foco = _suelo() + p.desplazar
		d.metros = p.metros if p.metros > 0.0 else _iso_ref.metros
		d.giro = p.giro
		d.inc = p.inclinacion
		return d
	d.persp = true
	d.fov = p.campo
	if p.tipo == Plano.Tipo.OJOS:
		var quien := _quien_mira()
		var modelo := _modelo_de(quien)
		var delante := modelo.global_basis.z if modelo else Vector3.BACK
		delante.y = 0.0
		delante = delante.normalized()
		d.pos = (quien.global_position if quien else Vector3.ZERO) + Vector3.UP * _alto + delante * 0.12
		if p.objetivo != "" or p.punto != Vector3.ZERO:
			d.foco = _centro_obj() + p.desplazar
		else:
			d.foco = d.pos + delante * 10.0 + p.desplazar
		return d
	d.foco = _centro_obj() + p.desplazar
	var desde := _buscar(p.desde) if p.desde != "" else null
	if desde:
		d.pos = desde.global_position
	elif p.desde_punto != Vector3.ZERO:
		d.pos = p.desde_punto
	else:
		d.pos = _eye_def
	return d


func _aplicar(r: Pose) -> void:
	if not is_instance_valid(_pintor):
		return
	_pose = r
	_pintor.perspectiva = r.persp
	if r.persp:
		_pintor.ojo = Transform3D(Basis(r.rot), r.pos)
		_pintor.campo = r.fov
	else:
		_pintor.foco = r.foco
		_pintor.metros = r.metros
		_pintor.giro_extra = r.giro
		_pintor.inclinacion_extra = r.inc
		_iso_ref = r


## Si algo sólido (con cuerpo físico) se interpone entre lo que se mira y la cámara, la acerca a lo que mira, con suavidad.
func _despejar(mira: Vector3, ojo: Vector3) -> Vector3:
	var largo := mira.distance_to(ojo)
	var meta := 1.0
	var mundo := get_viewport().find_world_3d()
	if mundo and largo > 0.5:
		var q := PhysicsRayQueryParameters3D.create(mira, ojo)
		if _cam:
			q.exclude = [_cam.get_rid()]
		var h := mundo.direct_space_state.intersect_ray(q)
		if not h.is_empty():
			meta = clampf((mira.distance_to(h.position) - 0.4) / largo, 0.05, 1.0)
	_despeje = lerpf(_despeje, meta, 1.0 - exp(-12.0 * get_process_delta_time()))
	return mira + (ojo - mira) * _despeje


static func _curva(x: float, c: Plano.Curva) -> float:
	match c:
		Plano.Curva.LINEAL: return x
		Plano.Curva.ARRANQUE: return x * x * x
		Plano.Curva.FRENADO: return 1.0 - pow(1.0 - x, 3.0)
	return 0.5 - 0.5 * cos(PI * x)


static func _mirar(pos: Vector3, punto: Vector3) -> Quaternion:
	var dir := punto - pos
	if dir.length() < 0.001:
		return Quaternion.IDENTITY
	var arriba := Vector3.UP if absf(dir.normalized().y) < 0.999 else Vector3.FORWARD
	return Basis.looking_at(dir, arriba).get_rotation_quaternion()


# ---------- Final ----------

func _cerrar(saltada: bool, rapido: bool) -> void:
	if _fase == Fase.SALIDA:
		if rapido:
			_fin()
		return
	_saltada = saltada
	_mantenido = false
	_medios.quitar(rapido)
	if is_instance_valid(_cam):
		if _cam.llegado.is_connected(_llegado):
			_cam.llegado.disconnect(_llegado)
		_cam.parar()
		if saltada:
			_apurar_pasos()
	_andando = false
	if _vineta_mia and is_instance_valid(_vineta) and _vineta.call("abierta"):
		_vineta.call("cerrar")
	_vineta_mia = false
	_restaurar_ocultos()
	if volver and _pose.persp and not rapido:
		_fase = Fase.SALIDA
		_fundido_meta = 1.0
		return
	_fin()


## Al saltar, el personaje se queda donde habría acabado: en el último `caminar_hasta` que quedaba.
func _apurar_pasos() -> void:
	var destino := Vector3.INF
	for j in range(_i, planos.size()):
		if planos[j] and planos[j].caminar_hasta != "":
			var n := _buscar(planos[j].caminar_hasta)
			if n:
				destino = n.global_position
	if destino != Vector3.INF:
		_cam.global_position = Vector3(destino.x, _cam.global_position.y, destino.z)


func _fin() -> void:
	if is_instance_valid(_pintor) and _pintor.mando_de == self:
		if volver:
			if _pose.persp:
				# Se vuelve a la isométrica de antes mientras la pantalla está a negro.
				_pintor.perspectiva = false
				_pintor.foco = _pre_foco
				_pintor.metros = _pre.metros
				_pintor.giro_extra = _pre.giro
				_pintor.inclinacion_extra = _pre.inc
			_pintor.soltar(self)
	if _pp_dentro and volver and is_instance_valid(_pp) and is_instance_valid(_pintor) and _pintor.mando_de == null:
		_pp.entrar()
	_pp_dentro = false
	if is_instance_valid(_cam) and _cam.bloqueado:
		_cam.bloqueado = _antes_bloq
	if is_instance_valid(_inter) and not _inter.activo:
		_inter.activo = _antes_activo
	_franja_meta = 0.0
	_fundido_meta = 0.0
	_aviso_t = 0.0
	_fase = Fase.NADA
	_hecha = true
	_armada = false
	terminada.emit(_saltada)


# ---------- Búsquedas ----------

func _buscar(nombre: String) -> Node3D:
	var raiz: Node = _pintor.get_parent() if _pintor else get_tree().current_scene
	var n := raiz.find_child(nombre, true, false) as Node3D
	if n == null and get_tree().current_scene:
		n = get_tree().current_scene.find_child(nombre, true, false) as Node3D
	return n


func _buscar_caminante() -> Caminante:
	if _pintor.seguir is Caminante:
		return _pintor.seguir
	for n in get_tree().root.find_children("*", "CharacterBody3D", true, false):
		if n is Caminante and n.get_viewport() == get_viewport():
			return n
	return null


func _buscar_primera() -> PrimeraPersona:
	for n in get_tree().root.find_children("*", "Node", true, false):
		if n is PrimeraPersona and n.get_viewport() == get_viewport():
			return n
	return null


func _buscar_interactor() -> Interactor:
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n is Interactor and n.get_viewport() == get_viewport():
			return n
	return null


func _suelo() -> Vector3:
	return _on.global_position if is_instance_valid(_on) else _os


func _centro_obj() -> Vector3:
	return _centro(_on) if is_instance_valid(_on) else _oc


## El centro de lo que se ve de un nodo (o su posición, si no tiene malla o es enorme).
func _centro(n: Node3D) -> Vector3:
	var caja := _caja(n)
	if caja.size == Vector3.ZERO or caja.size.length() > 30.0:
		return n.global_position
	return caja.get_center()


static func _caja(n: Node3D) -> AABB:
	var total := AABB()
	var primera := true
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var a := m.global_transform * m.get_aabb()
		total = a if primera else total.merge(a)
		primera = false
	return total


func _quien_mira() -> Node3D:
	if _plano.desde != "":
		var n := _buscar(_plano.desde)
		if n:
			return n
	return _cam


func _modelo_de(n: Node3D) -> Node3D:
	return (n as Caminante).modelo if n is Caminante else n


func _preparar_ojos() -> void:
	var quien := _quien_mira()
	if quien == null:
		return
	var modelo := _modelo_de(quien)
	var caja := _caja(modelo)
	_alto = (caja.position.y - quien.global_position.y) + caja.size.y * ALTO_OJOS if caja.size != Vector3.ZERO else 1.5
	_ocultos.append([modelo, modelo.visible])
	modelo.visible = false


## Si cambian el modelo mientras se mira desde sus ojos (Probador), el nuevo también se esconde.
func _cuidar_ojos() -> void:
	if _plano.tipo != Plano.Tipo.OJOS:
		return
	for o: Array in _ocultos:
		if not is_instance_valid(o[0]):
			_ocultos.clear()
			_preparar_ojos()
			return


func _restaurar_ocultos() -> void:
	for o: Array in _ocultos:
		if is_instance_valid(o[0]):
			o[0].visible = o[1]
	_ocultos.clear()


# ---------- Disparadores ----------

func _vigilar() -> void:
	if al_acercarse <= 0.0 or (una_vez and _hecha) or not is_inside_tree():
		return
	var ref := acercarse_a if acercarse_a else get_parent() as Node3D
	if ref == null:
		return
	if _cam == null or not is_instance_valid(_cam):
		var p := Pintor.de(self)
		if p == null:
			return
		_pintor = p
		_cam = _buscar_caminante()
		if _cam == null:
			return
	var d := ref.global_position - _cam.global_position
	var lejos := Vector2(d.x, d.z).length()
	if lejos <= al_acercarse:
		if _armada:
			_armada = false
			empezar()
	elif lejos > al_acercarse + 0.5:
		_armada = true


# ---------- Saltar y capas ----------

func _input(evento: InputEvent) -> void:
	if _fase == Fase.NADA:
		return
	var esc: bool = evento is InputEventKey and (evento.keycode == KEY_ESCAPE or evento.physical_keycode == KEY_ESCAPE)
	var b: bool = evento is InputEventJoypadButton and evento.button_index == JOY_BUTTON_B
	if not esc and not b:
		return
	# Con cutscene, Esc y B son nuestros: que un menú de pausa no se abra encima.
	get_viewport().set_input_as_handled()
	if not se_puede_saltar or (evento is InputEventKey and evento.echo):
		return
	if not evento.pressed:
		_mantenido = false
		return
	var ahora := Time.get_ticks_msec()
	if ahora - _ultima < DOBLE * 1000.0:
		saltar()
		return
	_ultima = ahora
	_mantenido = true
	_mant_t = 0.0
	_aviso_t = 2.0


func _fundir(delta: float) -> void:
	_fundido = move_toward(_fundido, _fundido_meta, delta / FUNDIDO)
	_negro.color.a = _fundido
	_capa_fundido.visible = _fundido > 0.0


func _bandas(delta: float) -> void:
	_franja = move_toward(_franja, _franja_meta, delta / ENTRADA_FRANJAS)
	var h := get_viewport().get_visible_rect().size.y * FRANJA * smoothstep(0.0, 1.0, _franja)
	_arriba.offset_bottom = h
	_abajo.offset_top = -h
	_capa_franjas.visible = h > 0.5


func _avisar(delta: float) -> void:
	_aviso_t = maxf(0.0, _aviso_t - delta)
	var a := clampf(_aviso_t, 0.0, 0.5) / 0.5 * 0.75
	_texto.text = "Saltando…" if _mantenido and _mant_t > 0.15 else "Mantén Esc o B para saltar"
	_texto.modulate.a = a
	_capa_aviso.visible = a > 0.0


func _montar() -> void:
	# El fundido va debajo de las franjas, y las dos por debajo de la viñeta (capa 20).
	_capa_fundido = CanvasLayer.new()
	_capa_fundido.layer = 18
	_capa_fundido.visible = false
	_negro = ColorRect.new()
	_negro.color = Color(0, 0, 0, 0)
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa_fundido.add_child(_negro)
	add_child(_capa_fundido)
	_capa_franjas = CanvasLayer.new()
	_capa_franjas.layer = 19
	_capa_franjas.visible = false
	_arriba = _banda(true)
	_abajo = _banda(false)
	add_child(_capa_franjas)
	_medios = Medios.new() # tras las franjas: misma capa, y queda encima
	add_child(_medios)
	_capa_aviso = CanvasLayer.new()
	_capa_aviso.layer = 21
	_capa_aviso.visible = false
	_texto = Label.new()
	_texto.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_texto.offset_top = -48
	_texto.offset_bottom = -16
	_texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_texto.add_theme_font_size_override("font_size", 16)
	_texto.add_theme_color_override("font_color", Color.WHITE)
	_texto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_texto.add_theme_constant_override("outline_size", 4)
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa_aviso.add_child(_texto)
	add_child(_capa_aviso)


func _banda(arriba: bool) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_right = 1.0
	if not arriba:
		r.anchor_top = 1.0
		r.anchor_bottom = 1.0
	_capa_franjas.add_child(r)
	return r


## El estado de la cámara del Pintor ahora mismo.
func _leer() -> Pose:
	var r := Pose.new()
	r.foco = _pintor.foco
	r.metros = _pintor.metros
	r.giro = _pintor.giro_extra
	r.inc = _pintor.inclinacion_extra
	if _pintor.perspectiva:
		r.persp = true
		r.pos = _pintor.ojo.origin
		r.rot = _pintor.ojo.basis.orthonormalized().get_rotation_quaternion()
		r.fov = _pintor.campo
	return r
