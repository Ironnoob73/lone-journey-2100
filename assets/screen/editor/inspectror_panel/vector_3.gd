@tool
class_name Vector3EditorPanel
extends VBoxContainer

@onready var title: RichTextLabel = $Title
@onready var number_input_x: NumberInput = $NumberInputX
@onready var number_input_y: NumberInput = $NumberInputY
@onready var number_input_z: NumberInput = $NumberInputZ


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
	number_input_x.value = vec.x
	number_input_y.value = vec.y
	number_input_z.value = vec.z


func _on_value_changed(_value: float) -> void:
	setting_vector.emit(Vector3(number_input_x.value, number_input_y.value, number_input_z.value))
