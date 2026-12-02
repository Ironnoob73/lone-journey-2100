class_name ExtendedMath
extends Node

static func limited_lerpf(from: float, to: float, weight: float, max_speed: float = 0.1) -> float:
	var result: float = lerpf(from, to, weight)
	if abs(result - from) > max_speed:
		result = from + max_speed * (1 if to > from else -1)
	return result
	
