@tool
class_name Npc
extends Node3D
## Un personaje de `personajes/` puesto en una escena para hablar con él. Se ve también en el editor, sin
## guardar el modelo dentro de la escena. En el juego anima `quieto`, hace los gestos de la conversación,
## se gira hacia quien le habla y vuelve, tiene cuerpo (no se le atraviesa) y lleva dentro un `Investigable`
## con la acción «Hablar»: el Interactor pone el botón y `Conversacion` hace el resto. Si falta una
## `Conversacion` en la escena, la crea.
##
## Si tiene un `asiento`, empieza sentado en él y sigue sentado al hablarle: no se gira hacia quien habla, y los gestos
## son los de la parte de arriba. Un asiento ocupado por él no se ofrece a nadie más.
##
## Habla con `personajes/<personaje>/dialogos/<dialogo>.json` (vacío: el primero). Si no tiene diálogos
## pero sí `frases.json`, dice una frase por vez, por orden. Si no tiene nada, no sale el botón.

## El id de la carpeta de `personajes/`.
@export var personaje := "":
	set(v):
		personaje = v
		if is_node_ready():
			_montar()
## El archivo de `dialogos/`, sin `.json`. Vacío: el primero.
@export var dialogo := ""
## Condiciones para que esté en la escena. Se miran al empezar y cada vez que cambia la Memoria; si se
## dejan de cumplir en plena conversación, se va cuando acaba.
@export var si := PackedStringArray():
	set(v):
		si = v
		if is_node_ready():
			_revisar_presencia()

## Un `Asiento` de la escena en el que empieza sentado. Vacío: de pie. Se pone en su sitio y mirando hacia donde mira el asiento.
@export var asiento: Asiento

## El modelo, hijo suyo (sin dueño: no se guarda en la escena).
var modelo: Node3D
var investigable: Investigable

var _anima: AnimationPlayer
var _pintor: Pintor
var _giro := 0.0
var _hablando := false
var _pendiente := false
var _frase := 0
var _conversacion: Conversacion
var _forma: CollisionShape3D
var _sentado := false
var _esqueleto: Skeleton3D


func _ready() -> void:
	_montar()
	if Engine.is_editor_hint():
		return
	# Se pega al suelo del terreno, como el personaje. En una casa no: su altura dice en qué piso está.
	var terreno := Vista.primero(self, "terreno") as Terreno
	if terreno and terreno.mapa and not _en_casa():
		global_position.y = terreno.mapa.altura(global_position.x, global_position.z) + 0.05
	_sentar()
	Memoria.avisos.cambiado.connect(_cambio_memoria)
	Memoria.avisos.cargada.connect(_revisar_presencia)
	_revisar_presencia()


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	if Memoria.avisos.cambiado.is_connected(_cambio_memoria):
		Memoria.avisos.cambiado.disconnect(_cambio_memoria)
	if Memoria.avisos.cargada.is_connected(_revisar_presencia):
		Memoria.avisos.cargada.disconnect(_revisar_presencia)
	if _hablando and is_instance_valid(_conversacion):
		_conversacion.terminar() # se va con la conversación a medias: que no se quede nadie bloqueado
	if _sentado and is_instance_valid(asiento):
		asiento.desocupar(self)


func _en_casa() -> bool:
	var n := get_parent()
	while n:
		if n is Interior:
			return true
		n = n.get_parent()
	return false


# ---------- Montaje ----------

func _montar() -> void:
	# Solo lo que monta él: lo que se le cuelgue en el editor (un farol, una marca) se queda.
	for h in get_children():
		if h.has_meta("npc"):
			remove_child(h)
			h.queue_free()
	modelo = null
	investigable = null
	_anima = null
	_forma = null
	_pintor = null
	if personaje == "":
		return
	# La ruta a mano: `Personaje` no es @tool y en el editor no corre.
	var ruta := "res://personajes/%s/modelo.glb" % personaje
	if not ResourceLoader.exists(ruta):
		push_warning("Npc: no hay modelo para «%s» (%s)" % [personaje, ruta])
		return
	modelo = (load(ruta) as PackedScene).instantiate() as Node3D
	modelo.name = "Modelo"
	modelo.set_meta("npc", true)
	add_child(modelo) # sin `owner`: el editor lo enseña pero no lo guarda
	_anima = modelo.find_child("AnimationPlayer", true, false)
	if _anima and _anima.has_animation("quieto"):
		_anima.play("quieto")
		_anima.advance(0.0)
	if Engine.is_editor_hint():
		return
	if _anima:
		_anima.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		# Lo que una animación no mueve vuelve a su sitio: sin esto quedarían restos del gesto anterior.
		_anima.deterministic = true
		_anima.animation_finished.connect(_acabo_gesto)
	add_to_group("destacado")
	var caja := _caja()
	var alto := maxf(caja.end.y, 1.0)
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Cuerpo"
	cuerpo.set_meta("npc", true)
	_forma = CollisionShape3D.new()
	var cilindro := CylinderShape3D.new()
	cilindro.radius = 0.3
	cilindro.height = alto
	_forma.shape = cilindro
	_forma.position = Vector3(0, alto / 2.0, 0)
	cuerpo.add_child(_forma)
	add_child(cuerpo)
	investigable = Investigable.new()
	investigable.name = "Investigable"
	investigable.set_meta("npc", true)
	investigable.accion = "Hablar"
	investigable.altura = alto + 0.25
	investigable.usado.connect(_al_usar)
	add_child(investigable)
	_tiene_algo_que_decir()


func _caja() -> AABB:
	var total := AABB()
	var primera := true
	for m: MeshInstance3D in modelo.find_children("*", "MeshInstance3D", true, false):
		var a := modelo.transform * m.transform * m.get_aabb()
		total = a if primera else total.merge(a)
		primera = false
	return total


## Sin diálogos ni frases no hay nada que hablar: no se ofrece el botón.
func _tiene_algo_que_decir() -> bool:
	var hay := not Dialogo.lista(personaje).is_empty()
	if not hay:
		var p := Personaje.leer(personaje)
		hay = p != null and not p.frases().is_empty()
	if investigable:
		investigable.visible = hay
	return hay


## Se sienta en su asiento, sin animación de entrada: ya estaba sentado.
func _sentar() -> void:
	if asiento == null or not is_instance_valid(asiento) or _anima == null or not _anima.has_animation("sentado") or _sentado:
		return
	if not asiento.ocupar(self):
		push_warning("Npc %s: el asiento «%s» ya está ocupado" % [name, asiento.name])
		return
	_sentado = true
	global_position = asiento.punto_de_pie()
	global_rotation.y = asiento.rumbo_global()
	modelo.rotation.y = 0.0
	_giro = 0.0
	_esqueleto = modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	_anima.play("sentado")
	# Su cuerpo está en el asiento, no delante.
	if _forma:
		_forma.position -= Vector3(0, 0, Caminante.ATRAS).rotated(Vector3.UP, modelo.rotation.y)
	_ajustar()


func esta_sentado() -> bool:
	return _sentado


## Sentado en un asiento más alto o más bajo que el de referencia, las piernas se rehacen.
func _ajustar() -> void:
	if _sentado and _esqueleto and is_instance_valid(asiento):
		Marcha.mover_cadera(_esqueleto, asiento.altura_asiento - Caminante.ASIENTO)


# ---------- Presencia ----------

func _cambio_memoria(_clave: String, _valor: Variant) -> void:
	_revisar_presencia()


func _revisar_presencia() -> void:
	if Engine.is_editor_hint():
		return
	if _hablando:
		_pendiente = true
		return
	_pendiente = false
	var esta := Memoria.cumple_todas(si)
	Vista.ocultar(self, "si", not esta)
	if _forma:
		_forma.set_deferred("disabled", not esta)


# ---------- Hablar ----------

func _al_usar() -> void:
	if _hablando:
		return
	_conversacion = Vista.primero(self, "conversacion") as Conversacion
	if _conversacion == null:
		_conversacion = Conversacion.new()
		_conversacion.name = "Conversacion"
		var vineta := Vista.primero(self, "vineta")
		(vineta.get_parent() if vineta else get_tree().current_scene).add_child(_conversacion)
	var d := Dialogo.cargar(personaje, dialogo)
	if d == null and dialogo != "":
		push_warning("Npc %s: no existe el diálogo «%s»" % [name, dialogo])
	if d != null:
		_hablando = true
		if _conversacion.hablar(self, d):
			return
		_hablando = false
	var p := Personaje.leer(personaje)
	var frase := _una_frase(p.frases() if p else PackedStringArray())
	if frase != null:
		_hablando = true
		if not _conversacion.hablar(self, frase):
			_hablando = false


## Una frase de `frases.json`, la siguiente de la lista, como diálogo de un solo nodo. Nulo si no hay.
func _una_frase(frases: PackedStringArray) -> Dialogo:
	if frases.is_empty():
		return null
	var texto := frases[_frase % frases.size()]
	_frase += 1
	var m := RegEx.create_from_string("^\\[([a-z0-9-]+)\\]\\s*").search(texto)
	return Dialogo.de_lineas(personaje, [{"texto": texto.substr(m.get_end()) if m else texto, "animo": m.get_string(1) if m else ""}])


## Lo llama `Conversacion` al empezar: se gira hacia quien habla.
func mirar_a(punto: Vector3) -> void:
	_hablando = true
	if _sentado:
		return # sentado no se gira: se queda en su asiento
	var hacia := punto - global_position
	if Vector2(hacia.x, hacia.z).length() > 0.05:
		_giro = wrapf(atan2(hacia.x, hacia.z) - global_transform.basis.get_euler().y, -PI, PI)


## Lo llama `Conversacion` al acabar: vuelve a su postura y a `quieto`, y revisa si tiene que irse.
func dejar_de_hablar() -> void:
	_hablando = false
	_giro = 0.0
	gesto("")
	if _pendiente:
		_revisar_presencia()


# ---------- Gestos ----------

## Los gestos que sabe hacer este modelo, además de estar quieto, caminar y correr.
func gestos() -> Array[String]:
	var lista: Array[String] = []
	if _anima:
		for a in _anima.get_animation_list():
			if a not in ["quieto", "caminar", "correr", "RESET", "sentarse", "sentado", "levantarse"] and not a.begins_with("sentado-"):
				lista.append(a)
	return lista


## Hace un gesto. Los de una vez vuelven solos a `quieto`; los demás siguen hasta otro gesto o hasta `""`.
func gesto(nombre: String) -> void:
	if not _anima:
		return
	var base := "sentado" if _sentado else "quieto"
	var a := base
	if nombre != "":
		var propio := ("sentado-" + nombre) if _sentado else nombre
		a = propio if _anima.has_animation(propio) else base
	if _anima.current_animation != a and _anima.has_animation(a):
		_anima.play(a, 0.2)


## Cómo está ahora: el nombre de la animación que suena.
func animacion() -> String:
	return _anima.current_animation if _anima else ""


func _acabo_gesto(_nombre: StringName) -> void:
	var base := "sentado" if _sentado else "quieto"
	if _anima and _anima.has_animation(base):
		_anima.play(base, 0.25)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not modelo:
		return
	if modelo and not is_equal_approx(modelo.rotation.y, _giro):
		modelo.rotation.y = lerp_angle(modelo.rotation.y, _giro, 1.0 - exp(-10.0 * delta))
	if not _anima:
		return
	if not _pintor:
		_pintor = Pintor.de(self)
		if _pintor:
			_pintor.vestir(self)
	# Fluida, como la del Caminante: los `cuadros` del estilo son solo para el viento y el agua.
	_anima.advance(delta)
	_ajustar()
