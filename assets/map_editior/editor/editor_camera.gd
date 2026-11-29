extends Camera3D
## 轨道摄像机。右键拖动旋转，中键拖动平移，滚轮缩放。

var pivot := Vector3(8.0, 0.0, 8.0)
var yaw_deg := 38.0
var elevation_deg := 34.0
var distance := 32.0
var min_distance := 2.5
var max_distance := 420.0


func focus_map(dimensions: Vector3i) -> void:
	pivot = Vector3(float(dimensions.x) * 0.5, 0.0, float(dimensions.z) * 0.5)
	var diagonal := Vector3(dimensions).length()
	distance = clampf(diagonal * 1.05, 8.0, max_distance)
	yaw_deg = 38.0
	elevation_deg = 34.0
	apply_transform()


func orbit(screen_delta: Vector2) -> void:
	yaw_deg = fposmod(yaw_deg - screen_delta.x * 0.32, 360.0)
	elevation_deg = clampf(elevation_deg + screen_delta.y * 0.28, 4.0, 88.0)
	apply_transform()


func pan(screen_delta: Vector2) -> void:
	var right := global_transform.basis.x
	right.y = 0.0
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var forward := Vector3(-global_transform.basis.z.x, 0.0, -global_transform.basis.z.z)
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD
	forward = forward.normalized()
	var scale := maxf(0.01, distance * 0.0018)
	pivot += (-right * screen_delta.x + forward * screen_delta.y) * scale
	apply_transform()


func zoom(steps: float) -> void:
	distance = clampf(distance * pow(0.88, steps), min_distance, max_distance)
	apply_transform()


func move_ground(offset: Vector3) -> void:
	pivot += offset
	apply_transform()


func set_orthographic_mode(enabled: bool) -> void:
	if enabled:
		projection = PROJECTION_ORTHOGONAL
		size = distance * 0.9
	else:
		projection = PROJECTION_PERSPECTIVE
	apply_transform()


func apply_transform() -> void:
	var yaw := deg_to_rad(yaw_deg)
	var elevation := deg_to_rad(elevation_deg)
	var offset := Vector3(
		cos(elevation) * sin(yaw),
		sin(elevation),
		cos(elevation) * cos(yaw)
	) * distance
	position = pivot + offset
	look_at(pivot, Vector3.UP)
	if projection == PROJECTION_ORTHOGONAL:
		size = distance * 0.9


func screen_ray(screen_position: Vector2) -> Dictionary:
	var origin := project_ray_origin(screen_position)
	var normal := project_ray_normal(screen_position)
	return {"origin": origin, "direction": normal.normalized()}


func focus_point(point: Vector3, new_distance: float = -1.0) -> void:
	pivot = point
	if new_distance > 0.0:
		distance = clampf(new_distance, min_distance, max_distance)
	apply_transform()
