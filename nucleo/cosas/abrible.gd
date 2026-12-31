class_name Abrible
extends Investigable
## Puerta, cajón, arcón, tapa...: gira o desliza una o dos hojas, que son nodos aparte con el origen en la bisagra.
## Se cuelga del mueble. Los modelos hechos con el editor de objetos ya traen sus partes móviles, con su eje y su
## recorrido: si no se indica ninguna hoja, abre todas las del mueble, o solo las de `partes`.
## La acción principal abre y cierra (`accion` dice «Abrir»; `accion_cerrar`, «Cerrar»).
## Estado en la memoria: `abierto`, y `desbloqueado` si hay llave.

enum Modo { GIRA, DESLIZA }

## Lo que dice el botón con la cosa abierta.
@export var accion_cerrar := "Cerrar"
@export var abierto_al_inicio := false
@export_group("Partes del modelo")
## Qué partes del modelo mueve, por su nombre (`puertaI`, `cajon1`). Vacío: todas. No cuenta si se indica una hoja.
@export var partes := PackedStringArray()
@export_group("Hojas")
@export var hoja: Node3D
@export var hoja_2: Node3D
@export var modo := Modo.GIRA
## Grados que gira (modo gira) sobre `eje`, en el espacio de la hoja. La segunda hoja gira al revés.
@export_range(-170.0, 170.0, 1.0) var angulo := 90.0
@export var eje := Vector3.UP
## Cuánto y hacia dónde se desliza (modo desliza), en el espacio de la hoja. La segunda va al revés.
@export var desplazamiento := Vector3(0.0, 0.0, 0.4)
@export_range(0.05, 3.0, 0.05) var tiempo := 0.5
@export_group("Cerradura")
## Qué hay que llevar en la bolsa para abrirla la primera vez (por ejemplo, `llave-oxidada`). Vacío: sin llave.
@export var llave := ""
## Se gasta al abrir.
@export var gastar_llave := false
@export_group("Paso")
## Mientras está cerrada corta el paso: un cuerpo del tamaño de las hojas que se quita al abrir.
## Al cerrar no se vuelve a poner si el personaje está en medio.
@export var bloquea := false

var _abierto := false
var _t := 0.0
var _hojas: Array[Node3D] = []
var _cerradas: Array[Transform3D] = []
## Las hojas son partes del modelo: cada una lleva en sus extras `mueve`, `eje` y `hasta`.
var _del_modelo := false
var _giro: Tween
var _cuerpo: StaticBody3D
var _forma: CollisionShape3D
var _quiere_cuerpo := false


func _init() -> void:
	accion = "Abrir"


func _preparar() -> void:
	for h: Node3D in [hoja, hoja_2]:
		if h:
			_hojas.append(h)
			_cerradas.append(h.transform)
	if _hojas.is_empty():
		_buscar_partes()
	set_process(false)
	if bloquea:
		_hacer_cuerpo.call_deferred()


func _buscar_partes() -> void:
	var faltan := Array(partes)
	for n: Node3D in get_parent().find_children("*", "Node3D", true, false):
		var e: Variant = n.get_meta("extras") if n.has_meta("extras") else null
		if not e is Dictionary or not e.has("mueve") or not (partes.is_empty() or String(n.name) in partes):
			continue
		_del_modelo = true
		_hojas.append(n)
		_cerradas.append(n.transform)
		faltan.erase(String(n.name))
	if not faltan.is_empty():
		push_warning("Cosa: %s no encuentra las partes %s" % [get_path(), ", ".join(PackedStringArray(faltan))])


func _al_salir() -> void:
	if _giro:
		_giro.kill()


func abierto() -> bool:
	return _abierto


func _nombre(i: int) -> String:
	if i == 0:
		return accion_cerrar if _abierto else accion
	return accion2


func _requiere(i: int) -> PackedStringArray:
	if i == 0 and llave != "" and not _abierto and not estado("desbloqueado", false):
		return requiere + PackedStringArray(["lleva:" + llave])
	return super._requiere(i)


func _lineas_si_no(i: int) -> PackedStringArray:
	if i == 0 and lineas_si_no.is_empty() and llave != "" and not Memoria.cumple("lleva:" + llave):
		return PackedStringArray(["Está cerrado con llave."])
	return super._lineas_si_no(i)


func _hacer(i: int) -> void:
	if i != 0:
		return
	_abierto = not _abierto
	guardar_estado("abierto", _abierto)
	if _abierto and llave != "":
		guardar_estado("desbloqueado", true)
		if gastar_llave:
			Memoria.soltar(llave)
	_animar(1.0 if _abierto else 0.0)


func _restaurar() -> void:
	_abierto = estado("abierto", abierto_al_inicio)
	if _giro:
		_giro.kill()
	_poner(1.0 if _abierto else 0.0)
	_poner_cuerpo()


## Va de como está ahora a abierta (1) o cerrada (0), a ritmo constante.
func _animar(destino: float) -> void:
	if _giro:
		_giro.kill()
	if _abierto:
		_quiere_cuerpo = false
		_poner_cuerpo()
	var duracion := tiempo * absf(destino - _t)
	if duracion <= 0.0 or not is_inside_tree():
		_poner(destino)
		_poner_cuerpo()
		return
	_giro = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_giro.tween_method(_poner, _t, destino, duracion)
	_giro.finished.connect(_poner_cuerpo)


## 0 cerrada, 1 abierta del todo.
func _poner(t: float) -> void:
	_t = t
	for k in _hojas.size():
		var c := _cerradas[k]
		if _del_modelo:
			var e: Dictionary = _hojas[k].get_meta("extras")
			var eje_suyo := Vector3(e.eje[0], e.eje[1], e.eje[2])
			if e.mueve == "giro":
				_hojas[k].transform = Transform3D(c.basis * Basis(eje_suyo.normalized(), deg_to_rad(e.hasta) * t), c.origin)
			else:
				_hojas[k].transform = Transform3D(c.basis, c.origin + eje_suyo * float(e.hasta) * t)
			continue
		var signo := -1.0 if k == 1 else 1.0
		if modo == Modo.GIRA:
			var e := eje.normalized() if eje.length() > 0.001 else Vector3.UP
			_hojas[k].transform = Transform3D(c.basis * Basis(e, deg_to_rad(angulo) * t * signo), c.origin)
		else:
			_hojas[k].transform = Transform3D(c.basis, c.origin + c.basis * desplazamiento * (t * signo))


# --- Cuerpo que corta el paso ---

func _hacer_cuerpo() -> void:
	var padre := get_parent()
	var caja := AABB()
	var primera := true
	for k in _hojas.size():
		var h := _hojas[k]
		# Con la hoja cerrada, medida en el espacio del padre del mueble.
		var a_padre: Transform3D = padre.global_transform.affine_inverse() * (h.get_parent() as Node3D).global_transform * _cerradas[k]
		for m: MeshInstance3D in h.find_children("*", "MeshInstance3D", true, false) + ([h] if h is MeshInstance3D else []):
			var a: AABB = a_padre * (h.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			caja = a if primera else caja.merge(a)
			primera = false
	if primera:
		return
	var forma := BoxShape3D.new()
	forma.size = Vector3(maxf(0.3, caja.size.x), maxf(0.3, caja.size.y), maxf(0.3, caja.size.z))
	_forma = CollisionShape3D.new()
	_forma.shape = forma
	_forma.position = caja.get_center()
	_cuerpo = StaticBody3D.new()
	_cuerpo.name = "CuerpoCerrado"
	_cuerpo.add_child(_forma)
	padre.add_child(_cuerpo)
	_quiere_cuerpo = not _abierto
	_poner_cuerpo()


## Quita el cuerpo con la puerta abierta o a medias; lo pone al cerrar del todo, si no hay nadie en medio.
func _poner_cuerpo() -> void:
	if _forma == null:
		return
	if _abierto:
		_quiere_cuerpo = false
	elif _t <= 0.0:
		_quiere_cuerpo = true
	if _quiere_cuerpo and _hay_alguien():
		set_process(true) # se espera a que salga
		return
	_forma.set_deferred("disabled", not _quiere_cuerpo)
	set_process(false)


func _process(_delta: float) -> void:
	_poner_cuerpo()


func _hay_alguien() -> bool:
	for n in Vista.grupo(self, "destacado"):
		if n is CharacterBody3D:
			var l: Vector3 = _cuerpo.to_local(n.global_position)
			var m := (_forma.shape as BoxShape3D).size / 2.0 + Vector3(0.45, 0.0, 0.45)
			var c := _forma.position
			if absf(l.x - c.x) < m.x and absf(l.z - c.z) < m.z and absf(l.y - c.y) < m.y + 1.0:
				return true
	return false
