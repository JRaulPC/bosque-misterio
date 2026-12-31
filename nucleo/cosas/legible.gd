class_name Legible
extends Investigable
## Una carta, un libro o un cuadro que se ve grande en pantalla, con varias páginas de texto o de imagen.
## No pausa el mundo, pero mientras se lee el personaje se queda quieto (`Caminante.bloqueado`; si otro ya lo
## tenía bloqueado, lo sigue teniendo al cerrar). Se suelta siempre al cerrar, también si la cosa desaparece.
## Estado en la memoria: `leido`.

## Se ve arriba de la página, en cursiva. Puede ir vacío.
@export var titulo := ""
## Una por página. Una página que empieza por `imagen:` es una imagen: `imagen:res://cartas/foto.png | pie opcional`.
@export_multiline var paginas := PackedStringArray()

var _lector: Lector
var _quieto: Caminante
var _estaba_bloqueado := false


func _init() -> void:
	accion = "Leer"


func leyendo() -> bool:
	return _lector != null and _lector.abierto()


func _hacer(i: int) -> void:
	if i != 0 or paginas.is_empty():
		return
	if _lector == null:
		_lector = Lector.new()
		_lector.cerrado.connect(_soltar)
		add_child(_lector)
	_quedarse_quieto()
	_lector.abrir(titulo, paginas)
	guardar_estado("leido", true)


func _al_salir() -> void:
	# Si la cosa desaparece (o la escena cambia) con la carta abierta, el personaje no se queda atascado.
	if _lector != null and _lector.abierto():
		_lector.cerrar()
	_soltar()


func _quedarse_quieto() -> void:
	if _quieto != null:
		return
	for n in Vista.grupo(self, "destacado"):
		if n is Caminante:
			_quieto = n
			_estaba_bloqueado = _quieto.bloqueado
			_quieto.bloqueado = true
			return


func _soltar() -> void:
	if _quieto != null and is_instance_valid(_quieto) and not _estaba_bloqueado:
		_quieto.bloqueado = false
	_quieto = null
