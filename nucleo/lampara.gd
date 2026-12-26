class_name Lampara
extends OmniLight3D
## Luz con halo. La fuerza final la pone el estilo: aquí la energía es relativa.

@export var parpadea := false
@export var halo := 1.0


func _ready() -> void:
	set_meta("halo", halo)


func _process(_delta: float) -> void:
	if parpadea:
		var t := Time.get_ticks_msec() / 1000.0
		set_meta("parpadeo", 0.93 + 0.07 * sin(t * 17.0) * sin(t * 5.3))
