extends Node

var interface: PlayerController
var world: World

var title_screen: TitleScreen = preload("res://assets/screen/title/scene.tscn").instantiate()
var loading_screen: LoadingScreen = preload("res://assets/screen/loading/scene.tscn").instantiate()

func _ready() -> void:
	match OS.get_name():
		"Android", "iOS":
			add_child(title_screen)
		_:
			interface = preload("res://assets/interface/desktop/window.tscn").instantiate()
			interface.modulate.a = 0
			add_child(interface)
			if interface is DesktopController:
				var desktop_interface: DesktopController = interface
				desktop_interface.texture_rect.add_child(title_screen)
			var alpha_tween: Tween = get_tree().create_tween()
			alpha_tween.tween_property(interface, "modulate:a", 1, 0.75)
			
	title_screen.play.connect(play_game)
			

func play_game() -> void:
	loading_request()
	
func loading_request() -> void:
	var state: Error = ResourceLoader.load_threaded_request("res://assets/world.tscn", "PackedScene", true)
	if state == OK:
		loading_screen.loading_resource_path = "res://assets/world.tscn"
	else:
		loading_screen.progress_text.text = str(state, ".", error_string(state))
			
	loading_screen.modulate.a = 0
	if interface is DesktopController:
		var desktop_interface: DesktopController = interface
		desktop_interface.texture_rect.add_child(loading_screen)
	else:
		add_child(loading_screen)
	var alpha_tween: Tween = get_tree().create_tween()
	alpha_tween.tween_property(loading_screen, "modulate:a", 1, 0.75)
	
	loading_screen.load_done.connect(world_loaded)

func world_loaded(scene: PackedScene) -> void:
	world = scene.instantiate()
	add_child(world)
	match OS.get_name():
		"Android", "iOS":
			interface = preload("res://assets/interface/touch_screen_vertical/controller.tscn").instantiate()
			add_child(interface)
	interface.set_player(world.player)
	title_screen.queue_free()
	
	var alpha_tween: Tween = get_tree().create_tween()
	alpha_tween.tween_property(loading_screen, "modulate:a", 0, 0.75)
	alpha_tween.tween_callback(loading_screen.queue_free)
