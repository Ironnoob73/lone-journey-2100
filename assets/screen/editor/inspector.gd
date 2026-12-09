class_name InspectorPanel
extends VBoxContainer

@onready var no_obj_note: Label = $NoObjNote
@onready var obj_info: HBoxContainer = $ObjInfo
@onready var obj_name: LineEdit = $ObjInfo/Texts/Name
@onready var obj_class: Label = $ObjInfo/Texts/Class
@onready var scroll_container: ScrollContainer = $Scroll

@onready var position_panel: Vector3EditorPanel = $Scroll/Margin/PropertiesList/Position

var _selected_object: Node3D

func _ready() -> void:
	obj_info.hide()
	scroll_container.hide()
	
	
func select_an_object(obj: Node3D) -> void:
	if not obj is Node3D:
		no_obj_note.show()
		obj_info.hide()
		scroll_container.hide()
		return
		
	no_obj_note.hide()
	_selected_object = obj
	obj_info.show()
	scroll_container.show()
	
	obj_name.text = obj.name
	obj_class.text = obj.to_string().split(":")[1]
	
	position_panel.data(obj.position)
	position_panel.setting_vector.connect(obj.set_position)


func _on_name_text_submitted(new_text: String) -> void:
	_selected_object.name = new_text
