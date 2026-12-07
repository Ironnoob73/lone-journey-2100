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


func set_block(pos: Vector3i) -> void:
	var block: CSGBox3D = CSGBox3D.new()
	block.use_collision = true
	block.global_position = pos
	demo.add_child(block)
	
	
func remove_block(pos: Vector3i) -> void:
	for obj in demo.get_children():
		if obj is CSGBox3D:
			var block: CSGBox3D = obj
			if block.global_position.is_equal_approx(pos):
				block.queue_free()
				return
