class_name GameViewport
extends SubViewport

@onready var marker: Marker3D = $CameraMarker
@onready var camera_pos_marker: Marker3D = $CameraMarker/CameraPosMarker
@onready var camera: Camera3D = $CameraMarker/Camera3D
@onready var ray_cast: RayCast3D = $CameraMarker/Camera3D/RayCast3D
@onready var cursor: MeshInstance3D = $CamCursor

var perspective_in_rotate: bool = false
var perspective_rad: float = 0
var perspective_angle: float = deg_to_rad(-30) # For editor only
var perspective_size: float = 10
var perspective_from: Vector2

var use_mouse_input: bool = false


func _ready() -> void:
	camera.size = 10

func _process(_delta: float) -> void:
	camera.global_transform = camera_pos_marker.global_transform


func _physics_process(_delta: float) -> void:
	var from: Vector3 = camera.project_ray_origin(get_mouse_position())
	ray_cast.global_position = camera.global_position
	ray_cast.target_position = camera.global_position.direction_to(from + camera.project_ray_normal(get_mouse_position()) * camera.size) * 100
	cursor.global_position = ray_cast.get_collision_point()
