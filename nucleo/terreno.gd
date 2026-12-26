@tool
class_name Terreno
extends MeshInstance3D
## Suelo del claro: lomas, un camino y la cuenca del lago. Todo lo demás le pregunta la altura.

@export var tamano := 110.0
@export var divisiones := 88
@export_group("Lago")
@export var lago_centro := Vector2(0, 13.5)
@export var lago_radios := Vector2(11, 6.3)
@export var nivel_agua := -0.32
@export_group("")
## Pulsa para rehacer el suelo tras cambiar algo.
@export_tool_button("Rehacer") var rehacer := construir


func _ready() -> void:
	add_to_group("terreno")
	construir()


func camino(x: float) -> float:
	return sin(x * 0.13) * 3.2 + 3.5


## 1 en la orilla, menos dentro del lago y más fuera.
func lago(x: float, z: float) -> float:
	var p := (Vector2(x, z) - lago_centro) / lago_radios
	var a := p.angle()
	return p.length() * (1.0 + sin(a * 3 + 1) * 0.07 + sin(a * 5) * 0.04)


func altura(x: float, z: float) -> float:
	var e := lago(x, z)
	var lomas := sin(x * 0.21 + 1) * cos(z * 0.17) * 1.3 + sin(x * 0.07 - z * 0.09) * 1.6
	lomas *= smoothstep(9, 26, Vector2(x, z).length()) * smoothstep(1.5, 6, absf(z - camino(x))) * smoothstep(1.25, 2.3, e)
	return lomas - 1.3 * (1.0 - smoothstep(0.82, 1.12, e))


func construir() -> void:
	var hierba := ["#3c5c3a", "#456640", "#35523a"]
	var prado := ["#6d8447", "#5d7a4d", "#7a8a50"]
	var tierra := ["#7a6349", "#85704f"]
	var orilla := ["#8a8058", "#6f7a4c"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var azar := RandomNumberGenerator.new()
	azar.seed = 7
	var paso := tamano / divisiones
	var p: Array[Vector3] = []
	for j in divisiones + 1:
		for i in divisiones + 1:
			var x := i * paso - tamano / 2 + azar.randf_range(-0.25, 0.25)
			var z := j * paso - tamano / 2 + azar.randf_range(-0.25, 0.25)
			p.append(Vector3(x, altura(x, z) + azar.randf() * 0.12, z))
	var n := 0
	for j in divisiones:
		for i in divisiones:
			var a := j * (divisiones + 1) + i
			var b := a + divisiones + 1
			for tri: Array in [[a, a + 1, b], [a + 1, b + 1, b]]:
				var m := (p[tri[0]] + p[tri[1]] + p[tri[2]]) / 3.0
				var mancha := sin(m.x * 0.5 + sin(m.z * 0.4) * 2) + cos(m.z * 0.63) + ((n * 13) % 7) * 0.12
				var tonos: Array = tierra if absf(m.z - camino(m.x)) < 1.35 else orilla if lago(m.x, m.z) < 1.14 else prado if mancha > 0.9 else hierba
				st.set_color(Color(tonos[(n * 7) % tonos.size()]).srgb_to_linear())
				for k: int in tri:
					st.add_vertex(p[k])
				n += 1
	st.generate_normals()
	mesh = st.commit()
	if Engine.is_editor_hint(): # en el editor no está el pintor
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		material_override = mat
