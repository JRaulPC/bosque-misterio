@tool
class_name Mapa
extends Resource
## El terreno de un lugar como dato: una cuadrícula de casillas de 1 m, centrada en el origen.
## Cada capa se guarda por filas, de -x a +x y de -z a +z.

enum Suelo { HIERBA, PRADO, TIERRA, ORILLA, FONDO }
enum Planta { NADA, BOSQUE, CLARO, ORILLA, AGUA }

## Metros de lado.
@export var tamano := 0
@export var nivel_agua := 0.0
## Para las pequeñas irregularidades del suelo.
@export var semilla := 1
## Metros, en las esquinas de las casillas: (tamano + 1) por lado.
@export_storage var alturas := PackedFloat32Array()
## Un Suelo por casilla. Hay agua donde es FONDO y además queda por debajo del nivel.
@export_storage var suelo := PackedByteArray()
## Una Planta por casilla: qué se puede sembrar.
@export_storage var plantas := PackedByteArray()
## 1 donde se puede caminar. El agua corta el paso por sí sola.
@export_storage var paso := PackedByteArray()


func altura(x: float, z: float) -> float:
	var u := clampf(x + tamano / 2.0, 0.0, tamano - 0.001)
	var v := clampf(z + tamano / 2.0, 0.0, tamano - 0.001)
	var i := int(u)
	var j := int(v)
	var a := j * (tamano + 1) + i
	var b := a + tamano + 1
	return lerpf(lerpf(alturas[a], alturas[a + 1], u - i), lerpf(alturas[b], alturas[b + 1], u - i), v - j)


## Número de la casilla, o -1 fuera del mapa.
func casilla(x: float, z: float) -> int:
	var i := floori(x + tamano / 2.0)
	var j := floori(z + tamano / 2.0)
	return j * tamano + i if i >= 0 and j >= 0 and i < tamano and j < tamano else -1


## Esquina de una casilla, en metros.
func esquina(c: int) -> Vector2:
	return Vector2(c % tamano, floori(float(c) / tamano)) - Vector2.ONE * tamano / 2.0


func suelo_en(x: float, z: float) -> int:
	var c := casilla(x, z)
	return suelo[c] if c >= 0 else Suelo.HIERBA


func planta_en(x: float, z: float) -> int:
	var c := casilla(x, z)
	return plantas[c] if c >= 0 else Planta.NADA


func hay_agua(x: float, z: float) -> bool:
	return suelo_en(x, z) == Suelo.FONDO and altura(x, z) < nivel_agua + 0.03


func se_pasa(x: float, z: float) -> bool:
	var c := casilla(x, z)
	return c >= 0 and paso[c] == 1 and not hay_agua(x, z)
