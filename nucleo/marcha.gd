class_name Marcha
extends RefCounted
## Medidas de los pies de un modelo animado. Lo usan `Caminante` (con qué velocidad se hizo cada animación de andar,
## para reproducirla a la velocidad real y que el pie de apoyo no patine) y `herramientas/juego/andar.gd` (cuánto patina).
##
## Un «apoyo» es un punto de la malla del pie (talón, bola o punta; en un animal, el casco), calculado como lo
## dibuja la piel. Sirve igual con personas (`pieD`, `pieI`) y animales (`canaDelD`...).

const PIES: Array[String] = ["pieD", "pieI", "canaDelD", "canaDelI", "canaTraD", "canaTraI"]

## Velocidades ya medidas, por animación. Una animación es la misma para todas las copias del modelo.
static var _medidas := {}


## Los puntos de apoyo de cada pie: [{pie, punto, modelo, esq, hueso, malla, nodo, reposo, influencias}]. Con piel (las personas) `influencias`
## son [hueso, pose de enlace, peso]; sin ella (los animales, por piezas) el punto cuelga de `nodo`.
static func apoyos(modelo: Node3D) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	var esq := modelo.find_child("Skeleton3D", true, false) as Skeleton3D
	if esq == null:
		return _apoyos_por_piezas(modelo)
	for malla: MeshInstance3D in esq.find_children("*", "MeshInstance3D", true, false):
		if malla.skin == null or malla.mesh == null:
			continue
		var skin := malla.skin
		var arr := malla.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var hs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ps: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if hs.is_empty() or v.is_empty():
			continue
		var paso := hs.size() / v.size()
		for nombre in PIES:
			var hueso := esq.find_bone(nombre)
			if hueso < 0:
				continue
			var propios: Array[int] = []
			for i in v.size():
				var w := 0.0
				for j in paso:
					if _hueso_de(esq, skin, hs[i * paso + j]) == hueso:
						w += ps[i * paso + j]
				if w >= 0.6:
					propios.append(i)
			if propios.is_empty():
				continue
			var bajo := INF
			for i in propios:
				bajo = minf(bajo, v[i].y)
			var cerca: Array[int] = []
			for i in propios:
				if v[i].y < bajo + 0.02:
					cerca.append(i)
			var talon: int = cerca[0]
			var punta: int = propios[0]
			for i in propios:
				if v[i].z > v[punta].z:
					punta = i
			for i in cerca:
				if v[i].z < v[talon].z:
					talon = i
			var objetivo := v[talon].z + 0.7 * (v[punta].z - v[talon].z)
			var bola: int = cerca[0]
			for i in cerca:
				if absf(v[i].z - objetivo) < absf(v[bola].z - objetivo):
					bola = i
			for par: Array in [["talon", talon], ["bola", bola], ["punta", punta]]:
				var i: int = par[1]
				var inf: Array = []
				for j in paso:
					if ps[i * paso + j] > 0.0:
						var b := _hueso_de(esq, skin, hs[i * paso + j])
						inf.append([b, skin.get_bind_pose(hs[i * paso + j]), ps[i * paso + j]])
				lista.append({"pie": nombre, "punto": par[0], "modelo": modelo, "esq": esq, "hueso": hueso, "malla": malla, "reposo": v[i], "influencias": inf})
	return lista


## Un animal no tiene piel: cada pata es un nodo con su malla, y el punto es el vértice más bajo.
static func _apoyos_por_piezas(modelo: Node3D) -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for nombre in PIES:
		var nodo := modelo.find_child(nombre, true, false) as Node3D
		if nodo == null:
			continue
		var punto := Vector3(0.0, INF, 0.0)
		for malla: MeshInstance3D in nodo.find_children("*", "MeshInstance3D", true, false):
			if malla.mesh == null:
				continue
			var a := nodo.global_transform.affine_inverse() * malla.global_transform
			for v: Vector3 in malla.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var q := a * v
				if q.y < punto.y:
					punto = q
		if punto.y < INF:
			lista.append({"pie": nombre, "punto": "casco", "modelo": modelo, "nodo": nodo, "reposo": punto})
	return lista


static func _hueso_de(esq: Skeleton3D, skin: Skin, enlace: int) -> int:
	var b := skin.get_bind_bone(enlace)
	return b if b >= 0 else esq.find_bone(skin.get_bind_name(enlace))


## Dónde está ahora el punto, en el espacio del modelo (x a un lado, y arriba, z hacia delante).
static func posicion(apoyo: Dictionary) -> Vector3:
	return (apoyo.modelo as Node3D).global_transform.affine_inverse() * en_mundo(apoyo)


## Dónde está ahora el punto, en el mundo.
static func en_mundo(apoyo: Dictionary) -> Vector3:
	if apoyo.has("nodo"):
		return (apoyo.nodo as Node3D).global_transform * (apoyo.reposo as Vector3)
	var esq: Skeleton3D = apoyo.esq
	var p := Vector3.ZERO
	for inf: Array in apoyo.influencias:
		p += (esq.get_bone_global_pose(inf[0]) * (inf[1] as Transform3D) * (apoyo.reposo as Vector3)) * float(inf[2])
	return esq.global_transform * p


## A qué velocidad (m/s) pisa el suelo el pie de apoyo en esta animación de andar: la velocidad a la que tiene que
## avanzar el modelo para que el pie no patine. Se mide en la propia animación, en el sitio, y se recuerda.
## 0 si no se puede medir.
static func velocidad(modelo: Node3D, anima: AnimationPlayer, anim: StringName) -> float:
	if not anima.has_animation(anim):
		return 0.0
	var animacion := anima.get_animation(anim)
	if _medidas.has(animacion):
		return _medidas[animacion]
	var puntos := apoyos(modelo)
	if puntos.is_empty() or animacion.length <= 0.0:
		return 0.0
	var antes := anima.current_animation
	var muestras := 60
	var dt := animacion.length / muestras
	var z: Array = []
	var y: Array = []
	anima.play(anim)
	for k in muestras + 1:
		anima.seek(minf(k * dt, animacion.length - 0.0001), true)
		anima.advance(0.0)
		var zs := PackedFloat32Array()
		var ys := PackedFloat32Array()
		for p in puntos:
			var q := posicion(p)
			zs.append(q.z)
			ys.append(q.y)
		z.append(zs)
		y.append(ys)
	var velocidades: Array[float] = []
	for i in puntos.size():
		var bajo := INF
		for k in muestras + 1:
			bajo = minf(bajo, y[k][i])
		for k in muestras:
			if y[k][i] < bajo + 0.008 and y[k + 1][i] < bajo + 0.008:
				var v: float = -(z[k + 1][i] - z[k][i]) / dt
				if v > 0.05:
					velocidades.append(v)
	anima.play(antes if antes != "" else "quieto")
	anima.advance(0.0)
	velocidades.sort()
	var mediana := 0.0 if velocidades.is_empty() else velocidades[velocidades.size() / 2]
	_medidas[animacion] = mediana
	return mediana


## Sube o baja la cadera `dh` metros y rehace las piernas: el tobillo se queda donde estaba si pisaba el suelo y,
## si colgaba en el aire, baja o sube con la cadera. Es lo que adapta «sentado» a un asiento más alto o más bajo
## que el de referencia. Se llama después de aplicar la animación, cada cuadro (la animación deja la cadera como estaba).
static func mover_cadera(esq: Skeleton3D, dh: float) -> void:
	var cad := esq.find_bone("cadera")
	if cad < 0 or absf(dh) < 0.001:
		return
	var antes := {}
	for s in ["D", "I"]:
		antes[s] = esq.get_bone_global_pose(esq.find_bone("pie" + s))
	esq.set_bone_pose_position(cad, esq.get_bone_pose_position(cad) + Vector3(0.0, dh, 0.0))
	esq.force_update_all_bone_transforms()
	for s in ["D", "I"]:
		var muslo := esq.find_bone("pierna" + s)
		var espinilla := esq.find_bone("espinilla" + s)
		var pie := esq.find_bone("pie" + s)
		var cadera := esq.get_bone_global_pose(cad)
		var cadera_pos := esq.get_bone_global_pose(muslo).origin
		var rodilla := esq.get_bone_global_pose(espinilla).origin
		var tobillo_antes: Transform3D = antes[s]
		var suelo := esq.get_bone_global_rest(pie).origin.y + 0.03
		var meta := tobillo_antes.origin + (Vector3.ZERO if tobillo_antes.origin.y < suelo else Vector3(0.0, dh, 0.0))
		var l1 := (esq.get_bone_global_rest(espinilla).origin - esq.get_bone_global_rest(muslo).origin).length()
		var l2 := (esq.get_bone_global_rest(pie).origin - esq.get_bone_global_rest(espinilla).origin).length()
		var d := meta - cadera_pos
		var c := clampf(d.length(), 0.05, (l1 + l2) * 0.999)
		var u := d.normalized()
		# La rodilla sigue doblando hacia donde doblaba.
		var polo := (rodilla - cadera_pos)
		polo -= u * polo.dot(u)
		polo = polo.normalized() if polo.length() > 0.001 else Vector3.FORWARD * -1.0
		var ca := clampf((l1 * l1 + c * c - l2 * l2) / (2.0 * l1 * c), -1.0, 1.0)
		var nueva := cadera_pos + u * (l1 * ca) + polo * (l1 * sqrt(1.0 - ca * ca))
		var tobillo := cadera_pos + u * c
		# El muslo gira lo justo para apuntar a la rodilla nueva; la espinilla, al tobillo; el pie conserva su orientación en el mundo.
		var giro_m := Quaternion((rodilla - cadera_pos).normalized(), (nueva - cadera_pos).normalized())
		var base_m := Basis(giro_m) * esq.get_bone_global_pose(muslo).basis
		esq.set_bone_pose_rotation(muslo, (cadera.basis.inverse() * base_m).get_rotation_quaternion())
		esq.force_update_all_bone_transforms()
		var rod_ahora := esq.get_bone_global_pose(espinilla).origin
		var tob_ahora := esq.get_bone_global_pose(pie).origin
		var giro_e := Quaternion((tob_ahora - rod_ahora).normalized(), (tobillo - nueva).normalized())
		var base_e := Basis(giro_e) * esq.get_bone_global_pose(espinilla).basis
		esq.set_bone_pose_rotation(espinilla, (esq.get_bone_global_pose(muslo).basis.inverse() * base_e).get_rotation_quaternion())
		esq.force_update_all_bone_transforms()
		esq.set_bone_pose_rotation(pie, (esq.get_bone_global_pose(espinilla).basis.inverse() * tobillo_antes.basis).get_rotation_quaternion())
	esq.force_update_all_bone_transforms()
