@tool
class_name PlanoCasa
extends RefCounted
## Las medidas de una casa, en metros y en las coordenadas de `Casa`: la única fuente para el exterior y el interior.
##
## Origen en el centro de la casa, suelo en y = 0, +z hacia la fachada. `giro` se lee como en una ventana:
## 0 mira a +z, PI / 2 a +x. Las ventanas y puertas están sobre el muro de su estancia.
## Una estancia es un volumen habitable de un piso. Sus claves:
##   nombre, piso (0 = planta baja), pie (centro del suelo), tam (ancho, alto y fondo por fuera),
##   muro (color), textura (`Casa.Textura`), choca (el muro corta el paso),
##   techo ("plano", "dos_aguas", "cuatro_aguas" o "quebrado") y alto_techo (lo que sube el tejado sobre el muro),
##   de_frente (dos aguas con la cumbrera hacia +z), cumbrera (largo de la cumbrera a cuatro aguas)
##   y perfil (quebrado: puntos x, y de la fachada, en altura absoluta).
## `cuerpos` son los sólidos que se dibujan por fuera: uno por estancia, salvo en la torre y en el pajar.

var tipo := 0
var semilla := 0
var habitada := true
var estancias: Array[Dictionary] = []
var cuerpos: Array[Dictionary] = []
## `{pie, alto, ancho, color, giro, estancia}`. `pie` está sobre el muro; `ancho` es el del marco.
var puertas: Array[Dictionary] = []
## `{centro, giro, encendida, hojas, estancia}`.
var ventanas: Array[Dictionary] = []
## `{pie, alto, color, estancia}`: `pie` es donde arranca lo que se ve, y el hogar va debajo, en `estancia`.
var chimeneas: Array[Dictionary] = []
## Huecos entre estancias del mismo piso: `{a, b, centro, ancho, giro}`; `giro` va de `a` hacia `b`.
var pasos: Array[Dictionary] = []
## Entre pisos: `{de, a, pie, giro, ancho, largo}`. `pie` es el arranque en el suelo de `de` y `giro` hacia donde sube.
var escaleras: Array[Dictionary] = []


static func de(tipo: Casa.Tipo, semilla: int, habitada: bool) -> PlanoCasa:
	var p := PlanoCasa.new()
	p.tipo = tipo
	p.semilla = semilla
	p.habitada = habitada
	match tipo:
		Casa.Tipo.PIEDRA: p._piedra()
		Casa.Tipo.ENTRAMADO: p._entramado()
		Casa.Tipo.TRONCOS: p._troncos()
		Casa.Tipo.ENCALADA: p._encalada()
		Casa.Tipo.TORRE: p._torre()
		Casa.Tipo.PAJA: p._paja()
		Casa.Tipo.GRANERO: p._granero()
		Casa.Tipo.HORREO: p._horreo()
	return p


# --- Tipos

func _piedra() -> void:
	var muro := "#8d877c"
	_estancia("sala", 0, Vector3(0, 0.3, 0), Vector3(5.4, 2.5, 3.6), muro, Casa.Textura.SILLERIA, "dos_aguas", 1.7)
	_estancia("ala", 0, Vector3(1.6, 0.3, 2.6), Vector3(2.2, 2.0, 1.8), muro, Casa.Textura.SILLERIA, "dos_aguas", 1.1, {de_frente = true})
	_chimenea(Vector3(-2.0, 2.8, -0.4), 2.4, "#77716a", 0)
	_puerta(Vector3(-0.6, 0.3, 1.8), "#5b3f30", 0)
	_ventana(Vector3(-1.9, 1.6, 1.8), 0.0, habitada, 0)
	_ventana(Vector3(1.6, 1.3, 3.5), 0.0, false, 1)
	_ventana(Vector3(2.7, 1.6, -0.2), PI / 2, habitada, 0)
	_paso(0, 1, Vector3(1.6, 0.3, 1.75), 1.0, 0.0)


func _entramado() -> void:
	_estancia("planta baja", 0, Vector3(0, 0.3, 0), Vector3(4.4, 2.0, 3.4), "#857d70", Casa.Textura.SILLERIA, "plano", 0.0)
	# El piso de arriba vuela sobre el de abajo.
	_estancia("piso", 1, Vector3(0, 2.5, 0), Vector3(4.8, 2.1, 3.8), "#d8cbae", Casa.Textura.CAL, "dos_aguas", 2.1, {choca = false})
	_chimenea(Vector3(1.5, 5.0, -0.9), 2.2, "#8a5446", 0)
	_puerta(Vector3(-0.9, 0.3, 1.7), "#3f5a4a", 0)
	_ventana(Vector3(1.0, 1.4, 1.7), 0.0, habitada, 0)
	_ventana(Vector3(-1.6, 3.55, 1.9), 0.0, false, 1)
	_ventana(Vector3(0.0, 3.55, 1.9), 0.0, habitada, 1)
	_ventana(Vector3(2.4, 3.55, -0.9), PI / 2, false, 1)
	_escalera(0, 1, Vector3(-1.9, 0.3, -1.2), PI / 2, 0.9, 2.75)


func _troncos() -> void:
	_estancia("cabaña", 0, Vector3(0, 0.3, -0.3), Vector3(4.8, 2.2, 3.0), "#7a5238", Casa.Textura.TRONCOS, "dos_aguas", 1.9)
	# La chimenea va por fuera, pegada al muro.
	_chimenea(Vector3(-2.6, 0.3, -0.5), 4.6, "#77716a", 0)
	_puerta(Vector3(1.0, 0.4, 1.2), "#3d2a22", 0)
	_ventana(Vector3(-1.1, 1.5, 1.2), 0.0, habitada, 0)
	_ventana(Vector3(2.4, 1.5, -0.3), PI / 2, false, 0)


func _encalada() -> void:
	var cal := "#e2d9c4"
	_estancia("sala", 0, Vector3(0, 0.3, 0), Vector3(6.2, 2.0, 3.2), cal, Casa.Textura.CAL, "cuatro_aguas", 1.3, {cumbrera = 3.0})
	# El anexo lleva un tejadillo en cuesta.
	_estancia("anexo", 0, Vector3(-2.2, 0.3, -2.4), Vector3(2.0, 1.6, 1.8), cal, Casa.Textura.CAL, "plano", 0.0)
	_chimenea(Vector3(1.8, 2.4, -0.4), 1.7, cal, 0)
	_puerta(Vector3(0.2, 0.3, 1.6), "#35618a", 0)
	_ventana(Vector3(-1.9, 1.4, 1.6), 0.0, habitada, 0, "#35618a")
	_ventana(Vector3(2.0, 1.4, 1.6), 0.0, false, 0, "#35618a")
	_ventana(Vector3(3.1, 1.4, 0.0), PI / 2, habitada, 0, "#35618a")
	_paso(0, 1, Vector3(-2.2, 0.3, -1.55), 1.0, PI)


func _torre() -> void:
	var ladrillo := "#93513f"
	# Por fuera, un basamento de sillería y el fuste de ladrillo. Por dentro, tres pisos según sus ventanas.
	_cuerpo(Vector3(0, 0.3, 0), Vector3(3.2, 1.2, 3.2), "#807a70", Casa.Textura.SILLERIA, true, 0)
	_cuerpo(Vector3(0, 1.5, 0), Vector3(3.0, 4.4, 3.0), ladrillo, Casa.Textura.LADRILLO, true, 1)
	_estancia("bajos", 0, Vector3(0, 0.3, 0), Vector3(3.2, 2.0, 3.2), ladrillo, Casa.Textura.LADRILLO, "plano", 0.0, {}, false)
	_estancia("piso", 1, Vector3(0, 2.3, 0), Vector3(3.0, 2.0, 3.0), ladrillo, Casa.Textura.LADRILLO, "plano", 0.0, {}, false)
	_estancia("campanario", 2, Vector3(0, 4.3, 0), Vector3(3.0, 1.6, 3.0), ladrillo, Casa.Textura.LADRILLO, "cuatro_aguas", 2.6, {}, false)
	_puerta(Vector3(0, 0.3, 1.6), "#3d2a22", 0)
	_ventana(Vector3(0.0, 3.0, 1.5), 0.0, false, 1)
	_ventana(Vector3(0.0, 4.8, 1.5), 0.0, habitada, 2)
	_ventana(Vector3(1.5, 3.8, 0.0), PI / 2, false, 1)
	_escalera(0, 1, Vector3(-1.1, 0.3, -1.3), 0.0, 0.8, 2.5)
	_escalera(1, 2, Vector3(-1.2, 2.3, -1.1), PI / 2, 0.8, 2.5)


func _paja() -> void:
	# El tejado son dos faldones, uno sobre otro: `alto_techo` es el de abajo.
	_estancia("choza", 0, Vector3(0, 0.3, 0), Vector3(4.2, 1.6, 3.4), "#b08a66", Casa.Textura.CAL, "cuatro_aguas", 1.7, {cumbrera = 1.8})
	_puerta(Vector3(-0.7, 0.3, 1.7), "#4a3426", 0, 1.35)
	_ventana(Vector3(1.0, 1.15, 1.7), 0.0, habitada, 0)


func _granero() -> void:
	var tabla := "#8a3f34"
	var perfil: Array[Vector2] = [Vector2(-2.6, 2.8), Vector2(-1.7, 4.3), Vector2(0, 5.0), Vector2(1.7, 4.3), Vector2(2.6, 2.8)]
	_estancia("nave", 0, Vector3(0, 0.3, 0), Vector3(4.6, 2.6, 5.2), tabla, Casa.Textura.TABLAS, "plano", 0.0)
	# El pajar es lo que queda bajo el tejado quebrado, sobre la nave.
	_estancia("pajar", 1, Vector3(0, 2.9, 0), Vector3(4.6, 2.1, 5.2), tabla, Casa.Textura.TABLAS, "quebrado", 2.1, {perfil = perfil}, false)
	# El portón doble es una puerta de 2,9 m.
	_puerta(Vector3(0, 0.3, 2.6), "#6b3029", 0, 2.2, 2.9)
	_ventana(Vector3(0, 3.6, 2.6), 0.0, habitada, 1)
	_escalera(0, 1, Vector3(-1.8, 0.3, -2.3), 0.0, 0.8, 3.25)


func _horreo() -> void:
	_estancia("troje", 0, Vector3(0, 1.45, 0), Vector3(4.6, 1.7, 2.4), "#8b6a48", Casa.Textura.TABLAS, "dos_aguas", 1.2)
	_puerta(Vector3(0, 1.45, 1.2), "#4a3426", 0, 1.4)
	_ventana(Vector3(-1.4, 2.35, 1.2), 0.0, habitada, 0)


# --- Piezas

## Añade una estancia y, salvo que se diga, el sólido que la dibuja. Devuelve su índice.
func _estancia(nombre: String, piso: int, pie: Vector3, tam: Vector3, muro: String, textura: int, techo: String, alto_techo: float, extra := {}, con_cuerpo := true) -> int:
	var e := {
		nombre = nombre, piso = piso, pie = pie, tam = tam, muro = muro, textura = textura,
		choca = extra.get("choca", true), techo = techo, alto_techo = alto_techo,
		de_frente = extra.get("de_frente", false), cumbrera = extra.get("cumbrera", 0.0),
		perfil = extra.get("perfil", [] as Array[Vector2]),
	}
	estancias.append(e)
	if con_cuerpo:
		_cuerpo(pie, tam, muro, textura, e.choca, estancias.size() - 1)
	return estancias.size() - 1


func _cuerpo(pie: Vector3, tam: Vector3, color: String, textura: int, choca: bool, estancia: int) -> void:
	cuerpos.append({pie = pie, tam = tam, color = color, textura = textura, choca = choca, estancia = estancia})


func _puerta(pie: Vector3, color: String, estancia: int, alto := 1.7, ancho := 1.15) -> void:
	puertas.append({pie = pie, alto = alto, ancho = ancho, color = color, giro = 0.0, estancia = estancia})


func _ventana(centro: Vector3, giro: float, encendida: bool, estancia: int, hojas := "#4f6650") -> void:
	ventanas.append({centro = centro, giro = giro, encendida = encendida, hojas = hojas, estancia = estancia})


func _chimenea(pie: Vector3, alto: float, color: String, estancia: int) -> void:
	chimeneas.append({pie = pie, alto = alto, color = color, estancia = estancia})


func _paso(a: int, b: int, centro: Vector3, ancho: float, giro: float) -> void:
	pasos.append({a = a, b = b, centro = centro, ancho = ancho, giro = giro})


func _escalera(de_piso: int, a_piso: int, pie: Vector3, giro: float, ancho: float, largo: float) -> void:
	escaleras.append({de = de_piso, a = a_piso, pie = pie, giro = giro, ancho = ancho, largo = largo})
