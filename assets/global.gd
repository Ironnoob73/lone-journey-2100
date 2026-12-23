extends Node

var interface: PlayerController
var editor_interface: EditorMainInterface
var world: World

var undo_redo: UndoRedo = UndoRedo.new()

func viewport_has_focus() -> bool:
	return interface.viewport_container.has_focus()


func get_screen_view() -> Node:
	if interface is DesktopController:
		var desktop_interface: DesktopController = Global.interface
		return desktop_interface.viewport_container
	else:
		return Global.interface
