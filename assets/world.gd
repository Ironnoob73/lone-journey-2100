class_name World
extends Node3D

@onready var player: Player

@onready var demo: Node3D = $Demo

var player_class: PackedScene = preload("res://assets/player/player.tscn")

var is_in_editor: bool = false

func add_player() -> void:
	player = player_class.instantiate()
	add_child(player)


func remove_player() -> void:
	player.queue_free()


func operate_object_process(layer: String, obj: Node3D, pos: Vector3i, action: String) -> void:
	match layer:
		"multi_block":
			match action:
				"set":
					set_multi_block(pos)
				"remove":
					if obj is MultiBlock:
						obj.queue_free()
		"single_block":
			match action:
				"set":
					set_single_block(pos)
				"remove":
					if obj is CSGBox3D:
						obj.queue_free()


func set_multi_block(pos: Vector3i) -> void:
	var block: MultiBlock = MultiBlock.new()
	block.position = pos
	demo.add_child(block)


func set_single_block(pos: Vector3i) -> void:
	var block: CSGBox3D = CSGBox3D.new()
	block.use_collision = true
	block.position = pos
	block.set_layer_mask_value(Layer3DName.BUILDING, true)
	block.set_collision_layer_value(Layer3DName.BUILDING, true)
	block.set_layer_mask_value(Layer3DName.EDITOR_SINGLE_BLOCK, true)
	block.set_collision_layer_value(Layer3DName.EDITOR_SINGLE_BLOCK, true)
	demo.add_child(block)
	
