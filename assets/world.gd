class_name World
extends Node3D

@export var scene_data: SceneDataResource

@onready var player: Player

@onready var demo: Node3D = $Demo

var player_class: PackedScene = preload("res://assets/player/player.tscn")

var is_in_editor: bool = false
## 当前场景文件的路径；为空表示尚未保存过（此时“保存场景”会走“另存为”）。
## 注意不能叫 scene_file_path：Node3D 已有同名原生属性。
var current_scene_path: String = ""


func _ready() -> void:
	if scene_data == null:
		scene_data = SceneDataResource.new_scene()
	if not Global.undo_redo.version_changed.is_connected(_on_undo_redo_version_changed):
		Global.undo_redo.version_changed.connect(_on_undo_redo_version_changed)
	sync_scene_data()


func _on_undo_redo_version_changed() -> void:
	# 放置、移除以及属性编辑都经过 UndoRedo；提交、撤销或重做后同步场景数据。
	sync_scene_data()

func add_player() -> void:
	player = player_class.instantiate()
	add_child(player)


func remove_player() -> void:
	player.queue_free()


## 将场景数据导入世界：清空当前地图对象，再按数据重建大型方块。
func import_scene(scene_data_in: SceneDataResource) -> void:
	var incoming: SceneDataResource = scene_data_in
	if incoming == null:
		incoming = SceneDataResource.new_scene()
	# 先复制记录：下面 clear_history() 可能触发同步，清空 incoming 自己的数组。
	var incoming_blocks: Array = incoming.multi_block_layer_data.duplicate()
	for child: Node in demo.get_children():
		# 必须立即 remove_child：queue_free 要到帧末才生效，期间会与新对象重名。
		demo.remove_child(child)
		child.queue_free()
	Global.undo_redo.clear_history()
	scene_data = incoming
	scene_data.multi_block_layer_data.clear()
	for block_data: Variant in incoming_blocks:
		if not block_data is MultiBlockDataResource:
			continue
		var block: MultiBlock = _create_multi_block(block_data)
		demo.add_child(block, true)
		# 重名时 add_child 会自动加后缀，把实际名称写回数据。
		block_data.obj_name = String(block.name)
		scene_data.multi_block_layer_data.append(block_data)
	current_scene_path = ""


## 用当前世界中的大型方块刷新 scene_data（其他地图对象暂不保存）。
func sync_scene_data() -> void:
	if scene_data == null:
		scene_data = SceneDataResource.new_scene()
	scene_data.multi_block_layer_data.clear()
	for child: Node in demo.get_children():
		if child is MultiBlock and not child.is_queued_for_deletion():
			scene_data.multi_block_layer_data.append(_multi_block_to_data(child))


## 把当前场景保存为单个 JSON 文件，并更新后续“保存场景”使用的路径。
func save_scene_to_file(path: String) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	sync_scene_data()
	var save_error := scene_data.save_to_file(path)
	if save_error != OK:
		return save_error
	current_scene_path = path
	return OK


## 读取 JSON 场景文件并替换当前世界内容；读取失败时当前场景保持不变。
func load_scene_from_file(path: String) -> Error:
	if not FileAccess.file_exists(path):
		push_error("World: 场景文件不存在：%s" % path)
		return ERR_FILE_NOT_FOUND
	var loaded := SceneDataResource.load_from_file(path)
	if loaded == null:
		return ERR_PARSE_ERROR
	import_scene(loaded)
	current_scene_path = path
	return OK


func _create_multi_block(block_data: MultiBlockDataResource) -> MultiBlock:
	var block := MultiBlock.new()
	var requested_name := block_data.obj_name.validate_node_name()
	block.name = requested_name if not requested_name.is_empty() else "MultiBlock"
	block.bevel_distance = block_data.bevel_distance
	block.bevel_steps = block_data.bevel_steps
	block.size = block_data.size
	block.position = Vector3(block_data.position)
	block.material = block_data.material
	block.tile_materials = block_data.tile_materials.duplicate()
	return block


func _multi_block_to_data(block: MultiBlock) -> MultiBlockDataResource:
	var block_data := MultiBlockDataResource.new()
	var block_name := String(block.name).validate_node_name()
	if block_name.is_empty():
		block_name = "MultiBlock"
	if block_name != String(block.name):
		# Godot 自动生成的名字含有节点名不允许的字符（如 @StaticBody3D@3），
		# 直接保存会在读取时被改写；这里先规范化为合法名字。
		block.name = block_name
		block_name = String(block.name)
	block_data.obj_name = block_name
	block_data.position = Vector3i(block.position)
	block_data.size = block.size
	block_data.bevel_distance = block.bevel_distance
	block_data.bevel_steps = block.bevel_steps
	block_data.material = block.material
	block_data.tile_materials = block.tile_materials.duplicate()
	return block_data


func operate_object_process(operate: EditorOperate) -> void:
	match operate.layer:
		PalettePanel.MapLayer.MULTI_BLOCK:
			match operate.action:
				PalettePanel.ToolMode.HAMMER:
					var block: MultiBlock = set_multi_block(operate.pos)
					if operate.material:
						block.material = operate.material
				PalettePanel.ToolMode.PICKAXE:
					if operate.obj is MultiBlock:
						remove_obj(operate.obj)
		PalettePanel.MapLayer.SINGLE_BLOCK:
			match operate.action:
				PalettePanel.ToolMode.HAMMER:
					set_single_block(operate.pos)
				PalettePanel.ToolMode.PICKAXE:
					if operate.obj is CSGBox3D:
						remove_obj(operate.obj)


func set_multi_block(pos: Vector3i) -> MultiBlock:
	var block: MultiBlock = MultiBlock.new()
	block.name = "MultiBlock"
	block.position = pos
	Global.undo_redo.create_action("set_multi_block")
	Global.undo_redo.add_do_method(demo.add_child.bind(block, true))
	Global.undo_redo.add_do_reference(block)
	Global.undo_redo.add_undo_method(demo.remove_child.bind(block))
	Global.undo_redo.commit_action()
	return block

func set_single_block(pos: Vector3i) -> void:
	var block: CSGBox3D = CSGBox3D.new()
	block.use_collision = true
	block.position = pos
	block.set_layer_mask_value(Layer3DName.BUILDING, true)
	block.set_collision_layer_value(Layer3DName.BUILDING, true)
	block.set_layer_mask_value(Layer3DName.EDITOR_SINGLE_BLOCK, true)
	block.set_collision_layer_value(Layer3DName.EDITOR_SINGLE_BLOCK, true)
	Global.undo_redo.create_action("set_single_block")
	Global.undo_redo.add_do_method(demo.add_child.bind(block))
	Global.undo_redo.add_do_reference(block)
	Global.undo_redo.add_undo_method(demo.remove_child.bind(block))
	Global.undo_redo.commit_action()
	

func remove_obj(obj: Object) -> void:
	Global.undo_redo.create_action("remove_multi_block")
	Global.undo_redo.add_do_method(demo.remove_child.bind(obj))
	Global.undo_redo.add_undo_method(demo.add_child.bind(obj, true))
	Global.undo_redo.add_undo_reference(obj)
	Global.undo_redo.commit_action()
