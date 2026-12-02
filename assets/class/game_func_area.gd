class_name GameFuncArea
extends Area3D

@export var teleport_to: Vector3 = Vector3(NAN, NAN, NAN)

@export var camera_angle: float = -30
@export var camera_rotation: float = NAN
@export var allow_camera_rotate: bool = true
@export var camera_distance: float = NAN
@export var camera_height_range: Vector2 = Vector2(NAN,NAN)
@export var camera_x_range: Vector2 = Vector2(NAN,NAN)
@export var camera_z_range: Vector2 = Vector2(NAN,NAN)

@export var allow_move_depth: bool = true
@export var side_scrolling_player_model_rotation: bool = false
