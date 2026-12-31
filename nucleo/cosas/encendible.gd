class_name Encendible
extends Investigable
## Una luz que se enciende y se apaga, y con ella las piezas de «brillo» del modelo (las del material llamado
## `brillo`, que emiten su color). Se cuelga del mueble o la lámpara. Estado en la memoria: `encendido`.
##
## Si no se indica nada, usa todas las luces y todas las piezas de brillo que cuelguen del padre.
## Ojo: el halo solo se pinta para ocho luces a la vez en toda la escena, y las luces apagadas no cuentan.

@export var accion_apagar := "Apagar"
@export var encendido_al_inicio := false
@export_group("Qué enciende")
@export var luces: Array[Light3D] = []
@export var piezas: Array[MeshInstance3D] = []

var _encendido := false


func _init() -> void:
	accion = "Encender"


func encendido() -> bool:
	return _encendido


func _nombre(i: int) -> String:
	if i == 0:
		return accion_apagar if _encendido else accion
	return accion2


func _hacer(i: int) -> void:
	if i != 0:
		return
	_encendido = not _encendido
	guardar_estado("encendido", _encendido)
	_aplicar()


func _restaurar() -> void:
	_encendido = estado("encendido", encendido_al_inicio)
	_aplicar()


func _aplicar() -> void:
	var pintor := Pintor.de(self)
	for l in _luces():
		l.visible = _encendido
	for m in _piezas():
		if pintor:
			pintor.brillo(m, _encendido)


func _luces() -> Array[Light3D]:
	if not luces.is_empty() or not piezas.is_empty():
		return luces
	var r: Array[Light3D] = []
	for n in get_parent().find_children("*", "Light3D", true, false):
		r.append(n)
	return r


func _piezas() -> Array[MeshInstance3D]:
	if not luces.is_empty() or not piezas.is_empty():
		return piezas
	var r: Array[MeshInstance3D] = []
	for m: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.mesh.get_surface_count() > 0 and m.mesh.surface_get_material(0) and m.mesh.surface_get_material(0).resource_name == "brillo":
			r.append(m)
	return r
