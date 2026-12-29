@tool
class_name Medio
extends Resource
## Una imagen o un vídeo que se enseña sobre el juego, a pantalla completa o en un sitio de la pantalla.
## Se pone en la lista `medios` de un `Plano`, o se enseña desde código con `Medios.mostrar(medio)`.

enum Sitio {
	PANTALLA_COMPLETA,
	CENTRO,
	ARRIBA_IZQUIERDA,
	ARRIBA,
	ARRIBA_DERECHA,
	IZQUIERDA,
	DERECHA,
	ABAJO_IZQUIERDA,
	ABAJO,
	ABAJO_DERECHA, ## Aquí sale también la viñeta del diálogo, que lo tapa.
	LIBRE, ## Donde diga `posicion`.
}

enum Ajuste {
	CUBRIR, ## Llena la pantalla y recorta lo que sobre.
	CABER, ## Se ve entera, con `fondo` en lo que falte.
}

@export var imagen: Texture2D
## Un .ogv, el único vídeo que lee Godot. Un MP4 se convierte con «node herramientas/juego.mjs video». Si hay vídeo, no se usa `imagen`.
@export var video: VideoStream

@export_group("Dónde")
@export var sitio := Sitio.PANTALLA_COMPLETA
## Solo a pantalla completa.
@export var ajuste := Ajuste.CUBRIR
## Solo a pantalla completa con CABER, o si la imagen es transparente.
@export var fondo := Color.BLACK
## Alto, como fracción del alto de la pantalla. No vale a pantalla completa.
@export_range(0.05, 1.0, 0.01) var tamano := 0.4
## Solo en LIBRE: dónde va el centro. (0, 0) es arriba a la izquierda y (1, 1), abajo a la derecha.
@export var posicion := Vector2(0.5, 0.5)

@export_group("Cuándo")
## Segundos desde que empieza el plano hasta que aparece.
@export_range(0.0, 30.0, 0.1, "or_greater") var retraso := 0.0
## Lo que tarda en aparecer y en irse. 0: de golpe.
@export_range(0.0, 10.0, 0.1, "or_greater") var fundido := 0.4
## Cuántos planos se queda, contando este. 0: hasta el final de la cutscene.
@export_range(0, 20, 1, "or_greater") var planos := 1

@export_group("Movimiento")
## Aumento al aparecer. 1 es sin aumento; se recorta por su propio borde.
@export_range(1.0, 4.0, 0.01, "or_greater") var zoom_desde := 1.0
## Aumento al que llega. Distinto de `zoom_desde`, la imagen se acerca o se aleja despacio.
@export_range(1.0, 4.0, 0.01, "or_greater") var zoom_hasta := 1.0
## Segundos que tarda el zoom.
@export_range(0.1, 60.0, 0.1, "or_greater") var zoom_segundos := 6.0

@export_group("Vídeo")
## Vuelve a empezar al acabar. Con esto, el plano no lo espera.
@export var bucle := false
## El plano no acaba hasta que acaba el vídeo.
@export var esperar_al_video := true
@export_range(-60.0, 12.0, 0.5) var volumen_db := 0.0


func a_pantalla_completa() -> bool:
	return sitio == Sitio.PANTALLA_COMPLETA
