extends Node

var interface: PlayerController
var editor_interface: EditorMainInterface
var world: World

var undo_redo: UndoRedo = UndoRedo.new()

func viewport_has_focus() -> bool:
	return interface.viewport_container.has_focus()
