@abstract
class_name PlayerController
extends Control

var player: Player
var editor: EditorMainInterface

var viewport: GameViewport
var viewport_container: TextureRect

func _physics_process(_delta: float) -> void:
	if viewport:
		viewport.size = viewport_container.size


func set_player(gived_player: Player) -> void:
	player = gived_player
	set_viewport(player.viewport)
	
func set_editor(gived_editor: EditorMainInterface) -> void:
	editor = gived_editor
	set_viewport(editor.viewport)

func set_viewport(gived_viewport: SubViewport) -> void:
	viewport = gived_viewport
	viewport_container.texture = viewport.get_texture()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("perspective"):
		viewport.perspective_from = get_global_mouse_position()
		viewport.perspective_in_rotate = true
	if event.is_action_released("perspective")\
			or event.is_action_released("perspective_up")\
			or event.is_action_released("perspective_down")\
			or event.is_action_released("perspective_left")\
			or event.is_action_released("perspective_right"):
		viewport.perspective_in_rotate = false
		if player != null:
			viewport.perspective_rad = player.global_rotation.y
			viewport.perspective_size = viewport.camera.size
		elif editor != null:
			viewport.perspective_rad = viewport.marker.rotation.y
			viewport.perspective_angle = viewport.camera_pos_marker.rotation.x
	if event is InputEventMouseMotion and Input.is_action_pressed("perspective"):
		if player != null:
			player.tird_person_setup(get_global_mouse_position())
		elif editor != null:
			editor.view_setup(get_global_mouse_position())
		
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		match mouse_event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				viewport.camera.size = max(0.01, viewport.camera.size - 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				viewport.camera.size += 1
		
