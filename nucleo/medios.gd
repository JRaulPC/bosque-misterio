class_name Medios
extends CanvasLayer
## Enseña `Medio`s (imágenes y vídeos) sobre el juego. Cada `Cinematica` lleva el suyo; fuera de una cutscene
## basta un nodo con este guion:
##
##   $Medios.mostrar(medio)
##   $Medios.quitar()
##
## Va por encima de las franjas de cine y del fundido (19) y por debajo de la viñeta (20): el texto siempre se lee.

const REFERENCIA := 720.0
const MARGEN := 28.0

class Puesto:
	var medio: Medio
	var raiz: Control
	var marco: Control
	var contenido: Control
	var video: VideoStreamPlayer
	var t := 0.0
	var quedan := 1
	var acabado := false
	## Segundos hasta empezar a irse; negativo, se queda.
	var irse := -1.0

var _puestos: Array[Puesto] = []


func _init() -> void:
	layer = 19


func mostrar(medio: Medio) -> void:
	if medio == null or (medio.imagen == null and medio.video == null):
		push_warning("Medios: falta la imagen o el vídeo.")
		return
	var p := Puesto.new()
	p.medio = medio
	p.quedan = medio.planos
	p.raiz = Control.new()
	p.raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.raiz.modulate.a = 0.0
	if medio.a_pantalla_completa():
		var fondo := ColorRect.new()
		fondo.color = medio.fondo
		fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.raiz.add_child(fondo)
	p.marco = Control.new()
	p.marco.clip_contents = true
	p.raiz.add_child(p.marco)
	if medio.video:
		p.video = VideoStreamPlayer.new()
		p.video.stream = medio.video
		p.video.expand = true
		p.video.loop = medio.bucle
		p.video.volume_db = medio.volumen_db
		p.video.finished.connect(func() -> void: p.acabado = true)
		p.contenido = p.video
	else:
		var foto := TextureRect.new()
		foto.texture = medio.imagen
		foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		foto.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		p.contenido = foto
	p.marco.add_child(p.contenido)
	for c: Control in [p.raiz, p.marco, p.contenido]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p.raiz)
	_puestos.append(p)
	_poner(p, 0.0)


## Empieza un plano: se van los que ya han cumplido y entran los nuevos. Si uno nuevo es a pantalla completa, los
## viejos esperan debajo a que haya aparecido, para que entre una imagen y otra no asome el juego.
func plano(nuevos: Array[Medio]) -> void:
	var espera := 0.0
	for m in nuevos:
		if m and (m.imagen or m.video) and m.a_pantalla_completa():
			espera = maxf(espera, m.retraso + m.fundido)
	for p in _puestos:
		if p.irse < 0.0 and p.medio.planos > 0:
			p.quedan -= 1
			if p.quedan <= 0:
				p.irse = espera
	for m in nuevos:
		mostrar(m)


## Se van todos, cada uno con su fundido, o de golpe.
func quitar(de_golpe := false) -> void:
	for p in _puestos:
		p.irse = 0.0
		if de_golpe:
			p.raiz.queue_free()
	if de_golpe:
		_puestos.clear()


## Hay un vídeo al que esperar.
func ocupado() -> bool:
	for p in _puestos:
		if p.video and p.irse < 0.0 and p.medio.esperar_al_video and not p.medio.bucle and not p.acabado:
			return true
	return false


func _process(delta: float) -> void:
	for p: Puesto in _puestos.duplicate():
		_poner(p, delta)


func _poner(p: Puesto, delta: float) -> void:
	var m := p.medio
	p.t += delta
	var visto := p.t - m.retraso
	if p.irse > 0.0:
		p.irse = maxf(0.0, p.irse - delta)
	elif p.irse == 0.0:
		p.raiz.modulate.a = move_toward(p.raiz.modulate.a, 0.0, delta / m.fundido if m.fundido > 0.0 else 1.0)
		if p.video:
			p.video.volume_db = m.volumen_db + linear_to_db(maxf(p.raiz.modulate.a, 0.001))
		if p.raiz.modulate.a <= 0.0:
			p.raiz.queue_free()
			_puestos.erase(p)
			return
	if p.irse != 0.0 and visto >= 0.0:
		p.raiz.modulate.a = 1.0 if m.fundido <= 0.0 else clampf(visto / m.fundido, 0.0, 1.0)
	if p.video and visto >= 0.0 and not p.acabado and not p.video.is_playing():
		p.video.play()
		if not p.video.is_playing():
			push_warning("Medios: no se puede reproducir %s." % m.video.resource_path)
			p.acabado = true # que la cutscene no se quede esperando
	_colocar(p, maxf(visto, 0.0))


## Se calcula en cada cuadro: la ventana puede cambiar, y el tamaño de un vídeo no se sabe hasta que empieza.
func _colocar(p: Puesto, visto: float) -> void:
	var m := p.medio
	var pantalla := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1280, 720)
	var tam := Vector2(16, 9)
	var tex: Texture2D = p.video.get_video_texture() if p.video else m.imagen
	if tex and tex.get_width() > 0 and tex.get_height() > 0:
		tam = tex.get_size()
	var hueco := pantalla
	if not m.a_pantalla_completa():
		var alto := pantalla.y * m.tamano
		hueco = tam * minf(alto / tam.y, pantalla.x / tam.x)
	var x := pantalla / tam if m.a_pantalla_completa() else hueco / tam
	var escala := maxf(x.x, x.y) if m.a_pantalla_completa() and m.ajuste == Medio.Ajuste.CUBRIR else minf(x.x, x.y)
	p.marco.size = hueco
	p.marco.position = _esquina(m, hueco, pantalla).round()
	var zoom := lerpf(m.zoom_desde, m.zoom_hasta, smoothstep(0.0, 1.0, visto / maxf(m.zoom_segundos, 0.01)))
	p.contenido.size = tam * escala * zoom
	p.contenido.position = (hueco - p.contenido.size) / 2.0


func _esquina(m: Medio, hueco: Vector2, pantalla: Vector2) -> Vector2:
	if m.a_pantalla_completa():
		return Vector2.ZERO
	if m.sitio == Medio.Sitio.LIBRE:
		return pantalla * m.posicion - hueco / 2.0
	var margen := Vector2.ONE * MARGEN * pantalla.y / REFERENCIA
	var libre := pantalla - hueco - margen * 2.0
	var f := Vector2(0.5, 0.5)
	match m.sitio:
		Medio.Sitio.ARRIBA_IZQUIERDA: f = Vector2(0, 0)
		Medio.Sitio.ARRIBA: f = Vector2(0.5, 0)
		Medio.Sitio.ARRIBA_DERECHA: f = Vector2(1, 0)
		Medio.Sitio.IZQUIERDA: f = Vector2(0, 0.5)
		Medio.Sitio.DERECHA: f = Vector2(1, 0.5)
		Medio.Sitio.ABAJO_IZQUIERDA: f = Vector2(0, 1)
		Medio.Sitio.ABAJO: f = Vector2(0.5, 1)
		Medio.Sitio.ABAJO_DERECHA: f = Vector2(1, 1)
	return margen + libre * f
