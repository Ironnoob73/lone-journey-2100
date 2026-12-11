class_name ExtendedMath
extends Node

static func limited_lerpf(from: float, to: float, weight: float, max_speed: float = 0.1) -> float:
	var result: float = lerpf(from, to, weight)
	if abs(result - from) > max_speed:
		result = from + max_speed * (1 if to > from else -1)
	return result
	

static func clamp_range_with_nan(value:float, min_value: float, max_value: float) -> float:
	var result: float = value
	if not is_nan(min_value) or not is_nan(max_value):
		if is_nan(min_value):
			result = max(result, max_value)
		elif is_nan(max_value):
			result = min(result, min_value)
		elif min_value < max_value:
			result = clamp(result, min_value, max_value)
		elif min_value == max_value:
			result = min_value
	return result


static func even_offset(value: int) -> float:
	if value % 2 == 0:
		return value + 0.5
	return value


static func area_get_nearest_obj(area: Area3D, bodies: Array[Node3D]) -> Node3D:
	var distance: float = INF
	var result: Node3D = null
	for body in bodies:
		if body.global_position.distance_to(area.global_position) < distance:
			distance = body.global_position.distance_to(area.global_position)
			result = body
	return result
	

static func signal_disconnect_all(sig: Signal) -> void:
	for connection: Dictionary in sig.get_connections():
		var called: Callable = connection["callable"]
		sig.disconnect(called)
