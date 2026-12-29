class_name MultiBlockDataResource
extends SizeableObjectDataResource

## 大型方块（MultiBlock）的持久化数据。
## to_dict()/from_dict() 用于 JSON：位置、尺寸写为 [x, y, z]，
## 材质只保存 res:// 或 user:// 下的资源路径（材质本身仍是项目内置资源）；
## tile_materials 写为 [{ "face": int, "tile": [i, j], "material": path }]。

const DEFAULT_BEVEL_DISTANCE: float = 0.05
const DEFAULT_BEVEL_STEPS: int = 2
const FACE_COUNT: int = 6

@export var bevel_distance: float = DEFAULT_BEVEL_DISTANCE:
	set(value):
		bevel_distance = maxf(value, 0.0)
@export_range(1, 16, 1) var bevel_steps: int = DEFAULT_BEVEL_STEPS:
	set(value):
		bevel_steps = clampi(value, 1, 16)

## 默认材质。
@export var material: Material
## 小块覆盖材质。键为 Vector3i(face, tile_x, tile_y)，值为 Material。
@export var tile_materials: Dictionary = {}


func to_dict() -> Dictionary:
	var result := super.to_dict()
	result["bevel_distance"] = bevel_distance
	result["bevel_steps"] = bevel_steps
	result["material"] = _material_path(material)
	var tiles: Array = []
	for key: Vector3i in _sorted_tile_keys():
		var tile_material: Material = tile_materials.get(key, null) as Material
		var path := _material_path(tile_material)
		if path.is_empty():
			continue
		tiles.append({
			"face": key.x,
			"tile": [key.y, key.z],
			"material": path,
		})
	result["tile_materials"] = tiles
	return result


func apply_dict(source: Dictionary) -> void:
	super.apply_dict(source)
	var distance: Variant = source.get("bevel_distance")
	bevel_distance = float(distance) if ObjectDataResource._is_number(distance) else DEFAULT_BEVEL_DISTANCE
	var steps: Variant = source.get("bevel_steps")
	bevel_steps = int(steps) if ObjectDataResource._is_number(steps) else DEFAULT_BEVEL_STEPS
	material = _material_from_path(source.get("material", ""))
	tile_materials = {}
	var raw_tiles: Variant = source.get("tile_materials", [])
	if not raw_tiles is Array:
		return
	for entry: Variant in raw_tiles:
		if not entry is Dictionary:
			continue
		var face: Variant = entry.get("face")
		var tile: Variant = entry.get("tile")
		if not ObjectDataResource._is_number(face) or not tile is Array or tile.size() < 2:
			continue
		if not ObjectDataResource._is_number(tile[0]) or not ObjectDataResource._is_number(tile[1]):
			continue
		var face_index := int(face)
		var tile_x := int(tile[0])
		var tile_y := int(tile[1])
		if face_index < 0 or face_index >= FACE_COUNT or tile_x < 0 or tile_y < 0:
			continue
		var tile_material := _material_from_path(entry.get("material", ""))
		if tile_material != null:
			tile_materials[Vector3i(face_index, tile_x, tile_y)] = tile_material


static func from_dict(source: Variant) -> MultiBlockDataResource:
	var resource := MultiBlockDataResource.new()
	if source is Dictionary:
		resource.apply_dict(source)
	return resource


func _sorted_tile_keys() -> Array[Vector3i]:
	var keys: Array[Vector3i] = []
	for key: Variant in tile_materials:
		if not key is Vector3i:
			continue
		var key_vector: Vector3i = key
		if key_vector.x < 0 or key_vector.x >= FACE_COUNT or key_vector.y < 0 or key_vector.z < 0:
			push_warning("MultiBlockDataResource: 已忽略无效的小块材质键 %s。" % str(key_vector))
			continue
		keys.append(key_vector)
	keys.sort_custom(_tile_key_before)
	return keys


static func _tile_key_before(a: Vector3i, b: Vector3i) -> bool:
	if a.x != b.x:
		return a.x < b.x
	if a.y != b.y:
		return a.y < b.y
	return a.z < b.z


static func _material_path(resource: Material) -> String:
	if resource == null:
		return ""
	var path := resource.resource_path
	if not _is_resource_path(path):
		push_warning("MultiBlockDataResource: 材质没有 res:// 或 user:// 资源路径，无法保存引用。")
		return ""
	return path


static func _is_resource_path(path: String) -> bool:
	return path.begins_with("res://") or path.begins_with("user://")


static func _material_from_path(value: Variant) -> Material:
	if not value is String:
		return null
	var path: String = value
	if path.is_empty():
		return null
	if not _is_resource_path(path):
		push_warning("MultiBlockDataResource: 不支持的材质路径：%s" % path)
		return null
	if not ResourceLoader.exists(path):
		push_warning("MultiBlockDataResource: 找不到材质：%s" % path)
		return null
	var resource: Resource = ResourceLoader.load(path)
	if resource is Material:
		return resource
	push_warning("MultiBlockDataResource: 资源不是材质：%s" % path)
	return null
