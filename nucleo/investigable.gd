class_name Investigable
extends Node3D
## Algo del mundo que se puede mirar. Se cuelga como hijo de la cosa (la cabina, por ejemplo).
## El Interactor enseña un botón cuando el personaje está cerca y, al usarlo, abre la viñeta con las líneas.

## Lo que dice el botón.
@export var accion := "Mirar"
## Una línea puede empezar por el ánimo con que se dice: «[asustado] Ha sonado.»
@export_multiline var lineas := PackedStringArray()
## Distancia máxima a la que se puede usar, en metros y en planta (x, z).
@export_range(0.5, 12.0, 0.1) var alcance := 2.6
## Altura del botón sobre este nodo, en metros.
@export_range(0.0, 8.0, 0.1) var altura := 2.0

## Se emite al usarlo. Otras mecánicas pueden engancharse aquí.
signal usado


func _ready() -> void:
	add_to_group("investigable")
	
	
