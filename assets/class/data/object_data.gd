class_name ObjectDataResource
extends Resource

@export var obj_name: String = "Object"
@export var position: Vector3i = Vector3i.ZERO


## 转换为可以写入 JSON 的基础字典（子类在此基础上追加字段）。
func to_dict() -> Dictionary:
	return {
		"obj_name": obj_name,
		"position": _vector3i_to_array(position),
	}


## 从字典读回字段；缺失或类型不正确的字段保持默认值。
func apply_dict(source: Dictionary) -> void:
	obj_name = _read_string(source, "obj_name", obj_name)
	position = _read_vector3i(source, "position", position)


static func from_dict(source: Variant) -> ObjectDataResource:
	var resource := ObjectDataResource.new()
	if source is Dictionary:
		resource.apply_dict(source)
	return resource


static func _vector3i_to_array(value: Vector3i) -> Array:
	return [value.x, value.y, value.z]


static func _read_vector3i(source: Dictionary, key: String, fallback: Vector3i) -> Vector3i:
	var value: Variant = source.get(key)
	if value is Array and value.size() >= 3:
		if _is_number(value[0]) and _is_number(value[1]) and _is_number(value[2]):
			return Vector3i(int(value[0]), int(value[1]), int(value[2]))
	return fallback


static func _read_string(source: Dictionary, key: String, fallback: String) -> String:
	var value: Variant = source.get(key)
	return value if value is String else fallback


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT
