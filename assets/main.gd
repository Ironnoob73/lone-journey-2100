extends Node3D

@onready var player: Player = $Player
@onready var interface: PlayerController

func _ready() -> void:
	match OS.get_name():
		"Android", "iOS":
			interface = preload("res://assets/interface/touch_screen_vertical/controller.tscn").instantiate()
		_:
			interface = preload("res://assets/interface/desktop/window.tscn").instantiate()
			interface.modulate.a = 0
	add_child(interface)
	if not ["Android", "iOS"].has(OS.get_name()):
		var alpha_tween: Tween = get_tree().create_tween()
		alpha_tween.tween_property(interface, "modulate:a", 1, 0.75)
	interface.set_player(player)
			
