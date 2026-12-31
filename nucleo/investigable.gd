class_name Investigable
extends Node3D
## Algo del mundo con lo que se puede interactuar. Se cuelga como hijo de la cosa (la cabina, un armario...).
## El Interactor enseña un botón cuando el personaje está cerca y mira hacia ella y, al usarlo, hace la acción
## (y abre la viñeta con las líneas, si las hay). Puede ofrecer dos acciones: la principal (F o A) y una segunda
## (R o X, o un clic en su botón). Los comportamientos de `nucleo/cosas/` (Abrible, Cogible...) extienden esta clase.
##
## Las condiciones y los efectos se escriben con el lenguaje de `Memoria`: `lleva:llave`, `sabe/algo`, `coger:llave`...

## Lo que dice el botón.
@export var accion := "Mirar"
## Una línea puede empezar por el ánimo con que se dice: «[asustado] Ha sonado.»
@export_multiline var lineas := PackedStringArray()
## Distancia máxima a la que se puede usar, en metros y en planta (x, z).
@export_range(0.5, 12.0, 0.1) var alcance := 2.6
## Altura del botón sobre este nodo, en metros.
@export_range(0.0, 8.0, 0.1) var altura := 2.0
## Hasta cuántos metros por encima de los pies del personaje se puede usar (algo de otro piso no).
@export_range(0.5, 6.0, 0.1) var alcance_alto := 1.8
## Nombre de esta cosa en la memoria (`cosa/<escena>/<id>/<que>`). Vacío: la ruta del nodo en la escena.
@export var id := ""
@export_group("Condiciones y efectos")
## La acción solo se ofrece si se cumplen todas.
@export var si := PackedStringArray()
## Se ofrece, pero si no se cumplen todas no se hace y se dicen `lineas_si_no`.
@export var requiere := PackedStringArray()
@export_multiline var lineas_si_no := PackedStringArray()
## Se aplican al hacer la acción.
@export var efectos := PackedStringArray()
@export_group("Segunda acción")
## Vacío: no hay segunda acción. Se hace con R, X del mando, o un clic en su botón.
@export var accion2 := ""
@export_multiline var lineas2 := PackedStringArray()
@export var si2 := PackedStringArray()
@export var requiere2 := PackedStringArray()
@export_multiline var lineas_si_no2 := PackedStringArray()
@export var efectos2 := PackedStringArray()

## Se emite al usar la acción principal. Otras mecánicas pueden engancharse aquí.
signal usado

## Quién tiene cada clave de memoria, para avisar si dos cosas comparten una. {prefijo: nodo}
static var _claves := {}

var _mi_prefijo := ""
var _avisado := false


func _ready() -> void:
	add_to_group("investigable")
	_preparar()
	Memoria.avisos.cargada.connect(_restaurar)
	_restaurar()
	# Una vez montada la escena entera: el Pintor ya ha vestido los modelos.
	_restaurar.call_deferred()


func _exit_tree() -> void:
	_al_salir()
	if _mi_prefijo != "" and _claves.get(_mi_prefijo) == self:
		_claves.erase(_mi_prefijo)
	_mi_prefijo = ""


# --- Acciones ---

## Las acciones que se ofrecen ahora, como números (0 principal, 1 segunda). La primera es la de F.
func ofrecidas() -> Array[int]:
	var r: Array[int] = []
	for i in 2:
		if _nombre(i) != "" and Memoria.cumple_todas(_si(i)):
			r.append(i)
	return r


## Lo que dice el botón de la acción `i`.
func texto(i: int) -> String:
	return _nombre(i)


## Hace la acción `i` y devuelve las líneas que hay que decir (a veces ninguna).
func usar_accion(i: int) -> PackedStringArray:
	if not Memoria.cumple_todas(_requiere(i)):
		return _lineas_si_no(i)
	Memoria.aplicar_todos(_efectos(i))
	_hacer(i)
	if i == 0:
		usado.emit()
	return _lineas(i)


## Los comportamientos cambian lo que dicen y hacen estas funciones.
func _nombre(i: int) -> String:
	return accion if i == 0 else accion2


func _si(i: int) -> PackedStringArray:
	return si if i == 0 else si2


func _requiere(i: int) -> PackedStringArray:
	return requiere if i == 0 else requiere2


func _lineas_si_no(i: int) -> PackedStringArray:
	return lineas_si_no if i == 0 else lineas_si_no2


func _efectos(i: int) -> PackedStringArray:
	return efectos if i == 0 else efectos2


func _lineas(i: int) -> PackedStringArray:
	return lineas if i == 0 else lineas2


## Lo propio de cada comportamiento al hacer la acción `i`.
func _hacer(_i: int) -> void:
	pass


# --- Estado en la memoria ---

## Los comportamientos montan aquí lo suyo (en lugar de `_ready`) y limpian en `_al_salir`.
func _preparar() -> void:
	pass


func _al_salir() -> void:
	pass


## Pone la cosa como dice la memoria, sin animar. Se llama al entrar en la escena y al cargar una partida.
func _restaurar() -> void:
	pass


## `cosa/<escena>/<id>/<que>`. Avisa si otra cosa de la misma escena tiene el mismo nombre.
func clave(que: String) -> String:
	if _mi_prefijo == "":
		_mi_prefijo = _prefijo()
		var otro: Variant = _claves.get(_mi_prefijo)
		if is_instance_valid(otro) and otro != self and (otro as Node).is_inside_tree() and not _avisado:
			_avisado = true
			push_warning("Cosa: %s y %s comparten la clave «%s»; ponles un `id` distinto" % [(otro as Node).get_path(), get_path(), _mi_prefijo])
		_claves[_mi_prefijo] = self
	return "%s/%s" % [_mi_prefijo, que]


func estado(que: String, defecto: Variant) -> Variant:
	return Memoria.leer(clave(que), defecto)


func guardar_estado(que: String, valor: Variant) -> void:
	Memoria.poner(clave(que), valor)


func _prefijo() -> String:
	var raiz: Node = self
	while raiz.get_parent() != null and not raiz.get_parent() is Viewport:
		raiz = raiz.get_parent()
	var escena := raiz.scene_file_path.get_file().get_basename() if raiz.scene_file_path != "" else String(raiz.name)
	var nombre := id if id != "" else String(raiz.get_path_to(self))
	return ("cosa/%s/%s" % [escena, nombre]).replace(" ", "_")
