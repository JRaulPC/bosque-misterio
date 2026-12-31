@tool
class_name Vista
extends RefCounted
## Búsquedas por grupo que no salen del viewport de quien pregunta.
##
## Una escena entera puede vivir dentro de un SubViewport con su propio mundo (un recuadro): sus
## terrenos, pintores y luces no son los de la escena principal, y al revés.


## Los nodos del grupo que están en el mismo viewport que `desde`.
static func grupo(desde: Node, nombre: StringName) -> Array[Node]:
	var lista: Array[Node] = []
	if not desde.is_inside_tree():
		return lista
	var vista := desde.get_viewport()
	for n in desde.get_tree().get_nodes_in_group(nombre):
		if n.get_viewport() == vista:
			lista.append(n)
	return lista


## El primero del grupo en el mismo viewport que `desde`, o null.
static func primero(desde: Node, nombre: StringName) -> Node:
	var lista := grupo(desde, nombre)
	return lista[0] if not lista.is_empty() else null


## Esconde o deja ver un nodo por un motivo. Solo se ve si nadie lo esconde: así lo que ya se ha cogido no
## reaparece al volver a su piso, ni alguien de otro piso al cambiar la memoria.
static func ocultar(nodo: Node3D, motivo: String, esconder: bool) -> void:
	var motivos: Dictionary = nodo.get_meta("ocultos") if nodo.has_meta("ocultos") else {}
	if esconder:
		motivos[motivo] = true
	else:
		motivos.erase(motivo)
	nodo.set_meta("ocultos", motivos)
	nodo.visible = motivos.is_empty()
