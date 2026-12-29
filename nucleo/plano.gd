@tool
class_name Plano
extends Resource
## Un plano de una cutscene: dónde se pone la cámara, a qué mira, cuánto dura y qué pasa mientras tanto.
## Los planos se ponen en la lista `planos` de una `Cinematica` y se ejecutan en orden.
## Los nombres de nodo se buscan en la escena del juego (el primero que se llame así).

enum Tipo {
	ISO, ## La vista normal del juego (isométrica), con otro encuadre.
	LIBRE, ## Cámara en perspectiva puesta en un sitio, mirando a otro.
	OJOS, ## Desde los ojos de un personaje. Se esconde su modelo mientras mira.
}

enum Curva {
	LINEAL, ## Velocidad constante.
	SUAVE, ## Arranca y frena despacio. Lo normal.
	ARRANQUE, ## Arranca despacio y acaba deprisa.
	FRENADO, ## Arranca deprisa y frena despacio.
}

## Qué cámara se usa en este plano.
@export var tipo := Tipo.ISO

@export_group("A qué mira")
## Nombre de un nodo de la escena. Vacío: sigue mirando lo de antes (si no hay `punto`).
@export var objetivo := ""
## Punto del mundo al que mirar, si no hay `objetivo`. (0, 0, 0) cuenta como «sin punto».
@export var punto := Vector3.ZERO
## Se suma al sitio al que mira, en metros del mundo.
@export var desplazar := Vector3.ZERO
## El objetivo se mueve y la cámara lo sigue durante todo el plano. Si no, mira donde estaba al empezar.
@export var seguir := false

@export_group("Isométrica")
## Metros de alto que se ven. 0: no cambia. Aquí no valen los límites de zoom del jugador.
@export_range(0.0, 60.0, 0.5, "or_greater") var metros := 0.0
## Grados de giro extra sobre el estilo. 0 es el giro normal.
@export_range(-180.0, 180.0, 1.0, "or_less", "or_greater") var giro := 0.0
## Grados de inclinación extra sobre el estilo. 0 es la normal.
@export_range(-60.0, 60.0, 1.0, "or_less", "or_greater") var inclinacion := 0.0

@export_group("Libre y ojos")
## LIBRE: nodo donde está la cámara (un Marker3D, por ejemplo). OJOS: nodo del personaje que mira; vacío es el protagonista.
@export var desde := ""
## LIBRE: sitio de la cámara si no hay `desde`. (0, 0, 0) cuenta como «sin punto». Si no hay ninguno, se queda donde estaba.
@export var desde_punto := Vector3.ZERO
## Campo de visión vertical, en grados.
@export_range(10.0, 120.0, 1.0) var campo := 50.0
## Grados que gira la cámara alrededor de lo que mira durante el plano. Solo en LIBRE.
@export_range(-720.0, 720.0, 1.0, "or_less", "or_greater") var orbita := 0.0

@export_group("Tiempo")
## Lo que tarda la cámara en llegar de donde estaba a este plano.
@export_range(0.0, 30.0, 0.1, "or_greater") var segundos := 2.0
## Salta sin transición.
@export var corte := false
## Cómo acelera la cámara durante el movimiento.
@export var curva := Curva.SUAVE
## Segundos que se queda quieto al acabar, antes del plano siguiente.
@export_range(0.0, 30.0, 0.1, "or_greater") var espera := 0.0

@export_group("Diálogo")
## Si hay líneas, se abren en la viñeta y el plano no acaba hasta que se cierra.
## Una línea puede empezar por el ánimo con que se dice: «[asustado] Ha sonado.»
@export_multiline var lineas := PackedStringArray()
## Quién habla. Vacío: el nombre del Interactor.
@export var nombre := ""

@export_group("Imágenes y vídeos")
## Lo que se enseña sobre el juego en este plano, a pantalla completa o en un sitio. El último queda encima.
@export var medios: Array[Medio] = []

@export_group("Personaje")
## Gesto del protagonista al empezar el plano (uno de `Caminante.gestos()`). Vacío: ninguno.
@export var gesto := ""
## Nodo al que camina el protagonista. El plano no acaba hasta que llega. Vacío: se queda.
@export var caminar_hasta := ""
## Camina deprisa.
@export var correr := false
