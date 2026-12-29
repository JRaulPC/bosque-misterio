extends SceneTree
## Enseña los cuadros de un vídeo, uno por fotograma, mientras Godot lo graba en .ogv. Lo lanza «juego.mjs video».

var _dir: String
var _cuadros: int
var _i := 0
var _foto := TextureRect.new()


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	_cuadros = int(a[1])
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_foto.set_anchors_preset(Control.PRESET_FULL_RECT)
	_foto.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(_foto)
	if FileAccess.file_exists(_dir + "/sonido.wav"):
		var voz := AudioStreamPlayer.new()
		voz.stream = AudioStreamWAV.load_from_file(_dir + "/sonido.wav")
		root.add_child(voz)
		voz.play.call_deferred()


func _process(_delta: float) -> bool:
	_i += 1
	if _i > _cuadros:
		return true
	_foto.texture = ImageTexture.create_from_image(Image.load_from_file("%s/%06d.jpg" % [_dir, _i]))
	return false
