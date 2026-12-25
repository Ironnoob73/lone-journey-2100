class_name TextInput
extends Button

signal text_submit(str_out: String)

const TEXT_INPUT_SCREEN = preload("res://assets/screen/input/text_input_screen.tscn")

@export var required: TextInputScreen.Require

func _on_pressed() -> void:
	Global.interface.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var tis: TextInputScreen = TEXT_INPUT_SCREEN.instantiate()
	tis.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	tis.text_hold = text
	tis.required = required
	Global.get_screen_view().add_child(tis)
	tis.init_text()
	tis.button_cancel.grab_focus()
	tis.refresh_cursor_pos()
	tis.confirm_text.connect(_set_text)


func _set_text(str_in: String) -> void:
	text = str_in
	text_submit.emit(str_in)
