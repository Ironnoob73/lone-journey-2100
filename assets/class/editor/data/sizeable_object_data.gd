class_name SizeableObjectDataResource
extends ObjectDataResource

@export var size: Vector3i = Vector3i.ONE


func to_dict() -> Dictionary:
	var result := super.to_dict()
	result["size"] = _vector3i_to_array(size)
	return result


func apply_dict(source: Dictionary) -> void:
	super.apply_dict(source)
	size = _read_vector3i(source, "size", size)


static func from_dict(source: Variant) -> SizeableObjectDataResource:
	var resource := SizeableObjectDataResource.new()
	if source is Dictionary:
		resource.apply_dict(source)
	return resource
