@tool
class_name Vector3EditorPanel
extends VBoxContainer

@onready var title: Label = $Title
@onready var x_spin: SpinBox = $XSpin
@onready var y_spin: SpinBox = $YSpin
@onready var z_spin: SpinBox = $ZSpin

@export var panel_title: String = "":
	set(string):
		panel_title = string
		if Engine.is_editor_hint():
			title.text = string
		
signal setting_vector(vec: Vector3)


func _ready() -> void:
	set_title(panel_title)


func set_title(string: String) -> void:
	title.text = string


func data(vec: Vector3) -> void:
	x_spin.value = vec.x
	y_spin.value = vec.y
	z_spin.value = vec.z


func _on_value_changed(_value: float) -> void:
	setting_vector.emit(Vector3(x_spin.value, y_spin.value, z_spin.value))
