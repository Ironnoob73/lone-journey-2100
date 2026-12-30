class_name InspectorPanel
extends VBoxContainer

@onready var no_obj_note: Label = $NoObjNote
@onready var obj_info: HBoxContainer = $ObjInfo
@onready var obj_name: TextInput = $ObjInfo/Texts/TextInput
@onready var obj_class: Label = $ObjInfo/Texts/Class
@onready var scroll_container: ScrollContainer = $Scroll

@onready var position_panel: Vector3EditorPanel = $Scroll/Margin/PropertiesList/Position
@onready var size_panel: Vector3EditorPanel = $Scroll/Margin/PropertiesList/Size
@onready var bevel_panel: VBoxContainer = $Scroll/Margin/PropertiesList/Bevel
@onready var bevel_distance_input: NumberInput = $Scroll/Margin/PropertiesList/Bevel/Distance
@onready var bevel_step_input: NumberInput = $Scroll/Margin/PropertiesList/Bevel/Step

var _selected_object: Node3D

func _ready() -> void:
	obj_info.hide()
	scroll_container.hide()
	

func _on_mb_add_tex_test_pressed() -> void:
	if _selected_object is MultiBlock:
		var m_block: MultiBlock = _selected_object
		#m_block.set_tile_material(MultiBlock.Face.POS_Y, Vector2(0,0), preload("uid://rrwx7jdexeyt"))


func _on_text_input_text_submit(new_text: String) -> void:
	Global.undo_redo.create_action("set_obj_name")
	Global.undo_redo.add_do_property(_selected_object, "name", new_text)
	Global.undo_redo.add_do_method(refresh_panel)
	Global.undo_redo.add_undo_property(_selected_object, "name", _selected_object.name)
	Global.undo_redo.add_undo_method(refresh_panel)
	Global.undo_redo.commit_action()
	
	
func select_an_object(obj: Node3D) -> void:
	if is_instance_valid(_selected_object) and _selected_object.has_method("set_outline"):
		_selected_object.call("set_outline", false)
	
	ExtendedMath.signal_disconnect_all(position_panel.setting_vector)
	ExtendedMath.signal_disconnect_all(size_panel.setting_vector)
	ExtendedMath.signal_disconnect_all(bevel_distance_input.value_submit)
	ExtendedMath.signal_disconnect_all(bevel_step_input.value_submit)
	
	if not obj is Node3D:
		_selected_object = null
		no_obj_select()
		return
		
	no_obj_note.hide()
	_selected_object = obj
	obj_info.show()
	scroll_container.show()
	
	if _selected_object.has_method("set_outline"):
		_selected_object.call("set_outline", true)
		
	refresh_panel()


func refresh_panel() -> void:
	if not is_instance_valid(_selected_object) or _selected_object.get_parent() == null:
		no_obj_select()
		return
		
	obj_name.text = _selected_object.name
	obj_class.text = _selected_object.to_string().split(":")[1]

	position_panel.data(_selected_object.position)
	if not position_panel.setting_vector.is_connected(move_object):
		position_panel.setting_vector.connect(move_object)
	
	if _selected_object is MultiBlock:
		var multi_block: MultiBlock = _selected_object
		size_panel.show()
		size_panel.data(multi_block.size)
		if not size_panel.setting_vector.is_connected(set_object_size):
			size_panel.setting_vector.connect(set_object_size)
		bevel_panel.show()
		bevel_distance_input.value = multi_block.bevel_distance
		ExtendedMath.signal_disconnect_all(bevel_distance_input.value_submit)
		bevel_distance_input.value_submit.connect(
			func (val: float) -> void:
				Global.undo_redo.create_action("set_multi_block_bevel_dis")
				Global.undo_redo.add_do_property(multi_block, "bevel_distance", val)
				Global.undo_redo.add_undo_property(multi_block, "bevel_distance", multi_block.bevel_distance)
				Global.undo_redo.commit_action()
		)
		bevel_step_input.value = multi_block.bevel_steps
		ExtendedMath.signal_disconnect_all(bevel_step_input.value_submit)
		bevel_step_input.value_submit.connect(
			func (val: float) -> void:
				Global.undo_redo.create_action("set_multi_block_bevel_steps")
				Global.undo_redo.add_do_property(multi_block, "bevel_steps", val)
				Global.undo_redo.add_undo_property(multi_block, "bevel_steps", multi_block.bevel_steps)
				Global.undo_redo.commit_action()
		)
	else:
		size_panel.hide()
		bevel_panel.hide()


func no_obj_select() -> void:
	no_obj_note.show()
	obj_info.hide()
	scroll_container.hide()


func move_object(vec: Vector3) -> void:
	if _selected_object == null or not _selected_object.get_parent():
		refresh_panel()
		return
	Global.undo_redo.create_action("set_obj_pos")
	Global.undo_redo.add_do_property(_selected_object, "position", vec)
	Global.undo_redo.add_undo_property(_selected_object, "position", _selected_object.position)
	Global.undo_redo.commit_action()
	
	
func set_object_size(vec: Vector3) -> void:
	if _selected_object == null or not _selected_object.get_parent():
		refresh_panel()
		return
	Global.undo_redo.create_action("set_obj_size")
	if _selected_object is MultiBlock:
		var m_block: MultiBlock = _selected_object
		Global.undo_redo.add_do_property(m_block, "size", vec)
		Global.undo_redo.add_undo_property(m_block, "size", m_block.size)
	Global.undo_redo.commit_action()
