class_name World
extends Node3D

@export var scene_data: SceneDataResource

@onready var player: Player

@onready var demo: Node3D = $Demo

var player_class: PackedScene = preload("res://assets/player/player.tscn")

var is_in_editor: bool = false

func add_player() -> void:
	player = player_class.instantiate()
	add_child(player)


func remove_player() -> void:
	player.queue_free()


func import_scene(scene_data_in: SceneDataResource) -> void:
	for i in demo.get_children():
		i.queue_free()
	scene_data = scene_data_in
	scene_data.multi_block_layer_data.all(serialiaztion_multi_block_layer)
		
		
func serialiaztion_multi_block_layer(multi_block_data: MultiBlockDataResource) -> void:
	set_multi_block(multi_block_data.position)


func operate_object_process(layer: String, obj: Node3D, pos: Vector3i, action: String) -> void:
	match layer:
		"multi_block":
			match action:
				"set":
					set_multi_block(pos)
				"remove":
					if obj is MultiBlock:
						remove_obj(obj)
		"single_block":
			match action:
				"set":
					set_single_block(pos)
				"remove":
					if obj is CSGBox3D:
						remove_obj(obj)


func set_multi_block(pos: Vector3i) -> void:
	var block: MultiBlock = MultiBlock.new()
	block.position = pos
	Global.undo_redo.create_action("set_multi_block")
	Global.undo_redo.add_do_method(demo.add_child.bind(block))
	Global.undo_redo.add_do_reference(block)
	Global.undo_redo.add_undo_method(demo.remove_child.bind(block))
	Global.undo_redo.commit_action()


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
	Global.undo_redo.add_undo_method(demo.add_child.bind(obj))
	Global.undo_redo.add_undo_reference(obj)
	Global.undo_redo.commit_action()
