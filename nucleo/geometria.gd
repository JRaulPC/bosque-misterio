@tool
class_name Geometria
extends RefCounted
## Geometría que comparten `Casa` (por fuera) e `Interior` (por dentro): color con la textura en el alfa y caras sueltas.
##
## Los vértices van en sentido contrario a las agujas del reloj, vistos desde el lado que se quiere ver.


## Color en lineal, con la textura escondida en el alfa (material / 16). `Casa.Textura.LISA` no lleva textura.
static func color(hex: String, textura: int) -> Color:
	var c := Color(hex).srgb_to_linear()
	c.a = 1.0 if textura == Casa.Textura.LISA else textura / 16.0
	return c


static func poner(st: SurfaceTool, p: Array, color: Color) -> void:
	var n: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
	# Godot toma como cara delantera la que gira con las agujas del reloj.
	for i: int in [0, 2, 1]:
		st.set_normal(n)
		st.set_color(color)
		st.add_vertex(p[i])


## Caja con sus seis caras. `luz`: el color va a una malla que brilla, y se pasa a lineal aquí.
static func prisma(st: SurfaceTool, c: Vector3, tam: Vector3, color: Color, b: Basis, luz := false) -> void:
	var h := tam / 2
	var v: Array[Vector3] = []
	for i in 8:
		v.append(c + b * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	if luz:
		color = color.srgb_to_linear()
	for f: Array in [[4, 5, 7, 6], [1, 0, 2, 3], [5, 1, 3, 7], [0, 4, 6, 2], [6, 7, 3, 2], [0, 1, 5, 4]]:
		poner(st, [v[f[0]], v[f[1]], v[f[2]]], color)
		poner(st, [v[f[0]], v[f[2]], v[f[3]]], color)


## Polígono convexo (de tres puntos en adelante) cuya cara delantera mira hacia `hacia`. Descarta puntos repetidos.
static func poligono(st: SurfaceTool, pts: Array, color: Color, hacia: Vector3) -> void:
	var p: Array[Vector3] = []
	for v: Vector3 in pts:
		if p.is_empty() or not p[-1].is_equal_approx(v):
			p.append(v)
	if p.size() > 1 and p[0].is_equal_approx(p[-1]):
		p.pop_back()
	if p.size() < 3:
		return
	var n := (p[1] - p[0]).cross(p[2] - p[0])
	if n.dot(hacia - p[0]) < 0.0:
		p.reverse()
	for i in range(1, p.size() - 1):
		poner(st, [p[0], p[i], p[i + 1]], color)
