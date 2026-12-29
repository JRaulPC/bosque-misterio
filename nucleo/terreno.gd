@tool
class_name Terreno
extends MeshInstance3D
## Dibuja el suelo y el agua de un mapa. Todo lo demás le pregunta por el terreno a través de `mapa`.

const COLORES := {
	Mapa.Suelo.HIERBA: ["#3c5c3a", "#456640", "#35523a"],
	Mapa.Suelo.PRADO: ["#6d8447", "#5d7a4d", "#7a8a50"],
	Mapa.Suelo.TIERRA: ["#7a6349", "#85704f"],
	Mapa.Suelo.ORILLA: ["#8a8058", "#6f7a4c"],
	Mapa.Suelo.FONDO: ["#8a8058", "#6f7a4c"],
}

@export var mapa: Mapa
## Lámina de agua. Toma la forma de las casillas de FONDO.
@export var agua: MeshInstance3D
## Metros de cada faceta del suelo.
@export var faceta := 1.25
## Pulsa para rehacer el suelo tras cambiar el mapa. Las plantas se apoyan otra vez en él.
@export_tool_button("Rehacer") var rehacer := _rehacer


func _ready() -> void:
	add_to_group("terreno")
	construir()


## La malla se rehace al abrir: guardarla en la escena solo la haría enorme.
func _validate_property(propiedad: Dictionary) -> void:
	if propiedad.name in ["mesh", "material_override"]:
		propiedad.usage &= ~PROPERTY_USAGE_STORAGE


## Lo mismo con la lámina de agua, que es otro nodo: se quita justo mientras se guarda.
func _notification(que: int) -> void:
	if que == NOTIFICATION_EDITOR_PRE_SAVE and agua:
		agua.mesh = null
	elif que == NOTIFICATION_EDITOR_POST_SAVE and agua and mapa:
		_agua()


func _rehacer() -> void:
	construir()
	for s in Vista.grupo(self, "sembrado"):
		s.plantar()


func construir() -> void:
	if not mapa:
		return
	_suelo()
	if agua:
		_agua()


func _suelo() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var azar := RandomNumberGenerator.new()
	azar.seed = mapa.semilla
	var divisiones := roundi(mapa.tamano / faceta)
	var ancho := float(mapa.tamano) / divisiones
	var p: Array[Vector3] = []
	for j in divisiones + 1:
		for i in divisiones + 1:
			var x := i * ancho - mapa.tamano / 2.0 + azar.randf_range(-0.25, 0.25)
			var z := j * ancho - mapa.tamano / 2.0 + azar.randf_range(-0.25, 0.25)
			p.append(Vector3(x, mapa.altura(x, z) + azar.randf() * 0.12, z))
	var n := 0
	for j in divisiones:
		for i in divisiones:
			var a := j * (divisiones + 1) + i
			var b := a + divisiones + 1
			for tri: Array in [[a, a + 1, b], [a + 1, b + 1, b]]:
				var m := (p[tri[0]] + p[tri[1]] + p[tri[2]]) / 3.0
				var tonos: Array = COLORES[_tipo(m, n)]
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


## Hierba y prado se mezclan en el borde; los demás suelos lo tienen limpio.
func _tipo(m: Vector3, n: int) -> int:
	var tipo := mapa.suelo_en(m.x, m.z)
	if tipo > Mapa.Suelo.PRADO:
		return tipo
	var d := ((n * 13) % 7) / 6.0 - 0.5
	var vecino := mapa.suelo_en(m.x + d, m.z - d)
	return vecino if vecino <= Mapa.Suelo.PRADO else tipo


func _agua() -> void:
	agua.position = Vector3(0, mapa.nivel_agua, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var hay := false
	for c in mapa.suelo.size():
		if mapa.suelo[c] != Mapa.Suelo.FONDO:
			continue
		hay = true
		var e := mapa.esquina(c)
		for v: Vector2 in [e, e + Vector2(1, 0), e + Vector2(0, 1), e + Vector2(1, 0), e + Vector2(1, 1), e + Vector2(0, 1)]:
			st.add_vertex(Vector3(v.x, 0, v.y))
	agua.mesh = st.commit() if hay else null
