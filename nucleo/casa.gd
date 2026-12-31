@tool
class_name Casa
extends Node3D
## Una casa construida a partir de su tipo y su semilla, con texturas de píxel y su propio cuerpo.
##
## La textura de cada cara viaja en el alfa del color (material / 16) y la dibuja `mundo.gdshader`.
## La puerta mira a +z. Las ventanas encendidas van en una malla aparte, marcada como "brillo".

enum Tipo { PIEDRA, ENTRAMADO, TRONCOS, ENCALADA, TORRE, PAJA, GRANERO, HORREO }
enum Textura { LISA, SILLERIA, LADRILLO, TABLAS, TRONCOS, CAL, TEJA, PIZARRA, PAJA }

@export var tipo := Tipo.PIEDRA:
	set(v):
		tipo = v
		_rehacer()
@export var semilla := 1:
	set(v):
		semilla = v
		_rehacer()
## Si hay alguien: alguna ventana encendida.
@export var habitada := true:
	set(v):
		habitada = v
		_rehacer()
## Escena de su interior (`mundo/interiores/`). Vacío: la casa no se puede abrir; con una, la puerta ofrece «Entrar».
@export_file("*.tscn") var interior := "":
	set(v):
		interior = v
		_rehacer()
## Condición de `Memoria` para poder entrar, como `lleva:llave-vieja`. Vacío: la puerta está siempre abierta.
@export var llave := "":
	set(v):
		llave = v
		if is_inside_tree():
			_al_cambiar_memoria()
## Qué se dice si falta la llave.
@export var texto_cerrada := "Está cerrada con llave."

var _st: SurfaceTool
var _luz: SurfaceTool
var _hay_luz := false
var _cuerpo: StaticBody3D
var _azar := RandomNumberGenerator.new()
## Las medidas, puertas y ventanas del tipo actual: las mismas que usa el interior.
var plano: PlanoCasa


func _ready() -> void:
	add_to_group("casa")
	construir()


func _rehacer() -> void:
	if is_inside_tree():
		construir()


func construir() -> void:
	for h in get_children(true):
		if h.has_meta("casa"):
			remove_child(h)
			h.queue_free()
	_azar.seed = semilla
	plano = PlanoCasa.de(tipo, semilla, habitada)
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_luz = SurfaceTool.new()
	_luz.begin(Mesh.PRIMITIVE_TRIANGLES)
	_hay_luz = false
	_cuerpo = StaticBody3D.new()
	_cuerpo.set_meta("casa", true)
	match tipo:
		Tipo.PIEDRA: _piedra()
		Tipo.ENTRAMADO: _entramado()
		Tipo.TRONCOS: _troncos()
		Tipo.ENCALADA: _encalada()
		Tipo.TORRE: _torre()
		Tipo.PAJA: _paja()
		Tipo.GRANERO: _granero()
		Tipo.HORREO: _horreo()
	_malla(_st, "")
	if _hay_luz:
		_malla(_luz, "brillo")
	add_child(_cuerpo, false, Node.INTERNAL_MODE_BACK)
	if interior != "" and not Engine.is_editor_hint():
		_acceso()


## El botón de la puerta: «Entrar», o «Probar la puerta» mientras no se cumpla la condición de la llave.
func _acceso() -> void:
	var puerta: Dictionary = plano.puertas[0]
	var n := Investigable.new()
	n.set_meta("casa", true)
	n.alcance = 2.0
	n.altura = puerta.alto + 0.4
	n.position = puerta.pie + Vector3(0, 0, 0.9)
	n.usado.connect(_abrir.bind(n))
	add_child(n, false, Node.INTERNAL_MODE_BACK)
	_etiquetar(n)
	if not Memoria.avisos.cambiado.is_connected(_al_cambiar_memoria):
		Memoria.avisos.cambiado.connect(_al_cambiar_memoria)
		Memoria.avisos.cargada.connect(_al_cambiar_memoria)


func _al_cambiar_memoria(_clave := "", _valor: Variant = null) -> void:
	for h in get_children(true):
		if h is Investigable:
			_etiquetar(h)


func _etiquetar(n: Investigable) -> void:
	n.accion = "Entrar" if _abierta() else "Probar la puerta"


func _abierta() -> bool:
	return llave == "" or Memoria.cumple(llave)


## Al usar el botón: entra, o deja dicho (el Interactor lo enseña si hay líneas) que está cerrada.
func _abrir(n: Investigable) -> void:
	n.lineas = PackedStringArray()
	if not _abierta():
		n.lineas = PackedStringArray([texto_cerrada])
	elif not ResourceLoader.exists(interior):
		n.lineas = PackedStringArray(["Por dentro no se puede pasar todavía."])
	else:
		Viaje.entrar(self)


func _malla(st: SurfaceTool, nombre: String) -> void:
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.set_meta("casa", true)
	var mat := StandardMaterial3D.new()
	mat.resource_name = nombre
	mat.vertex_color_use_as_albedo = true
	m.mesh.surface_set_material(0, mat)
	add_child(m, false, Node.INTERNAL_MODE_BACK)


# --- Tipos

func _piedra() -> void:
	var sala: Dictionary = plano.estancias[0]
	var ala: Dictionary = plano.estancias[1]
	_zocalo_de(0)
	_cuerpo_de(0)
	_dos_aguas(_cm(sala.pie + Vector3(0, sala.tam.y, 0)), _cm2(Vector2(sala.tam.x, sala.tam.z)), sala.alto_techo, "#4d5466", Textura.PIZARRA, sala.muro, sala.textura, sala.de_frente)
	# Ala que sale hacia delante.
	_zocalo_de(1)
	_cuerpo_de(1)
	_dos_aguas(_cm(ala.pie + Vector3(0, ala.tam.y, -0.2)), _cm2(Vector2(ala.tam.x, 2.2)), ala.alto_techo, "#4d5466", Textura.PIZARRA, ala.muro, ala.textura, ala.de_frente)
	_chimenea_de(0)
	_puerta_de(0)
	_ventana_de(0)
	_ventana_de(1)
	_ventana_de(2)
	_lenia(Vector3(-3.2, 0, 0.2))


func _entramado() -> void:
	var cal: String = plano.estancias[1].muro
	var viga := "#4a3328"
	_zocalo_de(0)
	_cuerpo_de(0)
	# El piso de arriba vuela sobre el de abajo.
	_caja(Vector3(0, 2.4, 0), Vector3(5.0, 0.22, 4.0), viga, Textura.TABLAS)
	_cuerpo_de(1)
	for x: float in [-2.38, -0.8, 0.8, 2.38]:
		_caja(Vector3(x, 3.55, 1.92), Vector3(0.18, 2.1, 0.08), viga, Textura.LISA)
	for x: float in [-1.6, 1.6]:
		_caja(Vector3(x, 3.55, 1.93), Vector3(0.14, 2.45, 0.06), viga, Textura.LISA, Vector3(0, 0, 0.72 * signf(x)))
	for z: float in [-1.88, 0.0, 1.88]:
		_caja(Vector3(2.42, 3.55, z), Vector3(0.08, 2.1, 0.18), viga, Textura.LISA)
	_caja(Vector3(0, 4.62, 0), Vector3(5.0, 0.18, 4.0), viga, Textura.LISA)
	var arriba: Dictionary = plano.estancias[1]
	_dos_aguas(_cm(arriba.pie + Vector3(0, arriba.tam.y + 0.1, 0)), _cm2(Vector2(arriba.tam.x, arriba.tam.z)), arriba.alto_techo, "#9a4a36", Textura.TEJA, cal, arriba.textura)
	_chimenea_de(0)
	_puerta_de(0)
	_ventana_de(0)
	_ventana_de(1)
	_ventana_de(2)
	_ventana_de(3)


func _troncos() -> void:
	var cab: Dictionary = plano.estancias[0]
	_base(Vector3(0, 0, 0.6), Vector2(5.4, 4.8))
	_cuerpo_de(0)
	for x: float in [-2.4, 2.4]:
		for z: float in [-1.8, 1.2]:
			_caja(Vector3(x, 1.4, z), Vector3(0.34, 2.2, 0.34), "#5e3e2c", Textura.TRONCOS)
	_dos_aguas(_cm(cab.pie + Vector3(0, cab.tam.y, 0)), _cm2(Vector2(cab.tam.x, cab.tam.z)), cab.alto_techo, "#5d5348", Textura.PIZARRA, cab.muro, Textura.TABLAS)
	# Porche con su tejadillo.
	_caja(Vector3(0, 0.36, 2.0), Vector3(5.0, 0.14, 1.6), "#6d5240", Textura.TABLAS)
	for x: float in [-2.3, -0.2, 2.3]:
		_bloque(Vector3(x, 0.4, 2.65), Vector3(0.18, 1.8, 0.18), "#4f3628", Textura.LISA)
	_caja(Vector3(0, 2.35, 2.05), Vector3(5.4, 0.14, 1.9), "#5d5348", Textura.PIZARRA, Vector3(0.22, 0, 0))
	_chimenea_de(0)
	_puerta_de(0)
	_ventana_de(0)
	_ventana_de(1)


func _encalada() -> void:
	var sala: Dictionary = plano.estancias[0]
	var anexo: Dictionary = plano.estancias[1]
	_zocalo_de(0)
	_cuerpo_de(0)
	_caja(Vector3(0, 0.55, 0), Vector3(6.28, 0.5, 3.28), "#5a6f96", Textura.CAL)
	_cuatro_aguas(_cm(sala.pie + Vector3(0, sala.tam.y, 0)), Vector2(6.8, 3.8), sala.alto_techo, sala.cumbrera, "#b0603c", Textura.TEJA)
	_zocalo_de(1, 0.0)
	_cuerpo_de(1)
	_caja(Vector3(-2.2, 2.0, -2.45), Vector3(2.4, 0.16, 2.2), "#b0603c", Textura.TEJA, Vector3(-0.28, 0, 0))
	_chimenea_de(0)
	_puerta_de(0)
	_ventana_de(0)
	_ventana_de(1)
	_ventana_de(2)
	for x: float in [-1.0, 1.3, 2.8]:
		_maceta(Vector3(x, 0.3, 1.9))


func _torre() -> void:
	var alto: Dictionary = plano.estancias[2]
	_zocalo_de(0)
	_cuerpo_de(0)
	_cuerpo_de(1)
	_caja(Vector3(0, 5.95, 0), Vector3(3.5, 0.2, 3.5), "#cbbd9e", Textura.SILLERIA)
	_cuatro_aguas(Vector3(0, 6.05, 0), Vector2(3.6, 3.6), alto.alto_techo, alto.cumbrera, "#3f4658", Textura.PIZARRA)
	_puerta_de(0)
	_ventana_de(0)
	_ventana_de(1)
	_ventana_de(2)


func _paja() -> void:
	var choza: Dictionary = plano.estancias[0]
	_zocalo_de(0)
	_cuerpo_de(0)
	for x: float in [-2.1, 2.1]:
		for z: float in [-1.7, 1.7]:
			_caja(Vector3(x, 1.1, z), Vector3(0.24, 1.7, 0.24), "#5e4330", Textura.LISA)
	# Dos faldones gruesos, uno sobre otro.
	_cuatro_aguas(Vector3(0, 1.75, 0), Vector2(5.6, 4.8), choza.alto_techo, choza.cumbrera, "#b39352", Textura.PAJA)
	_cuatro_aguas(Vector3(0, 2.75, 0), Vector2(3.9, 3.0), 1.45, 1.6, "#a38346", Textura.PAJA)
	_caja(Vector3(0, 4.22, 0), Vector3(1.9, 0.2, 0.3), "#7d6436", Textura.PAJA)
	_puerta_de(0)
	_ventana_de(0)
	_lenia(Vector3(2.7, 0, -0.4))


func _granero() -> void:
	var tabla: String = plano.estancias[0].muro
	var teja := "#4a4440"
	var nave: Dictionary = plano.estancias[0]
	var pajar: Dictionary = plano.estancias[1]
	var puerta: Dictionary = plano.puertas[0]
	_zocalo_de(0)
	_cuerpo_de(0)
	# Tejado quebrado, visto desde la fachada.
	var perfil: Array[Vector2] = pajar.perfil
	var zt := _m(nave.tam.z / 2 + 0.3)
	for i in 4:
		var a := perfil[i]
		var b := perfil[i + 1]
		_cuad(Vector3(a.x, a.y, zt), Vector3(b.x, b.y, zt), Vector3(b.x, b.y, -zt), Vector3(a.x, a.y, -zt), teja, Textura.PIZARRA)
	for z: float in [nave.tam.z / 2, -nave.tam.z / 2]:
		for i in range(1, 3 + 1):
			var c := [perfil[0], perfil[i], perfil[i + 1]]
			if z < 0.0:
				c.reverse()
			_tri(Vector3(c[0].x, c[0].y, z), Vector3(c[1].x, c[1].y, z), Vector3(c[2].x, c[2].y, z), tabla, Textura.TABLAS)
	# Portón doble: dos hojas y un dintel.
	var hoja := _m(puerta.ancho / 2 - 0.05)
	var cy := _m(puerta.pie.y + puerta.alto / 2)
	var fz := _m(puerta.pie.z + 0.04)
	for x: float in [-_m(hoja / 2 + 0.05), _m(hoja / 2 + 0.05)]:
		_caja(Vector3(x, cy, fz), Vector3(hoja, puerta.alto, 0.08), puerta.color, Textura.TABLAS)
		_caja(Vector3(x, cy, _m(fz + 0.06)), Vector3(0.14, _m(puerta.alto + 0.3), 0.05), "#d8cbae", Textura.LISA, Vector3(0, 0, 0.55 * signf(x)))
	_caja(Vector3(0, _m(puerta.pie.y + puerta.alto + 0.1), _m(fz + 0.04)), Vector3(_m(puerta.ancho + 0.3), 0.14, 0.08), "#d8cbae", Textura.LISA)
	_ventana_de(0)
	_lenia(Vector3(-3.0, 0, 1.0))


func _horreo() -> void:
	var troje: Dictionary = plano.estancias[0]
	for x: float in [-1.9, 0.0, 1.9]:
		for z: float in [-0.9, 0.9]:
			_bloque(Vector3(x, -0.6, z), Vector3(0.34, 1.9, 0.34), "#8d877c", Textura.SILLERIA)
			_caja(Vector3(x, 1.38, z), Vector3(0.8, 0.16, 0.8), "#a59e90", Textura.SILLERIA)
	_cuerpo_de(0)
	_dos_aguas(_cm(troje.pie + Vector3(0, troje.tam.y, 0)), _cm2(Vector2(troje.tam.x, troje.tam.z)), troje.alto_techo, "#a4563a", Textura.TEJA, troje.muro, troje.textura)
	_puerta_de(0)
	_ventana_de(0)
	for i in 4:
		_caja(Vector3(0, 0.15 + i * 0.34, 2.6 - i * 0.36), Vector3(1.1, 0.22, 0.4), "#8d877c", Textura.SILLERIA)
	_choque(Vector3(0, 1.0, 0.2), Vector3(4.6, 2.0, 2.8))


# --- Del plano

## Redondea a centímetros: lo que sale de sumar medidas del plano cae en el mismo número que escrito a mano.
func _cm(v: Vector3) -> Vector3:
	return Vector3(snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01))


func _m(x: float) -> float:
	return snappedf(x, 0.01)


func _cm2(v: Vector2) -> Vector2:
	return Vector2(snappedf(v.x, 0.01), snappedf(v.y, 0.01))


## Zócalo de piedra de un sólido, un poco más grande (`sobra` es lo que sobresale de fondo).
func _zocalo_de(i: int, sobra := 0.2) -> void:
	var c: Dictionary = plano.cuerpos[i]
	_base(Vector3(c.pie.x, 0, c.pie.z), _cm2(Vector2(c.tam.x + 0.2, c.tam.z + sobra)))


## El sólido `i` del plano; si es de muro, también corta el paso.
func _cuerpo_de(i: int) -> void:
	var c: Dictionary = plano.cuerpos[i]
	if c.choca:
		_bloque(c.pie, c.tam, c.color, c.textura)
	else:
		_caja(c.pie + Vector3(0, c.tam.y / 2, 0), c.tam, c.color, c.textura)


func _puerta_de(i: int) -> void:
	var d: Dictionary = plano.puertas[i]
	_puerta(d.pie, d.color, d.alto, d.ancho)


func _ventana_de(i: int) -> void:
	var v: Dictionary = plano.ventanas[i]
	_ventana(v.centro, v.giro, v.encendida, v.hojas)


func _chimenea_de(i: int) -> void:
	var c: Dictionary = plano.chimeneas[i]
	_chimenea(c.pie, c.alto, c.color)


# --- Piezas

## Zócalo de piedra. Baja por debajo del suelo para que no se vea hueco en las cuestas.
func _base(c: Vector3, lado: Vector2) -> void:
	_caja(c + Vector3(0, -0.3, 0), Vector3(lado.x, 1.2, lado.y), "#6f6a63", Textura.SILLERIA)


## Caja apoyada en `pie` que además corta el paso.
func _bloque(pie: Vector3, tam: Vector3, color: String, textura: int) -> void:
	_caja(pie + Vector3(0, tam.y / 2, 0), tam, color, textura)
	_choque(pie + Vector3(0, tam.y / 2, 0), tam)


func _choque(c: Vector3, tam: Vector3) -> void:
	var forma := BoxShape3D.new()
	forma.size = Vector3(tam.x, maxf(tam.y, 4.0), tam.z)
	var n := CollisionShape3D.new()
	n.shape = forma
	n.position = c
	_cuerpo.add_child(n)


func _puerta(pie: Vector3, color: String, alto: float, ancho: float) -> void:
	_caja(pie + Vector3(0, alto / 2, 0.03), Vector3(ancho, alto + 0.16, 0.08), "#cbbd9e", Textura.SILLERIA)
	_caja(pie + Vector3(0, alto / 2 - 0.04, 0.09), Vector3(ancho - 0.25, alto - 0.04, 0.08), color, Textura.TABLAS)
	_caja(pie + Vector3(0.26, alto / 2, 0.16), Vector3(0.1, 0.1, 0.08), "#d9b25a", Textura.LISA)
	_caja(pie + Vector3(0, -0.12, 0.34), Vector3(ancho + 0.15, 0.18, 0.6), "#8d877c", Textura.SILLERIA)


## `c` está sobre el muro; `giro` es hacia dónde mira.
func _ventana(c: Vector3, giro: float, encendida: bool, hojas: String) -> void:
	var b := Basis(Vector3.UP, giro)
	_caja(c + b * Vector3(0, 0, 0.03), Vector3(0.95, 0.95, 0.08), "#cbbd9e", Textura.LISA, Vector3(0, giro, 0))
	if encendida:
		_hay_luz = true
		_prisma(_luz, c + b * Vector3(0, 0, 0.09), Vector3(0.72, 0.72, 0.06), Color("#ffd083"), Basis(Vector3.UP, giro))
	else:
		_caja(c + b * Vector3(0, 0, 0.09), Vector3(0.72, 0.72, 0.06), "#2b3550", Textura.LISA, Vector3(0, giro, 0))
	_caja(c + b * Vector3(0, 0, 0.13), Vector3(0.07, 0.72, 0.04), "#4a3328", Textura.LISA, Vector3(0, giro, 0))
	_caja(c + b * Vector3(0, 0, 0.13), Vector3(0.72, 0.07, 0.04), "#4a3328", Textura.LISA, Vector3(0, giro, 0))
	for lado: float in [-1.0, 1.0]:
		_caja(c + b * Vector3(lado * 0.66, 0, 0.08), Vector3(0.34, 0.95, 0.07), hojas, Textura.TABLAS, Vector3(0, giro, 0))
	_caja(c + b * Vector3(0, -0.54, 0.12), Vector3(1.1, 0.12, 0.24), "#8d877c", Textura.SILLERIA, Vector3(0, giro, 0))


func _chimenea(pie: Vector3, alto: float, color: String) -> void:
	_caja(pie + Vector3(0, alto / 2, 0), Vector3(0.6, alto, 0.6), color, Textura.LADRILLO)
	_caja(pie + Vector3(0, alto + 0.08, 0), Vector3(0.78, 0.16, 0.78), "#55504c", Textura.SILLERIA)


func _lenia(pie: Vector3) -> void:
	for i in 3:
		for j in 3 - i:
			_caja(pie + Vector3(0, 0.16 + i * 0.28, j * 0.34 + i * 0.17 - 0.34), Vector3(0.9 + _azar.randf() * 0.2, 0.26, 0.28), "#7a5a3e", Textura.TRONCOS)
	_choque(pie + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.1))


func _maceta(pie: Vector3) -> void:
	_caja(pie + Vector3(0, 0.18, 0), Vector3(0.34, 0.36, 0.34), "#a8603f", Textura.LISA)
	_caja(pie + Vector3(0, 0.5, 0), Vector3(0.44, 0.32, 0.44), ["#c4546a", "#d9b25a", "#5d8a4c"][_azar.randi() % 3], Textura.PAJA)


## Tejado a dos aguas con alero. La cumbrera va a lo largo de x, o de z si `de_frente`.
func _dos_aguas(c: Vector3, lado: Vector2, alto: float, color: String, textura: int, muro: String, textura_muro: int, de_frente := false) -> void:
	var giro := Basis(Vector3.UP, PI / 2 if de_frente else 0.0)
	var l := Vector2(lado.y, lado.x) if de_frente else lado
	var x := l.x / 2 + 0.3
	var z := l.y / 2 + 0.4
	var baja := -0.4 * alto / (l.y / 2)
	var p := func(v: Vector3) -> Vector3: return c + giro * v
	for s: float in [1.0, -1.0]:
		_cuad(p.call(Vector3(-x * s, baja, z * s)), p.call(Vector3(x * s, baja, z * s)), p.call(Vector3(x * s, alto, 0)), p.call(Vector3(-x * s, alto, 0)), color, textura)
		# Canto del alero y hastial.
		_cuad(p.call(Vector3(-x * s, baja - 0.14, z * s)), p.call(Vector3(x * s, baja - 0.14, z * s)), p.call(Vector3(x * s, baja, z * s)), p.call(Vector3(-x * s, baja, z * s)), "#4a3328", Textura.LISA)
		var h := l.x / 2
		_tri(p.call(Vector3(h * s, 0, l.y / 2 * s)), p.call(Vector3(h * s, 0, -l.y / 2 * s)), p.call(Vector3(h * s, alto - 0.05, 0)), muro, textura_muro)
	_caja(c + Vector3(0, alto, 0), Vector3(x * 2 + 0.05, 0.16, 0.24), "#4a3328", Textura.LISA, Vector3(0, PI / 2 if de_frente else 0.0, 0))


## Tejado a cuatro aguas. Con `cumbrera` 0 acaba en punta.
func _cuatro_aguas(c: Vector3, lado: Vector2, alto: float, cumbrera: float, color: String, textura: int) -> void:
	var x := lado.x / 2
	var z := lado.y / 2
	var a := c + Vector3(-x, 0, z)
	var b := c + Vector3(x, 0, z)
	var d := c + Vector3(x, 0, -z)
	var e := c + Vector3(-x, 0, -z)
	var i := c + Vector3(-cumbrera / 2, alto, 0)
	var j := c + Vector3(cumbrera / 2, alto, 0)
	_cuad(a, b, j, i, color, textura)
	_cuad(d, e, i, j, color, textura)
	_tri(b, d, j, color, textura)
	_tri(e, a, i, color, textura)
	_cuad(e, d, b, a, "#4a3328", Textura.TABLAS)


# --- Geometría

func _caja(c: Vector3, tam: Vector3, color: String, textura: int, giro := Vector3.ZERO) -> void:
	_prisma(_st, c, tam, _color(color, textura), Basis.from_euler(giro))


func _prisma(st: SurfaceTool, c: Vector3, tam: Vector3, color: Color, b: Basis) -> void:
	Geometria.prisma(st, c, tam, color, b, st == _luz)


## Color en lineal, con la textura escondida en el alfa.
func _color(hex: String, textura: int) -> Color:
	return Geometria.color(hex, textura)


## Vértices en sentido contrario a las agujas del reloj, vistos desde fuera.
func _tri(a: Vector3, b: Vector3, c: Vector3, color: String, textura: int) -> void:
	_poner(_st, [a, b, c], _color(color, textura))


func _cuad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: String, textura: int) -> void:
	_tri(a, b, c, color, textura)
	if not c.is_equal_approx(d):
		_tri(a, c, d, color, textura)


func _poner(st: SurfaceTool, p: Array, color: Color) -> void:
	Geometria.poner(st, p, color)
