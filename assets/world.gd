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
	refresh_single_block_occlusion()


func _on_undo_redo_version_changed() -> void:
	# 放置、移除、笔刷以及属性编辑都经过 UndoRedo；提交、撤销或重做后同步场景数据，
	# 并重新计算独立方块之间的接触面剔除。
	sync_scene_data()
	refresh_single_block_occlusion()

func add_player() -> void:
	player = player_class.instantiate()
	add_child(player)


func remove_player() -> void:
	player.queue_free()


## 将场景数据导入世界：清空当前地图对象，再按数据重建大型方块与独立方块。
func import_scene(scene_data_in: SceneDataResource) -> void:
	var incoming: SceneDataResource = scene_data_in
	if incoming == null:
		incoming = SceneDataResource.new_scene()
	# 先复制记录：下面 clear_history() 可能触发同步，清空 incoming 自己的数组。
	var incoming_blocks: Array = incoming.multi_block_layer_data.duplicate()
	var incoming_single_blocks: Array = incoming.single_block_layer_data.duplicate()
	for child: Node in demo.get_children():
		# 必须立即 remove_child：queue_free 要到帧末才生效，期间会与新对象重名。
		demo.remove_child(child)
		child.queue_free()
	Global.undo_redo.clear_history()
	scene_data = incoming
	scene_data.multi_block_layer_data.clear()
	scene_data.single_block_layer_data.clear()
	for block_data: Variant in incoming_blocks:
		if not block_data is MultiBlockDataResource:
			continue
		var block: MultiBlock = _create_multi_block(block_data)
		demo.add_child(block, true)
		# 重名时 add_child 会自动加后缀，把实际名称写回数据。
		block_data.obj_name = String(block.name)
		scene_data.multi_block_layer_data.append(block_data)
	for block_data: Variant in incoming_single_blocks:
		if not block_data is SingleBlockDataResource:
			continue
		if _single_block_at(block_data.position) != null:
			push_warning("World: 已跳过位于 %s 的重复独立方块记录。" % str(block_data.position))
			continue
		var single_block: SingleBlock = _create_single_block(block_data)
		demo.add_child(single_block, true)
		block_data.obj_name = String(single_block.name)
		scene_data.single_block_layer_data.append(block_data)
	refresh_single_block_occlusion()
	current_scene_path = ""


## 用当前世界中的地图对象刷新 scene_data。
func sync_scene_data() -> void:
	if scene_data == null:
		scene_data = SceneDataResource.new_scene()
	scene_data.multi_block_layer_data.clear()
	scene_data.single_block_layer_data.clear()
	for child: Node in demo.get_children():
		if child is MultiBlock and not child.is_queued_for_deletion():
			scene_data.multi_block_layer_data.append(_multi_block_to_data(child))
		elif child is SingleBlock and not child.is_queued_for_deletion():
			scene_data.single_block_layer_data.append(_single_block_to_data(child))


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
	var block_name := _normalized_object_name(block, "MultiBlock")
	block_data.obj_name = block_name
	block_data.position = Vector3i(block.position)
	block_data.size = block.size
	block_data.bevel_distance = block.bevel_distance
	block_data.bevel_steps = block.bevel_steps
	block_data.material = block.material
	block_data.tile_materials = block.tile_materials.duplicate()
	return block_data


func _create_single_block(block_data: SingleBlockDataResource) -> SingleBlock:
	var block := SingleBlock.new()
	var requested_name := block_data.obj_name.validate_node_name()
	block.name = requested_name if not requested_name.is_empty() else "SingleBlock"
	block.position = Vector3(block_data.position)
	for face: Variant in block_data.face_materials:
		if not (face is int):
			continue
		block.set_face_material(face, block_data.face_materials[face] as Material)
	return block


func _single_block_to_data(block: SingleBlock) -> SingleBlockDataResource:
	var block_data := SingleBlockDataResource.new()
	block_data.obj_name = _normalized_object_name(block, "SingleBlock")
	block_data.position = Vector3i(block.position)
	block_data.face_materials = block.face_materials.duplicate()
	return block_data


## 保证保存到场景文件中的节点名合法；Godot 自动生成的名字含有节点名不允许的字符
## （如 @StaticBody3D@3）时直接保存会在读取时被改写，这里先规范化为合法名字。
func _normalized_object_name(obj: Node3D, fallback: String) -> String:
	var object_name := String(obj.name).validate_node_name()
	if object_name.is_empty():
		object_name = fallback
	if object_name != String(obj.name):
		obj.name = object_name
		object_name = String(obj.name)
	return object_name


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
				PalettePanel.ToolMode.BRUSH:
					if operate.obj is MultiBlock and operate.face >= 0:
						brush_multi_block(operate.obj, operate.face, operate.tile, operate.material)
		PalettePanel.MapLayer.SINGLE_BLOCK:
			match operate.action:
				PalettePanel.ToolMode.HAMMER:
					set_single_block(operate.pos, operate.material)
				PalettePanel.ToolMode.PICKAXE:
					if operate.obj is SingleBlock:
						remove_obj(operate.obj)
				PalettePanel.ToolMode.BRUSH:
					if operate.obj is SingleBlock and operate.face >= 0:
						brush_single_block(operate.obj, operate.face, operate.material)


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


## 在指定格子放置一个独立方块并应用默认材质（material 为 null 时使用 Godot 默认材质）。
## 每格只能存在一个独立方块：格子已被占用时不放置，返回 null。
func set_single_block(pos: Vector3i, material: Material = null) -> SingleBlock:
	if _single_block_at(pos) != null:
		return null
	var block := SingleBlock.new()
	block.name = "SingleBlock"
	block.position = Vector3(pos)
	if material != null:
		block.set_all_face_materials(material)
	Global.undo_redo.create_action("set_single_block")
	Global.undo_redo.add_do_method(_attach_single_block.bind(block))
	Global.undo_redo.add_do_reference(block)
	Global.undo_redo.add_undo_method(_detach_single_block.bind(block))
	Global.undo_redo.commit_action()
	return block


## 笔刷：为大型方块的某个小块单独设定材质（material 为 null 表示清除覆盖、恢复默认材质）。
func brush_multi_block(block: MultiBlock, face: int, tile: Vector2i, material: Material) -> void:
	if block == null or not is_instance_valid(block):
		return
	if not block.is_valid_tile(face, tile):
		return
	var previous: Material = block.get_tile_material(face, tile)
	if previous == material:
		return
	Global.undo_redo.create_action("brush_multi_block")
	Global.undo_redo.add_do_method(block.set_tile_material.bind(face, tile, material))
	Global.undo_redo.add_undo_method(block.set_tile_material.bind(face, tile, previous))
	Global.undo_redo.commit_action()


## 笔刷：为独立方块的某个面单独设定材质（material 为 null 表示该面恢复 Godot 默认材质）。
func brush_single_block(block: SingleBlock, face: int, material: Material) -> void:
	if block == null or not is_instance_valid(block):
		return
	if face < 0 or face >= SingleBlock.FACE_COUNT:
		return
	var previous: Material = block.get_face_material(face)
	if previous == material:
		return
	Global.undo_redo.create_action("brush_single_block")
	Global.undo_redo.add_do_method(block.set_face_material.bind(face, material))
	Global.undo_redo.add_undo_method(block.set_face_material.bind(face, previous))
	Global.undo_redo.commit_action()


func _attach_single_block(block: SingleBlock) -> void:
	if block == null or not is_instance_valid(block):
		return
	if block.get_parent() == null:
		demo.add_child(block, true)
	refresh_single_block_occlusion()


func _detach_single_block(block: SingleBlock) -> void:
	if block == null or not is_instance_valid(block):
		return
	if block.get_parent() == demo:
		demo.remove_child(block)
	refresh_single_block_occlusion()


func _single_block_at(pos: Vector3i) -> SingleBlock:
	for child: Node in demo.get_children():
		if child is SingleBlock and not child.is_queued_for_deletion():
			var block: SingleBlock = child
			if Vector3i(
					roundi(block.position.x), roundi(block.position.y), roundi(block.position.z)
			) == pos:
				return block
	return null


## 重新计算所有独立方块的接触面：相邻格子中有另一个独立方块时，剔除朝向它的那个面。
func refresh_single_block_occlusion() -> void:
	if demo == null:
		return
	var blocks: Array[SingleBlock] = []
	var cells: Dictionary = {}
	for child: Node in demo.get_children():
		if child is SingleBlock and not child.is_queued_for_deletion():
			var block: SingleBlock = child
			blocks.append(block)
			cells[_block_cell(block)] = block
	for block in blocks:
		var cell := _block_cell(block)
		var mask := 0
		for face in range(SingleBlock.FACE_COUNT):
			var offset := Vector3i(SingleBlock.FACE_NORMALS[face])
			if cells.has(cell + offset):
				mask |= 1 << face
		block.set_hidden_faces(mask)


func _block_cell(block: SingleBlock) -> Vector3i:
	return Vector3i(roundi(block.position.x), roundi(block.position.y), roundi(block.position.z))


func remove_obj(obj: Object) -> void:
	var action_name := "remove_multi_block"
	if obj is SingleBlock:
		action_name = "remove_single_block"
	Global.undo_redo.create_action(action_name)
	if obj is SingleBlock:
		Global.undo_redo.add_do_method(_detach_single_block.bind(obj))
		Global.undo_redo.add_undo_method(_attach_single_block.bind(obj))
		Global.undo_redo.add_undo_reference(obj)
	else:
		Global.undo_redo.add_do_method(demo.remove_child.bind(obj))
		Global.undo_redo.add_undo_method(demo.add_child.bind(obj, true))
		Global.undo_redo.add_undo_reference(obj)
	Global.undo_redo.commit_action()
