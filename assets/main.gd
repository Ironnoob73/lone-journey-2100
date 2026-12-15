class_name Main
extends Node

var title_screen: TitleScreen = preload("res://assets/screen/title/scene.tscn").instantiate()
var loading_screen: LoadingScreen = preload("res://assets/screen/loading/scene.tscn").instantiate()
var hud_screen: HudScreen = preload("res://assets/screen/hud/scene.tscn").instantiate()

func _ready() -> void:
	match OS.get_name():
		"Android", "iOS":
			add_child(title_screen)
		_:
			Global.interface = preload("res://assets/interface/desktop/window.tscn").instantiate()
			Global.interface.modulate.a = 0
			add_child(Global.interface)
			if Global.interface is DesktopController:
				var desktop_interface: DesktopController = Global.interface
				desktop_interface.viewport_container.add_child(title_screen)
			var alpha_tween: Tween = get_tree().create_tween()
			alpha_tween.tween_property(Global.interface, "modulate:a", 1, 0.75)
			
	title_screen.play.connect(play_game)
	title_screen.editor.connect(open_editor)
			

func play_game() -> void:
	loading_request("res://assets/world.tscn")
	loading_screen.load_done.connect(world_loaded)
	
	
func world_loaded(scene: PackedScene) -> void:
	Global.world = scene.instantiate()
	add_child(Global.world)
	match OS.get_name():
		"Android", "iOS":
			Global.interface = preload("res://assets/interface/touch_screen_vertical/controller.tscn").instantiate()
			add_child(Global.interface)
	Global.interface.viewport_container.add_child(hud_screen)
	if Global.editor_interface != null:
		Global.world.is_in_editor = true
		Global.interface.set_editor(Global.editor_interface)
		Global.editor_interface.operate_object.connect(Global.world.operate_object_process)
		hud_screen.top.offset_transform_position_ratio.y = -1.5
		hud_screen.hide()
	else:
		Global.world.add_player()
		Global.interface.set_player(Global.world.player)
	load_done()


func open_editor() -> void:
	loading_request("res://assets/screen/editor/_scene.tscn")
	loading_screen.load_done.connect(editor_loaded)
	
	
func editor_loaded(scene: PackedScene) -> void:
	Global.editor_interface = scene.instantiate()
	match OS.get_name():
		"Android", "iOS":
			add_child(Global.editor_interface)
		_:
			if Global.interface is DesktopController:
				var desktop_interface: DesktopController = Global.interface
				desktop_interface.viewport_container.add_child(Global.editor_interface)
	loading_request("res://assets/world.tscn")
	loading_screen.load_done.disconnect(editor_loaded)
	loading_screen.load_done.connect(world_loaded)
	Global.editor_interface.on_running.connect(on_editor_project_run)
	if Global.interface is DesktopController:
		var desktop_interface: DesktopController = Global.interface
		Global.editor_interface.switch_overlay_viewport.connect(desktop_interface.switch_overlay_viewport)
	hud_screen.pause.connect(on_editor_project_run_end)
	
	
func loading_request(path: String) -> void:
	var state: Error = ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if state == OK:
		loading_screen.loading_resource_path = path
	else:
		loading_screen.progress_text.text = str(state, ".", error_string(state))
			
	loading_screen.modulate.a = 0
	if Global.interface is DesktopController:
		var desktop_interface: DesktopController = Global.interface
		if not loading_screen.get_parent():
			desktop_interface.viewport_container.add_child(loading_screen)
	else:
		if not loading_screen.get_parent():
			add_child(loading_screen)
	var alpha_tween: Tween = get_tree().create_tween()
	alpha_tween.tween_property(loading_screen, "modulate:a", 1, 0.75)


func load_done() -> void:
	title_screen.queue_free()
	
	var alpha_tween: Tween = get_tree().create_tween()
	alpha_tween.tween_property(loading_screen, "modulate:a", 0, 0.75)
	alpha_tween.tween_callback(loading_screen.queue_free)


func on_editor_project_run() -> void:
	Global.world.add_player()
	Global.world.player.viewport.camera_pos_marker.global_transform = Global.editor_interface.viewport.camera.global_transform
	Global.interface.set_player(Global.world.player)
	Global.editor_interface.viewport.process_mode = Node.PROCESS_MODE_DISABLED
	if Global.interface is DesktopController:
		var desktop_interface: DesktopController = Global.interface
		desktop_interface.viewport_overlay.hide()
	hud_screen.show_anim()

func on_editor_project_run_end() -> void:
	Global.editor_interface.viewport.camera_pos_marker.global_transform = Global.world.player.viewport.camera.global_transform
	Global.editor_interface.viewport.process_mode = Node.PROCESS_MODE_INHERIT
	Global.interface.set_editor(Global.editor_interface)
	Global.world.remove_player()
	if Global.interface is DesktopController:
		var desktop_interface: DesktopController = Global.interface
		desktop_interface.viewport_overlay.show()
	hud_screen.hide_anim()
	Global.editor_interface.on_run_ending()
