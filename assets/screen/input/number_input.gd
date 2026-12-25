@tool
class_name NumberInput
extends HBoxContainer

const NUMBER_INPUT_SCREEN: Resource = preload("res://assets/screen/input/number_input_screen.tscn")

@export var is_float: bool = true:
	set(boolean):
		is_float = boolean
		refresh()
@export var prefix: String = "":
	set(pre):
		prefix = pre
		refresh()
@export var value: float = 0:
	set(val):
		value = val
		refresh()
		
@onready var pre_label: Label = $Name
@onready var edit: Button = $Edit
@onready var add: Button = $Add
@onready var minus: Button = $Minus

signal value_submit(val: float)


func _on_edit_pressed() -> void:
	Global.interface.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var nis: NumberInputScreen = NUMBER_INPUT_SCREEN.instantiate()
	nis.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	nis.is_float = is_float
	nis.value = value
	Global.get_screen_view().add_child(nis)
	nis.init_value()
	nis.button_cancel.grab_focus()
	nis.refresh_cursor_pos()
	nis.confirm_value.connect(_set_value)


func _set_value(val: float) -> void:
	value = val
	value_submit.emit(val)


func _on_add_pressed() -> void:
	value += 1
	value_submit.emit(value)


func _on_minus_pressed() -> void:
	value -= 1
	value_submit.emit(value)


func refresh() -> void:
	if pre_label:
		if prefix == "":
			pre_label.hide()
		else:
			pre_label.show()
			pre_label.text = prefix
	if edit:
		edit.text = str(value) if is_float else ("%d" % value)
