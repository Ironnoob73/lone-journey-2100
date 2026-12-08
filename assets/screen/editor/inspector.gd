class_name InspectorPanel
extends VBoxContainer

@onready var no_obj_note: Label = $NoObjNote
@onready var obj_info: HBoxContainer = $ObjInfo
@onready var obj_name: LineEdit = $ObjInfo/Texts/Name
@onready var obj_class: Label = $ObjInfo/Texts/Class
@onready var scroll_container: ScrollContainer = $ScrollContainer

var _selected_object: Node3D

func _ready() -> void:
	obj_info.hide()
	scroll_container.hide()
	
	
func select_an_object(obj: Node3D) -> void:
	no_obj_note.hide()
	_selected_object = obj
	obj_info.show()
	scroll_container.show()
	
	obj_name.text = obj.name
	obj_class.text = obj.to_string()


func _on_name_text_submitted(new_text: String) -> void:
	_selected_object.name = new_text
