@tool
class_name Vector3EditorPanel
extends VBoxContainer

@onready var title: Label = $Title
@onready var x_spin: SpinBox = $XSpin
@onready var y_spin: SpinBox = $YSpin
@onready var z_spin: SpinBox = $ZSpin

@export var panel_title: String = "":
	set(string):
		if string == null:
			string = ""
		panel_title = string
		if Engine.is_editor_hint():
			title.text = string
		
signal setting_vector(vec: Vector3)


func _ready() -> void:
	set_title(panel_title)


func set_title(string: String) -> void:
	title.text = string


func data(vec: Vector3) -> void:
	x_spin.set_value_no_signal(vec.x)
	if get_viewport().gui_get_focus_owner() == x_spin.get_line_edit():
		x_spin.get_line_edit().text = str(vec.x)
	y_spin.set_value_no_signal(vec.y)
	if get_viewport().gui_get_focus_owner() == y_spin.get_line_edit():
		y_spin.get_line_edit().text = str(vec.y)
	z_spin.set_value_no_signal(vec.z)
	if get_viewport().gui_get_focus_owner() == z_spin.get_line_edit():
		z_spin.get_line_edit().text = str(vec.z)


func _on_value_changed(_value: float) -> void:
	setting_vector.emit(Vector3(x_spin.value, y_spin.value, z_spin.value))
