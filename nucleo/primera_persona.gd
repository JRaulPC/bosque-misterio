class_name PrimeraPersona
extends Node
## Modo primera persona que se activa y se desactiva con el juego en marcha. Basta un nodo en la escena.
##
## P o pulsar el stick derecho del mando entra y sale. Ratón (capturado) o stick derecho para mirar; el personaje
## anda respecto a la vista (Caminante ya usa `Pintor.derecha`) y gira con ella. Los ojos van a la altura de la cabeza.
##
## Cede el mando a la cámara con `Pintor.tomar`: si ya manda otra cosa (una cutscene), no entra.
## Si durante primera persona algo necesita el mando, le basta con llamar a `salir()`: es inmediato, devuelve
## el ratón, el modelo y el mando de la cámara en ese mismo cuadro, y a partir de ahí `Pintor.tomar` funciona.
## Al salir del árbol o al cambiar de personaje (Caminante.cambiar_modelo) tampoco queda nada a medias.
## La Viñeta copia el modelo desde su escena de origen, así que el busto se ve igual; solo un modelo sin
## `scene_file_path` se copiaría ya escondido.

## Entra o sale (ya sea por una tecla o por código). Con `dentro` verdadero, avisa de que cambió la cámara.
signal cambiada(dentro: bool)

## Falso: no se puede entrar, y si se estaba dentro se sale.
@export var activable := true:
	set(v):
		activable = v
		if not v and _dentro:
			salir()
## Quien se maneja. Si no se pone, el que sigue el Pintor.
@export var caminante: Caminante
## Campo de visión vertical, en grados.
@export_range(30.0, 120.0, 1.0) var campo := 65.0
## Grados de giro por píxel de ratón.
@export_range(0.01, 1.0, 0.01) var sensibilidad := 0.12
## Grados por segundo con el stick derecho al máximo.
@export_range(30.0, 400.0, 5.0) var sensibilidad_mando := 150.0
@export var invertir_y := false
@export_group("Cabeceo")
## Grados que se puede mirar hacia abajo (negativo) y hacia arriba.
@export_range(-89.0, 0.0, 1.0) var cabeceo_min := -80.0
@export_range(0.0, 89.0, 1.0) var cabeceo_max := 80.0
@export_group("Ojos")
## Cuánto sube y baja la vista al caminar. 0 lo quita.
@export_range(0.0, 3.0, 0.05) var balanceo := 1.0
## Cuánto se adelantan los ojos del centro del cuerpo, en metros.
@export_range(0.0, 0.5, 0.01) var adelanto := 0.1
@export_group("Ratón")
## Falso: no se captura nunca el ratón (para pruebas); el movimiento relativo se sigue leyendo.
@export var capturar_raton := true

const BALANCEO_ALTO := 0.022
const BALANCEO_LADO := 0.012
## Cuántas zancadas por segundo a paso normal.
const ZANCADAS := 1.0
## Dónde queda el ojo entre la base y el techo de la cabeza.
const OJO_EN_CABEZA := 0.55
const DESVANECER := 0.22

var _dentro := false
var _pintor: Pintor
var _yaw := 0.0
var _cabeceo := 0.0
var _altura := 1.6
var _posicion := Vector3.ZERO
var _fase := 0.0
var _vigor := 0.0
var _modelo: Node3D
var _sombras: Dictionary = {}
var _modo_antes := Input.MOUSE_MODE_VISIBLE
var _quiere_raton := false
var _por_vineta := false
var _vineta: Node
var _velo: ColorRect
var _capa: CanvasLayer
var _tween: Tween
var _campo_extra := 0.0


func _ready() -> void:
	# Antes que el Pintor: la vista que se dibuja es la de este cuadro.
	process_priority = -10
	_capa = CanvasLayer.new()
	_capa.layer = 8
	_velo = ColorRect.new()
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.color = Color.BLACK
	_velo.modulate.a = 0.0
	_capa.add_child(_velo)
	add_child(_capa)


func _exit_tree() -> void:
	if _dentro:
		_cerrar()
	elif _tween:
		_tween.kill()


func dentro() -> bool:
	return _dentro


## Pasa a primera persona. Falso si no es activable, ya está dentro, no hay personaje o manda otro.
func entrar() -> bool:
	if _dentro or not activable or not is_inside_tree():
		return false
	_pintor = Pintor.de(self)
	var quien := caminante if caminante else (_pintor.seguir as Caminante if _pintor else null)
	if not quien or not _pintor or not _pintor.tomar(self):
		return false
	caminante = quien
	_dentro = true
	_yaw = caminante.modelo.global_rotation.y + PI
	_cabeceo = 0.0
	_fase = 0.0
	_vigor = 0.0
	_medir_ojos()
	_posicion = _ojo_objetivo()
	_poner_vista(0.0)
	_pintor.perspectiva = true
	_esconder()
	_quiere_raton = true
	_por_vineta = false
	_ajustar_raton()
	# Un acercamiento: el campo arranca más abierto y se cierra mientras aclara.
	_campo_extra = 14.0
	_velo.modulate.a = 1.0
	_fundir(0.0, 0.3)
	cambiada.emit(true)
	return true


## Vuelve a la vista de siempre. Inmediato: el mando de la cámara queda libre al volver.
func salir() -> void:
	if not _dentro:
		return
	_cerrar()
	_velo.modulate.a = 1.0
	_fundir(0.0, 0.25)
	cambiada.emit(false)


func _cerrar() -> void:
	_dentro = false
	_quiere_raton = false
	_ajustar_raton()
	_mostrar()
	if is_instance_valid(_pintor):
		_pintor.soltar(self)
	_modelo = null


func _unhandled_input(evento: InputEvent) -> void:
	var tecla: bool = evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_P
	var pad: bool = evento is InputEventJoypadButton and evento.pressed and evento.button_index == JOY_BUTTON_RIGHT_STICK
	if tecla or pad:
		get_viewport().set_input_as_handled()
		_alternar()
	elif _dentro and evento is InputEventMouseButton and evento.pressed and not _quiere_raton:
		# Un clic recupera el ratón.
		_quiere_raton = true
		_por_vineta = false
		_ajustar_raton()


func _input(evento: InputEvent) -> void:
	if _dentro and evento is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or not capturar_raton):
		var d: Vector2 = evento.relative
		_girar(-d.x * sensibilidad, -d.y * sensibilidad * (-1.0 if invertir_y else 1.0))


## Con la tecla, la entrada y la salida se funden: se oscurece, se cambia de vista y se aclara.
func _alternar() -> void:
	if _tween:
		_tween.kill()
	if _dentro:
		_fundir(1.0, 0.12, salir)
	elif activable and _pintor_libre():
		_fundir(1.0, 0.12, _entrar_o_aclarar)


## Al acabar de oscurecer, otro puede haberse llevado la cámara (una cutscene): si no se entra, el velo se retira.
func _entrar_o_aclarar() -> void:
	if not entrar():
		_fundir(0.0, 0.2)


func _pintor_libre() -> bool:
	var p := Pintor.de(self)
	return p != null and (p.mando_de == null or not is_instance_valid(p.mando_de)) and (caminante != null or p.seguir is Caminante)


## Lleva el velo a esa opacidad. `luego` se llama al llegar.
func _fundir(alfa: float, tiempo: float, luego := Callable()) -> void:
	if _tween:
		_tween.kill()
	_velo.color = _color_velo()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_velo, "modulate:a", alfa, tiempo)
	if luego.is_valid():
		_tween.tween_callback(luego.call_deferred)


func _color_velo() -> Color:
	var c := Color(_pintor.estilo.get("nieblaColor", "#000000")) if _pintor else Color.BLACK
	return c.darkened(0.4)


func _girar(grados_yaw: float, grados_cabeceo: float) -> void:
	_yaw = wrapf(_yaw + deg_to_rad(grados_yaw), -PI, PI)
	_cabeceo = clampf(_cabeceo + deg_to_rad(grados_cabeceo), deg_to_rad(cabeceo_min), deg_to_rad(cabeceo_max))


func _process(delta: float) -> void:
	if not _dentro:
		return
	# Si otro se llevó el mando o desapareció el personaje, no queda nada que sostener.
	if not is_instance_valid(_pintor) or _pintor.mando_de != self or not is_instance_valid(caminante):
		_cerrar()
		cambiada.emit(false)
		return
	_seguir_modelo()
	_actualizar_raton()
	_mirar_con_mando(delta)
	var aqui := _ojo_objetivo()
	_posicion = _posicion.lerp(aqui, 1.0 - exp(-35.0 * delta))
	_balancear(delta)
	_campo_extra = move_toward(_campo_extra, 0.0, delta * 40.0)
	_poner_vista(_fase)
	caminante.modelo.rotation.y = wrapf(_yaw + PI, -PI, PI)


## Si cambiaron el modelo (Probador, `cambiar_modelo`), esconde el nuevo y olvida el viejo, ya liberado.
func _seguir_modelo() -> void:
	if caminante.modelo == _modelo:
		return
	_modelo = null
	_sombras.clear()
	_medir_ojos()
	_esconder()


func _mirar_con_mando(delta: float) -> void:
	var x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	var y := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	var v := Vector2(x, y)
	if v.length() < 0.15:
		return
	# Fuera de la zona muerta, el giro crece poco a poco desde cero.
	v = v.normalized() * inverse_lerp(0.15, 1.0, minf(v.length(), 1.0))
	v *= v.length()
	_girar(-v.x * sensibilidad_mando * delta, -v.y * sensibilidad_mando * delta * (-1.0 if invertir_y else 1.0))


func _balancear(delta: float) -> void:
	var rapidez := Vector2(caminante.velocity.x, caminante.velocity.z).length() / maxf(caminante.paso, 0.01)
	_vigor = lerpf(_vigor, clampf(rapidez, 0.0, 1.8) if balanceo > 0.0 else 0.0, 1.0 - exp(-8.0 * delta))
	if rapidez > 0.05:
		_fase = fmod(_fase + TAU * ZANCADAS * rapidez * delta, TAU * 100.0)


func _ojo_objetivo() -> Vector3:
	var adelante := Vector3(-sin(_yaw), 0, -cos(_yaw))
	return caminante.global_position + Vector3.UP * _altura + adelante * adelanto


func _poner_vista(fase: float) -> void:
	var base := Basis.from_euler(Vector3(_cabeceo, _yaw, 0.0))
	var sube := -cos(fase * 2.0) * BALANCEO_ALTO * _vigor * balanceo
	var lado := sin(fase) * BALANCEO_LADO * _vigor * balanceo
	_pintor.ojo = Transform3D(base, _posicion + Vector3.UP * sube + base.x * lado)
	_pintor.campo = campo + _campo_extra


## La altura de los ojos sale de la cabeza del modelo: hueso "cabeza" en su pose de reposo, y el techo de la caja.
func _medir_ojos() -> void:
	var modelo := caminante.modelo
	var suelo := caminante.global_position.y
	var techo := suelo + 1.6
	var cabezas := modelo.find_children("*", "MeshInstance3D", true, false)
	var caja := AABB()
	var primera := true
	for m: MeshInstance3D in cabezas:
		var a := modelo.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
		caja = a if primera else caja.merge(a)
		primera = false
	if not primera:
		techo = suelo + modelo.global_basis.get_scale().y * caja.end.y
	var base := techo - 0.25
	var esqueletos := modelo.find_children("*", "Skeleton3D", true, false)
	if not esqueletos.is_empty():
		var esq: Skeleton3D = esqueletos.front()
		var hueso := esq.find_bone("cabeza")
		if hueso >= 0:
			base = (esq.global_transform * esq.get_bone_global_rest(hueso).origin).y
	_altura = base + (techo - base) * OJO_EN_CABEZA - suelo


# ---------- Modelo ----------

## Esconde el modelo y deja su sombra. Guarda lo que tenía cada malla para devolverlo tal cual.
func _esconder() -> void:
	_modelo = caminante.modelo
	_sombras.clear()
	for g: GeometryInstance3D in _modelo.find_children("*", "GeometryInstance3D", true, false):
		_sombras[g] = g.cast_shadow
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _mostrar() -> void:
	for g: GeometryInstance3D in _sombras:
		if is_instance_valid(g):
			g.cast_shadow = _sombras[g]
	_sombras.clear()


# ---------- Ratón ----------

## Suelta el ratón con la ventana sin foco o la viñeta abierta; lo recupera al volver o al cerrarla.
func _actualizar_raton() -> void:
	if not _vineta or not is_instance_valid(_vineta):
		_vineta = Vista.primero(self, "vineta")
	var abierta: bool = _vineta != null and _vineta.call("abierta")
	# Una carta a pantalla grande también necesita el ratón suelto, para pasar las páginas.
	for lector in Vista.grupo(self, "lector"):
		abierta = abierta or lector.call("abierto")
	if abierta and _quiere_raton:
		_quiere_raton = false
		_por_vineta = true
	elif not abierta and _por_vineta:
		_quiere_raton = true
		_por_vineta = false
	_ajustar_raton()


func _ajustar_raton() -> void:
	var captura := _dentro and _quiere_raton and capturar_raton and get_window().has_focus()
	if captura and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_modo_antes = Input.mouse_mode if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_VISIBLE
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not captura and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = _modo_antes


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_WINDOW_FOCUS_OUT or que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dentro:
			_quiere_raton = false
			_por_vineta = false
		_ajustar_raton()
