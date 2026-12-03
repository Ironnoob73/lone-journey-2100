extends Node

@onready var interface: PlayerController
var title_scene: Control = preload("res://assets/interface/title_screen/scene.tscn").instantiate()

func _ready() -> void:
	match OS.get_name():
		"Android", "iOS":
			#interface = preload("res://assets/interface/touch_screen_vertical/controller.tscn").instantiate()
			add_child(title_scene)
		_:
			interface = preload("res://assets/interface/desktop/window.tscn").instantiate()
			interface.modulate.a = 0
			add_child(interface)
			if interface is DesktopController:
				var desktop_interface: DesktopController = interface
				desktop_interface.texture_rect.add_child(title_scene)
			var alpha_tween: Tween = get_tree().create_tween()
			alpha_tween.tween_property(interface, "modulate:a", 1, 0.75)
			
			
	#interface.set_player(player)
			
