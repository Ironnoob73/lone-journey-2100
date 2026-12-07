class_name World
extends Node3D

@onready var player: Player

var player_class: Player = preload("res://assets/player/player.tscn").instantiate()

var is_in_editor: bool = false

func add_player() -> void:
	if not is_in_editor:
		add_child(player_class)
		player = player_class
