class_name Player
extends CharacterBody3D

@onready var viewport: GameViewport = $SubViewport
@onready var game_func_area_dector: Area3D = $GameFuncAreaDector

@onready var character_mesh: CharacterMesh = $CharacterMesh
@onready var look_at_direction: RayCast3D = $LookAtDirection

const SPEED = 5.0
const JUMP_VELOCITY = 5.0

@export var camera_height: float = 0.0
var allow_camera_rotate: bool = true
var camera_angle: float = -30
var camera_distance: float = NAN
# 相机移动范围限制，均为NAN值或者范围无效时不限制，限制的是camera_marker而非相机本身。
var camera_height_range: Vector2 = Vector2(NAN, NAN)
var camera_x_range: Vector2 = Vector2(NAN, NAN)
var camera_z_range: Vector2 = Vector2(NAN, NAN)

var controller_horizontal_move_velocity: Vector2
var expect_horizontal_velocity: Vector2 = Vector2(0, 0)

# Side scrolling control
var allow_move_depth: bool = true
var side_scrolling_player_model_rotation: bool = false


func _process(_delta: float) -> void:
	viewport.marker.global_rotation.y = lerp_angle(viewport.marker.global_rotation.y, global_rotation.y, 0.1)
	if not is_zero_approx(viewport.camera_pos_marker.position.x):
		viewport.camera_pos_marker.position.x = lerpf(viewport.camera_pos_marker.position.x, 0, 0.1)
	viewport.camera_pos_marker.position.y = lerpf(viewport.camera_pos_marker.position.y, (viewport.camera.size if is_nan(camera_distance) else camera_distance) * (rad_to_deg(viewport.camera_pos_marker.rotation.x) / -30), 0.1)
	viewport.camera_pos_marker.position.z = lerpf(viewport.camera_pos_marker.position.z, viewport.camera.size if is_nan(camera_distance) else camera_distance, 0.1)
	
	viewport.camera.v_offset = lerpf(viewport.camera.v_offset, camera_height, 0.1)
	viewport.camera_pos_marker.rotation.x = ExtendedMath.limited_lerpf(viewport.camera_pos_marker.rotation.x, deg_to_rad(camera_angle), 0.1, 0.01)
	if not is_zero_approx(viewport.camera_pos_marker.rotation.y):
		viewport.camera_pos_marker.rotation.y = ExtendedMath.limited_lerpf(viewport.camera_pos_marker.rotation.y, 0, 0.1)
	if not is_zero_approx(viewport.camera_pos_marker.rotation.z):
		viewport.camera_pos_marker.rotation.z = ExtendedMath.limited_lerpf(viewport.camera_pos_marker.rotation.z, 0, 0.1)
	
	# Character animation
	if not look_at_direction.global_position.is_equal_approx((velocity * Vector3(1, 0, 1)) + global_position):
		look_at_direction.look_at((velocity * Vector3(1, 0, 1)) + global_position, Vector3(0, 1, 0), true)
	if not (velocity * Vector3(1, 0, 1)).is_zero_approx():
		character_mesh.global_rotation.y = lerp_angle(character_mesh.global_rotation.y, lerp_angle(look_at_direction.global_rotation.y, 0, 0.5) if side_scrolling_player_model_rotation else look_at_direction.global_rotation.y, 0.1)
	character_mesh.walk = min((velocity * Vector3(1, 0, 1)).length(), 1)
	character_mesh.vertical_movement = lerpf(character_mesh.vertical_movement, clamp(-1, velocity.y * 0.5, 1), 0.1)
	

func _physics_process(delta: float) -> void:
	viewport.marker.global_position = lerp(viewport.marker.global_position, get_limited_camera_position(), 0.1)
	character_mesh.global_position = global_position
	
	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var input_dir: Vector2 = Vector2(
				Input.get_axis("ui_left", "ui_right"),
				Input.get_axis("ui_up", "ui_down")
		).limit_length()
	var direction: Vector3
	if input_dir:
		direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
		expect_horizontal_velocity = Vector2(direction.x * SPEED, direction.z * SPEED)
	elif controller_horizontal_move_velocity:
		direction = (transform.basis * Vector3(controller_horizontal_move_velocity.x, 0, controller_horizontal_move_velocity.y))
		if controller_horizontal_move_velocity.length() > 1:
			direction = direction.normalized()
		expect_horizontal_velocity = Vector2(direction.x * SPEED, direction.z * SPEED)
	else:
		expect_horizontal_velocity = Vector2(move_toward(velocity.x, 0, SPEED), move_toward(velocity.z, 0, SPEED))
		
	velocity.x = lerpf(velocity.x, expect_horizontal_velocity.x, 0.1)
	velocity.z = lerpf(velocity.z, expect_horizontal_velocity.y, 0.1) * (1 if allow_move_depth else 0)

	move_and_slide()
	
	if allow_camera_rotate:
		rotation.y += (
				Input.get_action_strength("perspective_right")
				- Input.get_action_strength("perspective_left")) * delta
	if is_nan(camera_distance):
		viewport.camera.size = clamp(viewport.camera.size
				+ (Input.get_action_strength("perspective_down")
				- Input.get_action_strength("perspective_up")) * delta * 5, 1, 50)
	
	
func _on_game_func_area_dected(area: Area3D) -> void:
	if area is GameFuncArea:
		load_game_func_area_data(area)


func _on_game_func_area_exited(_area: Area3D) -> void:
	if game_func_area_dector.has_overlapping_areas():
		for area in game_func_area_dector.get_overlapping_areas():
			if area is GameFuncArea:
				load_game_func_area_data(area)
				return
	else:
		camera_angle = -30
		viewport.camera.size = camera_distance
		camera_distance = NAN
		allow_camera_rotate = true
		camera_height_range = Vector2(NAN,NAN)
		camera_x_range = Vector2(NAN,NAN)
		camera_z_range = Vector2(NAN,NAN)
		allow_move_depth = true
		side_scrolling_player_model_rotation = false

func load_game_func_area_data(area: Area3D) -> void:
	if area is GameFuncArea:
		global_position = Vector3(
				global_position.x if is_nan(area.teleport_to.x) else area.teleport_to.x,
				global_position.y if is_nan(area.teleport_to.y) else area.teleport_to.y,
				global_position.z if is_nan(area.teleport_to.z) else area.teleport_to.z
			)
		camera_angle = area.camera_angle
		camera_distance = area.camera_distance
		viewport.camera.size = camera_distance
		viewport.perspective_size = camera_distance
		if not is_nan(area.camera_rotation):
			rotation.y = area.camera_rotation
			viewport.perspective_rad = area.camera_rotation
		allow_camera_rotate = area.allow_camera_rotate
		camera_height_range = area.camera_height_range
		camera_x_range = area.camera_x_range
		camera_z_range = area.camera_z_range
		allow_move_depth = area.allow_move_depth
		side_scrolling_player_model_rotation = area.side_scrolling_player_model_rotation
	else:
		push_error(area, " is not a valid game function area!")


func tird_person_setup(pos: Vector2, not_init: bool = true) -> void:
	if viewport.perspective_in_rotate:
		if allow_camera_rotate:
			rotation.y = viewport.perspective_rad - deg_to_rad((pos.x if not_init else 0.0) - viewport.perspective_from.x)
		if is_nan(camera_distance):
			viewport.camera.size = clamp(viewport.perspective_size + ((pos.y if not_init else 0.0) - viewport.perspective_from.y) * 0.1,1,50)


func get_limited_camera_position() -> Vector3:
	var result: Vector3 = global_position + (velocity * 0.15)
	result.y = ExtendedMath.clamp_range_with_nan(result.y, camera_height_range.y, camera_height_range.x)
	result.x = ExtendedMath.clamp_range_with_nan(result.x, camera_x_range.x, camera_x_range.y)
	result.z = ExtendedMath.clamp_range_with_nan(result.z, camera_z_range.x, camera_z_range.y)
	return result
