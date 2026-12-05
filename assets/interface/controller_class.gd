@abstract
class_name PlayerController
extends Control

var camera: TextureRect
var player: Player


func _physics_process(_delta: float) -> void:
	#if player:
	#	player.cam_viewport.size = camera.size * (get_tree().root.size.x / camera.size.x)
	pass


func set_player(gived_player: Player) -> void:
	player = gived_player
	camera.texture = player.cam_viewport.get_texture()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("perspective"):
		player.perspective_from = get_global_mouse_position()
		player.perspective_in_rotate = true
	if event.is_action_released("perspective")\
			or event.is_action_released("perspective_up")\
			or event.is_action_released("perspective_down")\
			or event.is_action_released("perspective_left")\
			or event.is_action_released("perspective_right"):
		player.perspective_in_rotate = false
		player.perspective_rad = player.global_rotation.y
		player.perspective_size = player.player_camera.size
	if event is InputEventMouseMotion and Input.is_action_pressed("perspective"):
		player.tird_person_setup(get_global_mouse_position())
		
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		match mouse_event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				player.player_camera.size -= 1
			MOUSE_BUTTON_WHEEL_DOWN:
				player.player_camera.size += 1
		
