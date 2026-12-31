class_name Cogible
extends Investigable
## Algo que se coge: pasa a la bolsa de `Memoria`, desaparece y no vuelve a aparecer al recargar la escena.
## Se cuelga de la cosa. Estado en la memoria: `cogido`.

## El nombre con que se avisa en pantalla al cogerlo.
@export var nombre := "Algo"
## Cómo se llama en la bolsa (lo que miran `lleva:...` y las llaves). Vacío: sale del nombre («Llave oxidada» es `llave-oxidada`).
@export var cosa := ""
@export_range(1, 99) var cuantas := 1
## Lo que desaparece al cogerlo. Vacío: el padre de este nodo.
@export var objetivo: Node3D

## Las formas de choque que se apagaron al esconderlo, para devolverlas.
var _apagadas: Array[CollisionShape3D] = []


func _init() -> void:
	accion = "Coger"


func en_bolsa() -> String:
	return cosa if cosa != "" else nombre.strip_edges().to_lower().replace(" ", "-")


func _hacer(i: int) -> void:
	if i != 0:
		return
	Memoria.nombrar(en_bolsa(), nombre)
	Memoria.coger(en_bolsa(), cuantas)
	guardar_estado("cogido", true)
	_esconder(true)
	AvisoBolsa.mostrar(self, nombre if cuantas == 1 else "%s ×%d" % [nombre, cuantas])


func _restaurar() -> void:
	_esconder(estado("cogido", false))


func _esconder(ocultar: bool) -> void:
	var o: Node3D = objetivo if objetivo else get_parent() as Node3D
	if o == null:
		return
	Vista.ocultar(o, "cogido", ocultar)
	if ocultar:
		for f: CollisionShape3D in o.find_children("*", "CollisionShape3D", true, false):
			if not f.disabled:
				f.set_deferred("disabled", true)
				_apagadas.append(f)
	else:
		for f in _apagadas:
			if is_instance_valid(f):
				f.set_deferred("disabled", false)
		_apagadas.clear()
