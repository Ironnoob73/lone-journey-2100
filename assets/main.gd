extends Node

var interface: PlayerController
var editor_interface: EditorMainInterface
var world: World

var title_screen: TitleScreen = preload("res://assets/screen/title/scene.tscn").instantiate()
var loading_screen: LoadingScreen = preload("res://assets/screen/loading/scene.tscn").instantiate()
var hud_screen: HudScreen = preload("res://assets/screen/hud/scene.tscn").instantiate()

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
	title_screen.editor.connect(open_editor)
			

func play_game() -> void:
	loading_request("res://assets/world.tscn")
	loading_screen.load_done.connect(world_loaded)
	
	
func world_loaded(scene: PackedScene) -> void:
	world = scene.instantiate()
	add_child(world)
	match OS.get_name():
		"Android", "iOS":
			interface = preload("res://assets/interface/touch_screen_vertical/controller.tscn").instantiate()
			add_child(interface)
	interface.camera.add_child(hud_screen)
	if editor_interface != null:
		world.is_in_editor = true
		interface.set_editor(editor_interface)
		editor_interface.set_block.connect(world.set_block)
		editor_interface.remove_block.connect(world.remove_block)
		hud_screen.top.offset_transform_position_ratio.y = -1.5
		hud_screen.hide()
	else:
		world.add_player()
		interface.set_player(world.player)
	load_done()


func open_editor() -> void:
	loading_request("res://assets/screen/editor/scene.tscn")
	loading_screen.load_done.connect(editor_loaded)
	
	
func editor_loaded(scene: PackedScene) -> void:
	editor_interface = scene.instantiate()
	match OS.get_name():
		"Android", "iOS":
			add_child(editor_interface)
		_:
			if interface is DesktopController:
				var desktop_interface: DesktopController = interface
				desktop_interface.texture_rect.add_child(editor_interface)
	loading_request("res://assets/world.tscn")
	loading_screen.load_done.disconnect(editor_loaded)
	loading_screen.load_done.connect(world_loaded)
	editor_interface.on_running.connect(on_editor_project_run)
	hud_screen.pause.connect(on_editor_project_run_end)
	
	
func loading_request(path: String) -> void:
	var state: Error = ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if state == OK:
		loading_screen.loading_resource_path = path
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


func load_done() -> void:
	title_screen.queue_free()
	
	var alpha_tween: Tween = get_tree().create_tween()
	alpha_tween.tween_property(loading_screen, "modulate:a", 0, 0.75)
	alpha_tween.tween_callback(loading_screen.queue_free)


func on_editor_project_run() -> void:
	world.add_player()
	world.player.viewport.camera.global_transform = editor_interface.viewport.camera.global_transform
	interface.set_player(world.player)
	hud_screen.show_anim()

func on_editor_project_run_end() -> void:
	editor_interface.viewport.camera.global_transform = world.player.viewport.camera.global_transform
	interface.set_editor(editor_interface)
	world.remove_player()
	hud_screen.hide_anim()
	editor_interface.on_run_ending()
