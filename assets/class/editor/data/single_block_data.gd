class_name SingleBlockDataResource
extends ObjectDataResource

## 独立方块（SingleBlock）的持久化数据。
## face_materials 只保存单独设定了材质的面：键为面索引（0..5），值为 Material。
## JSON 中写为 [{ "face": int, "material": path }]，材质只保存 res:// 或 user:// 下的资源路径。

const FACE_COUNT: int = 6

## 每个面单独设定的材质。未记录的面使用 Godot 默认 3D 材质。
@export var face_materials: Dictionary = {}


func to_dict() -> Dictionary:
	var result := super.to_dict()
	var faces: Array = []
	for face: int in _sorted_faces():
		var face_material: Material = face_materials.get(face, null) as Material
		var path := MultiBlockDataResource._material_path(face_material)
		if path.is_empty():
			continue
		faces.append({
			"face": face,
			"material": path,
		})
	result["face_materials"] = faces
	return result


func apply_dict(source: Dictionary) -> void:
	super.apply_dict(source)
	face_materials = {}
	var raw_faces: Variant = source.get("face_materials", [])
	if not raw_faces is Array:
		return
	for entry: Variant in raw_faces:
		if not entry is Dictionary:
			continue
		var face: Variant = entry.get("face")
		if not ObjectDataResource._is_number(face):
			continue
		var face_index := int(face)
		if face_index < 0 or face_index >= FACE_COUNT:
			continue
		var face_material := MultiBlockDataResource._material_from_path(entry.get("material", ""))
		if face_material != null:
			face_materials[face_index] = face_material


static func from_dict(source: Variant) -> SingleBlockDataResource:
	var resource := SingleBlockDataResource.new()
	if source is Dictionary:
		resource.apply_dict(source)
	return resource


func _sorted_faces() -> Array[int]:
	var faces: Array[int] = []
	for key: Variant in face_materials:
		if not (key is int):
			push_warning("SingleBlockDataResource: 已忽略无效的面材质键 %s。" % str(key))
			continue
		var face_index: int = key
		if face_index < 0 or face_index >= FACE_COUNT:
			push_warning("SingleBlockDataResource: 已忽略无效的面材质键 %s。" % str(face_index))
			continue
		if face_materials.get(face_index, null) is Material:
			faces.append(face_index)
	faces.sort()
	return faces
