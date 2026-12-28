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

var _st: SurfaceTool
var _luz: SurfaceTool
var _hay_luz := false
var _cuerpo: StaticBody3D
var _azar := RandomNumberGenerator.new()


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
	var muro := "#8d877c"
	_base(Vector3(0, 0, 0), Vector2(5.6, 3.8))
	_bloque(Vector3(0, 0.3, 0), Vector3(5.4, 2.5, 3.6), muro, Textura.SILLERIA)
	_dos_aguas(Vector3(0, 2.8, 0), Vector2(5.4, 3.6), 1.7, "#4d5466", Textura.PIZARRA, muro, Textura.SILLERIA)
	# Ala que sale hacia delante.
	_base(Vector3(1.6, 0, 2.6), Vector2(2.4, 2.0))
	_bloque(Vector3(1.6, 0.3, 2.6), Vector3(2.2, 2.0, 1.8), muro, Textura.SILLERIA)
	_dos_aguas(Vector3(1.6, 2.3, 2.4), Vector2(2.2, 2.2), 1.1, "#4d5466", Textura.PIZARRA, muro, Textura.SILLERIA, true)
	_chimenea(Vector3(-2.0, 2.8, -0.4), 2.4, "#77716a")
	_puerta(Vector3(-0.6, 0.3, 1.8), "#5b3f30")
	_ventana(Vector3(-1.9, 1.6, 1.8), 0.0, habitada)
	_ventana(Vector3(1.6, 1.3, 3.5), 0.0, false)
	_ventana(Vector3(2.7, 1.6, -0.2), PI / 2, habitada)
	_lenia(Vector3(-3.2, 0, 0.2))


func _entramado() -> void:
	var cal := "#d8cbae"
	var viga := "#4a3328"
	_base(Vector3.ZERO, Vector2(4.6, 3.6))
	_bloque(Vector3(0, 0.3, 0), Vector3(4.4, 2.0, 3.4), "#857d70", Textura.SILLERIA)
	# El piso de arriba vuela sobre el de abajo.
	_caja(Vector3(0, 2.4, 0), Vector3(5.0, 0.22, 4.0), viga, Textura.TABLAS)
	_caja(Vector3(0, 3.55, 0), Vector3(4.8, 2.1, 3.8), cal, Textura.CAL)
	for x: float in [-2.38, -0.8, 0.8, 2.38]:
		_caja(Vector3(x, 3.55, 1.92), Vector3(0.18, 2.1, 0.08), viga, Textura.LISA)
	for x: float in [-1.6, 1.6]:
		_caja(Vector3(x, 3.55, 1.93), Vector3(0.14, 2.45, 0.06), viga, Textura.LISA, Vector3(0, 0, 0.72 * signf(x)))
	for z: float in [-1.88, 0.0, 1.88]:
		_caja(Vector3(2.42, 3.55, z), Vector3(0.08, 2.1, 0.18), viga, Textura.LISA)
	_caja(Vector3(0, 4.62, 0), Vector3(5.0, 0.18, 4.0), viga, Textura.LISA)
	_dos_aguas(Vector3(0, 4.7, 0), Vector2(4.8, 3.8), 2.1, "#9a4a36", Textura.TEJA, cal, Textura.CAL)
	_chimenea(Vector3(1.5, 5.0, -0.9), 2.2, "#8a5446")
	_puerta(Vector3(-0.9, 0.3, 1.7), "#3f5a4a")
	_ventana(Vector3(1.0, 1.4, 1.7), 0.0, habitada)
	_ventana(Vector3(-1.6, 3.55, 1.9), 0.0, false)
	_ventana(Vector3(0.0, 3.55, 1.9), 0.0, habitada)
	_ventana(Vector3(2.4, 3.55, -0.9), PI / 2, false)


func _troncos() -> void:
	var madera := "#7a5238"
	_base(Vector3(0, 0, 0.6), Vector2(5.4, 4.8))
	_bloque(Vector3(0, 0.3, -0.3), Vector3(4.8, 2.2, 3.0), madera, Textura.TRONCOS)
	for x: float in [-2.4, 2.4]:
		for z: float in [-1.8, 1.2]:
			_caja(Vector3(x, 1.4, z), Vector3(0.34, 2.2, 0.34), "#5e3e2c", Textura.TRONCOS)
	_dos_aguas(Vector3(0, 2.5, -0.3), Vector2(4.8, 3.0), 1.9, "#5d5348", Textura.PIZARRA, madera, Textura.TABLAS)
	# Porche con su tejadillo.
	_caja(Vector3(0, 0.36, 2.0), Vector3(5.0, 0.14, 1.6), "#6d5240", Textura.TABLAS)
	for x: float in [-2.3, -0.2, 2.3]:
		_bloque(Vector3(x, 0.4, 2.65), Vector3(0.18, 1.8, 0.18), "#4f3628", Textura.LISA)
	_caja(Vector3(0, 2.35, 2.05), Vector3(5.4, 0.14, 1.9), "#5d5348", Textura.PIZARRA, Vector3(0.22, 0, 0))
	_chimenea(Vector3(-2.6, 0.3, -0.5), 4.6, "#77716a")
	_puerta(Vector3(1.0, 0.4, 1.2), "#3d2a22")
	_ventana(Vector3(-1.1, 1.5, 1.2), 0.0, habitada)
	_ventana(Vector3(2.4, 1.5, -0.3), PI / 2, false)


func _encalada() -> void:
	var cal := "#e2d9c4"
	_base(Vector3.ZERO, Vector2(6.4, 3.4))
	_bloque(Vector3(0, 0.3, 0), Vector3(6.2, 2.0, 3.2), cal, Textura.CAL)
	_caja(Vector3(0, 0.55, 0), Vector3(6.28, 0.5, 3.28), "#5a6f96", Textura.CAL)
	_cuatro_aguas(Vector3(0, 2.3, 0), Vector2(6.8, 3.8), 1.3, 3.0, "#b0603c", Textura.TEJA)
	_base(Vector3(-2.2, 0, -2.4), Vector2(2.2, 1.8))
	_bloque(Vector3(-2.2, 0.3, -2.4), Vector3(2.0, 1.6, 1.8), cal, Textura.CAL)
	_caja(Vector3(-2.2, 2.0, -2.45), Vector3(2.4, 0.16, 2.2), "#b0603c", Textura.TEJA, Vector3(-0.28, 0, 0))
	_chimenea(Vector3(1.8, 2.4, -0.4), 1.7, cal)
	_puerta(Vector3(0.2, 0.3, 1.6), "#35618a")
	_ventana(Vector3(-1.9, 1.4, 1.6), 0.0, habitada, "#35618a")
	_ventana(Vector3(2.0, 1.4, 1.6), 0.0, false, "#35618a")
	_ventana(Vector3(3.1, 1.4, 0.0), PI / 2, habitada, "#35618a")
	for x: float in [-1.0, 1.3, 2.8]:
		_maceta(Vector3(x, 0.3, 1.9))


func _torre() -> void:
	var muro := "#93513f"
	_base(Vector3.ZERO, Vector2(3.4, 3.4))
	_bloque(Vector3(0, 0.3, 0), Vector3(3.2, 1.2, 3.2), "#807a70", Textura.SILLERIA)
	_bloque(Vector3(0, 1.5, 0), Vector3(3.0, 4.4, 3.0), muro, Textura.LADRILLO)
	_caja(Vector3(0, 5.95, 0), Vector3(3.5, 0.2, 3.5), "#cbbd9e", Textura.SILLERIA)
	_cuatro_aguas(Vector3(0, 6.05, 0), Vector2(3.6, 3.6), 2.6, 0.0, "#3f4658", Textura.PIZARRA)
	_puerta(Vector3(0, 0.3, 1.6), "#3d2a22")
	_ventana(Vector3(0.0, 3.0, 1.5), 0.0, false)
	_ventana(Vector3(0.0, 4.8, 1.5), 0.0, habitada)
	_ventana(Vector3(1.5, 3.8, 0.0), PI / 2, false)


func _paja() -> void:
	var barro := "#b08a66"
	_base(Vector3.ZERO, Vector2(4.4, 3.6))
	_bloque(Vector3(0, 0.3, 0), Vector3(4.2, 1.6, 3.4), barro, Textura.CAL)
	for x: float in [-2.1, 2.1]:
		for z: float in [-1.7, 1.7]:
			_caja(Vector3(x, 1.1, z), Vector3(0.24, 1.7, 0.24), "#5e4330", Textura.LISA)
	# Dos faldones gruesos, uno sobre otro.
	_cuatro_aguas(Vector3(0, 1.75, 0), Vector2(5.6, 4.8), 1.7, 1.8, "#b39352", Textura.PAJA)
	_cuatro_aguas(Vector3(0, 2.75, 0), Vector2(3.9, 3.0), 1.45, 1.6, "#a38346", Textura.PAJA)
	_caja(Vector3(0, 4.22, 0), Vector3(1.9, 0.2, 0.3), "#7d6436", Textura.PAJA)
	_puerta(Vector3(-0.7, 0.3, 1.7), "#4a3426", 1.35)
	_ventana(Vector3(1.0, 1.15, 1.7), 0.0, habitada)
	_lenia(Vector3(2.7, 0, -0.4))


func _granero() -> void:
	var tabla := "#8a3f34"
	var teja := "#4a4440"
	_base(Vector3.ZERO, Vector2(4.8, 5.4))
	_bloque(Vector3(0, 0.3, 0), Vector3(4.6, 2.6, 5.2), tabla, Textura.TABLAS)
	# Tejado quebrado, visto desde la fachada.
	var perfil: Array[Vector2] = [Vector2(-2.6, 2.8), Vector2(-1.7, 4.3), Vector2(0, 5.0), Vector2(1.7, 4.3), Vector2(2.6, 2.8)]
	for i in 4:
		var a := perfil[i]
		var b := perfil[i + 1]
		_cuad(Vector3(a.x, a.y, 2.9), Vector3(b.x, b.y, 2.9), Vector3(b.x, b.y, -2.9), Vector3(a.x, a.y, -2.9), teja, Textura.PIZARRA)
	for z: float in [2.6, -2.6]:
		for i in range(1, 3 + 1):
			var c := [perfil[0], perfil[i], perfil[i + 1]]
			if z < 0.0:
				c.reverse()
			_tri(Vector3(c[0].x, c[0].y, z), Vector3(c[1].x, c[1].y, z), Vector3(c[2].x, c[2].y, z), tabla, Textura.TABLAS)
	for x: float in [-0.75, 0.75]:
		_caja(Vector3(x, 1.4, 2.64), Vector3(1.4, 2.2, 0.08), "#6b3029", Textura.TABLAS)
		_caja(Vector3(x, 1.4, 2.7), Vector3(0.14, 2.5, 0.05), "#d8cbae", Textura.LISA, Vector3(0, 0, 0.55 * signf(x)))
	_caja(Vector3(0, 2.6, 2.68), Vector3(3.2, 0.14, 0.08), "#d8cbae", Textura.LISA)
	_ventana(Vector3(0, 3.6, 2.6), 0.0, habitada)
	_lenia(Vector3(-3.0, 0, 1.0))


func _horreo() -> void:
	var tabla := "#8b6a48"
	for x: float in [-1.9, 0.0, 1.9]:
		for z: float in [-0.9, 0.9]:
			_bloque(Vector3(x, -0.6, z), Vector3(0.34, 1.9, 0.34), "#8d877c", Textura.SILLERIA)
			_caja(Vector3(x, 1.38, z), Vector3(0.8, 0.16, 0.8), "#a59e90", Textura.SILLERIA)
	_bloque(Vector3(0, 1.45, 0), Vector3(4.6, 1.7, 2.4), tabla, Textura.TABLAS)
	_dos_aguas(Vector3(0, 3.15, 0), Vector2(4.6, 2.4), 1.2, "#a4563a", Textura.TEJA, tabla, Textura.TABLAS)
	_puerta(Vector3(0, 1.45, 1.2), "#4a3426", 1.4)
	_ventana(Vector3(-1.4, 2.35, 1.2), 0.0, habitada)
	for i in 4:
		_caja(Vector3(0, 0.15 + i * 0.34, 2.6 - i * 0.36), Vector3(1.1, 0.22, 0.4), "#8d877c", Textura.SILLERIA)
	_choque(Vector3(0, 1.0, 0.2), Vector3(4.6, 2.0, 2.8))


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


func _puerta(pie: Vector3, color: String, alto := 1.7) -> void:
	_caja(pie + Vector3(0, alto / 2, 0.03), Vector3(1.15, alto + 0.16, 0.08), "#cbbd9e", Textura.SILLERIA)
	_caja(pie + Vector3(0, alto / 2 - 0.04, 0.09), Vector3(0.9, alto - 0.04, 0.08), color, Textura.TABLAS)
	_caja(pie + Vector3(0.26, alto / 2, 0.16), Vector3(0.1, 0.1, 0.08), "#d9b25a", Textura.LISA)
	_caja(pie + Vector3(0, -0.12, 0.34), Vector3(1.3, 0.18, 0.6), "#8d877c", Textura.SILLERIA)


## `c` está sobre el muro; `giro` es hacia dónde mira.
func _ventana(c: Vector3, giro: float, encendida: bool, hojas := "#4f6650") -> void:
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
	var h := tam / 2
	var v: Array[Vector3] = []
	for i in 8:
		v.append(c + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	if st == _luz:
		color = color.srgb_to_linear()
	for f: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
		_poner(st, [v[f[0]], v[f[1]], v[f[2]]], color)
		_poner(st, [v[f[0]], v[f[2]], v[f[3]]], color)


## Color en lineal, con la textura escondida en el alfa.
func _color(hex: String, textura: int) -> Color:
	var c := Color(hex).srgb_to_linear()
	c.a = 1.0 if textura == Textura.LISA else textura / 16.0
	return c


## Vértices en sentido contrario a las agujas del reloj, vistos desde fuera.
func _tri(a: Vector3, b: Vector3, c: Vector3, color: String, textura: int) -> void:
	_poner(_st, [a, b, c], _color(color, textura))


func _cuad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: String, textura: int) -> void:
	_tri(a, b, c, color, textura)
	if not c.is_equal_approx(d):
		_tri(a, c, d, color, textura)


func _poner(st: SurfaceTool, p: Array, color: Color) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	# Godot toma como cara delantera la que gira con las agujas del reloj.
	for i: int in [0, 2, 1]:
		st.set_normal(n)
		st.set_color(color)
		st.add_vertex(p[i])
