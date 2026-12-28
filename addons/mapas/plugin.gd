@tool
extends EditorPlugin
## Añade el panel «Mapa» al editor.

var _panel: Control


func _enter_tree() -> void:
	_panel = preload("res://addons/mapas/panel.gd").new()
	_panel.name = "Mapa"
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _panel)


func _exit_tree() -> void:
	remove_control_from_docks(_panel)
	_panel.queue_free()
