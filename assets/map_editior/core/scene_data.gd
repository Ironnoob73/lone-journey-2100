extends RefCounted
## 地图场景的运行时/编辑器数据模型。
##
## 该模型完全独立于 Godot 的 PackedScene：所有内容都可以变成普通 Dictionary，
## 由 project_io.gd 写入可读 JSON。方块、建筑、区域都通过素材名称引用，
## 不使用纯数字 id。

const DEFAULT_SIZE := Vector3i(16, 16, 16)
const MIN_DIM := 1
const MAX_DIM := 128
const GROUND_MIN_HEIGHT := -16.0
const GROUND_MAX_HEIGHT := 16.0

var size: Vector3i = DEFAULT_SIZE
## Vector3i -> block asset name.
var blocks: Dictionary = {}
## Vector3i -> int，仅当实例血量与素材基础血量不同时存在。
var block_health: Dictionary = {}
## 每项：{asset: String, pos: Vector3i, rotation: int, health?: int, uid: int}
var buildings: Array = []
## 每项：{asset: String, pos: Vector3i, rotation: int, size: Vector3i, uid: int, metadata?: Dictionary}
var areas: Array = []
var ground: GroundData = GroundData.new()

var _next_uid: int = 1


class GroundData:
	extends RefCounted

	var enabled: bool = true
	var width: int = 16
	var depth: int = 16
	## 角点高度，尺寸 (width + 1) * (depth + 1)，单位米。
	var heights: PackedFloat32Array = PackedFloat32Array()
	## 每格材质名称，尺寸 width * depth。
	var materials: PackedStringArray = PackedStringArray()
	var default_material: String = "mat_grass"

	func _init(p_width: int = 16, p_depth: int = 16, p_default_material: String = "mat_grass") -> void:
		default_material = p_default_material
		resize(p_width, p_depth, p_default_material)

	func resize(p_width: int, p_depth: int, p_default_material: String = "") -> void:
		if p_default_material != "":
			default_material = p_default_material
		width = maxi(1, p_width)
		depth = maxi(1, p_depth)
		var corner_count := (width + 1) * (depth + 1)
		var cell_count := width * depth
		var new_heights := PackedFloat32Array()
		new_heights.resize(corner_count)
		for i in corner_count:
			new_heights[i] = heights[i] if i < heights.size() else 0.0
		heights = new_heights
		var new_materials := PackedStringArray()
		new_materials.resize(cell_count)
		for i in cell_count:
			new_materials[i] = materials[i] if i < materials.size() else default_material
		materials = new_materials

	func corner_index(x: int, z: int) -> int:
		return z * (width + 1) + x

	func get_height(x: int, z: int) -> float:
		x = clampi(x, 0, width)
		z = clampi(z, 0, depth)
		return heights[corner_index(x, z)]

	func set_height(x: int, z: int, value: float) -> void:
		if x < 0 or z < 0 or x > width or z > depth:
			return
		heights[corner_index(x, z)] = clampf(value, GROUND_MIN_HEIGHT, GROUND_MAX_HEIGHT)

	func get_material(x: int, z: int) -> String:
		if x < 0 or z < 0 or x >= width or z >= depth:
			return default_material
		return materials[z * width + x]

	func set_material(x: int, z: int, material_name: String) -> void:
		if x < 0 or z < 0 or x >= width or z >= depth:
			return
		materials[z * width + x] = material_name

	func clone() -> GroundData:
		var data := GroundData.new(width, depth, default_material)
		data.enabled = enabled
		data.heights = heights.duplicate()
		data.materials = materials.duplicate()
		return data


func _init() -> void:
	setup_ground(DEFAULT_SIZE.x, DEFAULT_SIZE.z, ground.default_material)


func setup_ground(width: int, depth: int, default_material: String = "mat_grass") -> void:
	ground = GroundData.new(width, depth, default_material)


func ensure_ground() -> void:
	if ground == null:
		ground = GroundData.new(size.x, size.z)
	elif ground.width != size.x or ground.depth != size.z:
		ground.resize(size.x, size.z)


func resize(new_size: Vector3i, default_material: String = "mat_grass", definitions: Dictionary = {}) -> Dictionary:
	## 返回被裁剪的对象数量，供 UI 提示。
	new_size.x = clampi(new_size.x, MIN_DIM, MAX_DIM)
	new_size.y = clampi(new_size.y, MIN_DIM, MAX_DIM)
	new_size.z = clampi(new_size.z, MIN_DIM, MAX_DIM)
	var removed := {"blocks": 0, "buildings": 0, "areas": 0}
	var new_blocks := {}
	for cell in blocks.keys():
		if _in_bounds_for(cell, new_size):
			new_blocks[cell] = blocks[cell]
		else:
			removed["blocks"] += 1
	blocks = new_blocks
	var new_health := {}
	for cell in block_health.keys():
		if new_blocks.has(cell):
			new_health[cell] = block_health[cell]
	block_health = new_health
	var kept_buildings: Array = []
	for building in buildings:
		var pos: Vector3i = building["pos"]
		var bsize: Vector3i = Vector3i.ONE
		if not definitions.is_empty():
			bsize = building_size_for(building, definitions)
		elif building.has("_size"):
			bsize = building["_size"]
		if pos.x >= 0 and pos.y >= 0 and pos.z >= 0 \
				and pos.x + bsize.x <= new_size.x \
				and pos.y + bsize.y <= new_size.y \
				and pos.z + bsize.z <= new_size.z:
			kept_buildings.append(building)
		else:
			removed["buildings"] += 1
	buildings = kept_buildings
	var kept_areas: Array = []
	for area in areas:
		var pos: Vector3i = area["pos"]
		var asize: Vector3i = area.get("size", Vector3i.ONE)
		if pos.x >= 0 and pos.y >= 0 and pos.z >= 0 \
				and pos.x + asize.x <= new_size.x \
				and pos.y + asize.y <= new_size.y \
				and pos.z + asize.z <= new_size.z:
			kept_areas.append(area)
		else:
			removed["areas"] += 1
	areas = kept_areas
	size = new_size
	ensure_ground()
	return removed


func _in_bounds_for(cell: Vector3i, dims: Vector3i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.z >= 0 \
		and cell.x < dims.x and cell.y < dims.y and cell.z < dims.z


func in_bounds(cell: Vector3i) -> bool:
	return _in_bounds_for(cell, size)


func get_block(cell: Vector3i) -> String:
	return String(blocks.get(cell, ""))


func set_block(cell: Vector3i, block_name: String, health: int = -1) -> bool:
	if not in_bounds(cell) or block_name == "":
		return false
	blocks[cell] = block_name
	if health > 0:
		block_health[cell] = health
	else:
		block_health.erase(cell)
	return true


func erase_block(cell: Vector3i) -> bool:
	var existed := blocks.has(cell)
	blocks.erase(cell)
	block_health.erase(cell)
	return existed


func block_count() -> int:
	return blocks.size()


func building_size_for(building: Dictionary, definitions: Dictionary) -> Vector3i:
	var asset := String(building.get("asset", ""))
	if not definitions.has(asset):
		return Vector3i.ONE
	var def: Dictionary = definitions[asset]
	var base := _array_to_vec3(def.get("size", [1, 1, 1]))
	return rotated_size(base, int(building.get("rotation", 0)))


static func rotated_size(base: Vector3i, rotation: int) -> Vector3i:
	var rot := posmod(rotation, 360)
	if rot == 90 or rot == 270:
		return Vector3i(base.z, base.y, base.x)
	return base


func building_cells(building: Dictionary, definitions: Dictionary) -> Array:
	var result: Array = []
	var pos: Vector3i = building["pos"]
	var bsize := building_size_for(building, definitions)
	for y in bsize.y:
		for z in bsize.z:
			for x in bsize.x:
				result.append(pos + Vector3i(x, y, z))
	return result


func building_cell_set(building: Dictionary, definitions: Dictionary) -> Dictionary:
	var result := {}
	var pos: Vector3i = building["pos"]
	var bsize := building_size_for(building, definitions)
	for y in bsize.y:
		for z in bsize.z:
			for x in bsize.x:
				result[pos + Vector3i(x, y, z)] = true
	return result


func add_building(building: Dictionary, definitions: Dictionary) -> Dictionary:
	var pos: Vector3i = building["pos"]
	var bsize := building_size_for(building, definitions)
	var clipped := {
		"asset": String(building.get("asset", "")),
		"pos": pos,
		"rotation": posmod(int(building.get("rotation", 0)), 360),
		"uid": int(building.get("uid", _allocate_uid())),
		"_size": bsize,
	}
	if building.has("health"):
		clipped["health"] = int(building["health"])
	buildings.append(clipped)
	return clipped


func add_area(area: Dictionary) -> Dictionary:
	var pos: Vector3i = area.get("pos", Vector3i.ZERO)
	var asize: Vector3i = area.get("size", Vector3i(1, 1, 1))
	var clipped := {
		"asset": String(area.get("asset", "")),
		"pos": pos,
		"rotation": posmod(int(area.get("rotation", 0)), 360),
		"size": Vector3i(maxi(1, asize.x), maxi(1, asize.y), maxi(1, asize.z)),
		"uid": int(area.get("uid", _allocate_uid())),
	}
	if area.has("metadata"):
		clipped["metadata"] = area["metadata"].duplicate(true)
	areas.append(clipped)
	return clipped


func remove_building_uid(uid: int) -> bool:
	for i in buildings.size():
		if int(buildings[i].get("uid", -1)) == uid:
			buildings.remove_at(i)
			return true
	return false


func remove_area_uid(uid: int) -> bool:
	for i in areas.size():
		if int(areas[i].get("uid", -1)) == uid:
			areas.remove_at(i)
			return true
	return false


func get_building_by_uid(uid: int) -> Dictionary:
	for building in buildings:
		if int(building.get("uid", -1)) == uid:
			return building
	return {}


func get_area_by_uid(uid: int) -> Dictionary:
	for area in areas:
		if int(area.get("uid", -1)) == uid:
			return area
	return {}


## 返回 {cells: Array[Vector3i], buildings: Array[uid]}，最多 max_cells 个格子。
func overlapping_buildings(candidate: Dictionary, definitions: Dictionary, ignore_uid: int = -1, max_cells: int = 512) -> Dictionary:
	var result := {"cells": [], "buildings": [], "total_cells": 0}
	var candidate_cells := building_cell_set(candidate, definitions)
	if candidate_cells.is_empty():
		return result
	var seen := {}
	for building in buildings:
		var uid := int(building.get("uid", -1))
		if uid == ignore_uid:
			continue
		var other_cells := building_cell_set(building, definitions)
		var hit := false
		for cell in candidate_cells.keys():
			if other_cells.has(cell):
				hit = true
				result["total_cells"] = int(result["total_cells"]) + 1
				if result["cells"].size() < max_cells:
					result["cells"].append(cell)
				if not seen.has(uid):
					seen[uid] = true
		if hit:
			result["buildings"].append(uid)
	return result


func building_at(cell: Vector3i, definitions: Dictionary) -> Dictionary:
	for building in buildings:
		var pos: Vector3i = building["pos"]
		var bsize := building_size_for(building, definitions)
		if cell.x >= pos.x and cell.y >= pos.y and cell.z >= pos.z \
				and cell.x < pos.x + bsize.x \
				and cell.y < pos.y + bsize.y \
				and cell.z < pos.z + bsize.z:
			return building
	return {}


func area_at(cell: Vector3i) -> Dictionary:
	for area in areas:
		var pos: Vector3i = area["pos"]
		var asize: Vector3i = area["size"]
		if cell.x >= pos.x and cell.y >= pos.y and cell.z >= pos.z \
				and cell.x < pos.x + asize.x \
				and cell.y < pos.y + asize.y \
				and cell.z < pos.z + asize.z:
			return area
	return {}


func to_dict() -> Dictionary:
	var block_entries: Array = []
	var sorted_cells: Array = blocks.keys()
	sorted_cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		if a.z != b.z:
			return a.z < b.z
		return a.x < b.x)
	for cell in sorted_cells:
		var entry := {
			"p": [cell.x, cell.y, cell.z],
			"block": String(blocks[cell]),
		}
		if block_health.has(cell):
			entry["health"] = int(block_health[cell])
		block_entries.append(entry)
	var building_entries: Array = []
	for building in buildings:
		var entry := {
			"asset": String(building.get("asset", "")),
			"pos": _vec3_to_array(building.get("pos", Vector3i.ZERO)),
			"rotation": int(building.get("rotation", 0)),
		}
		if building.has("health"):
			entry["health"] = int(building["health"])
		if building.has("uid"):
			entry["uid"] = int(building["uid"])
		building_entries.append(entry)
	var area_entries: Array = []
	for area in areas:
		var entry := {
			"asset": String(area.get("asset", "")),
			"pos": _vec3_to_array(area.get("pos", Vector3i.ZERO)),
			"rotation": int(area.get("rotation", 0)),
			"size": _vec3_to_array(area.get("size", Vector3i.ONE)),
		}
		if area.has("uid"):
			entry["uid"] = int(area["uid"])
		if area.has("metadata"):
			entry["metadata"] = area["metadata"]
		area_entries.append(entry)
	return {
		"format": "ruinfall.scene",
		"version": 1,
		"size": {"x": size.x, "y": size.y, "z": size.z},
		"ground": _ground_to_dict(),
		"layers": {
			"blocks": {
				"cells": block_entries,
			},
			"buildings": {
				"objects": building_entries,
			},
			"areas": {
				"objects": area_entries,
			},
		},
	}


func from_dict(data: Dictionary) -> bool:
	if not data.has("size"):
		return false
	size = Vector3i(
		clampi(int(data["size"].get("x", 16)), MIN_DIM, MAX_DIM),
		clampi(int(data["size"].get("y", 16)), MIN_DIM, MAX_DIM),
		clampi(int(data["size"].get("z", 16)), MIN_DIM, MAX_DIM)
	)
	blocks.clear()
	block_health.clear()
	buildings.clear()
	areas.clear()
	var layers: Dictionary = data.get("layers", {})
	var block_layer: Dictionary = layers.get("blocks", {})
	var cell_list: Array = block_layer.get("cells", [])
	if cell_list is Array:
		for entry in cell_list:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var p: Array = entry.get("p", [])
			if p.size() != 3:
				continue
			var cell := Vector3i(int(p[0]), int(p[1]), int(p[2]))
			var block_name := String(entry.get("block", ""))
			if block_name == "" or not in_bounds(cell):
				continue
			blocks[cell] = block_name
			if entry.has("health"):
				block_health[cell] = int(entry["health"])
	var building_layer: Dictionary = layers.get("buildings", {})
	var building_list: Array = building_layer.get("objects", [])
	if building_list is Array:
		for entry in building_list:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var pos := _array_to_vec3(entry.get("pos", [0, 0, 0]))
			var b := {
				"asset": String(entry.get("asset", "")),
				"pos": pos,
				"rotation": posmod(int(entry.get("rotation", 0)), 360),
				"uid": int(entry.get("uid", _allocate_uid())),
			}
			if entry.has("health"):
				b["health"] = int(entry["health"])
			if String(b["asset"]) != "":
				buildings.append(b)
	var area_layer: Dictionary = layers.get("areas", {})
	var area_list: Array = area_layer.get("objects", [])
	if area_list is Array:
		for entry in area_list:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var area := {
				"asset": String(entry.get("asset", "")),
				"pos": _array_to_vec3(entry.get("pos", [0, 0, 0])),
				"rotation": posmod(int(entry.get("rotation", 0)), 360),
				"size": _array_to_vec3(entry.get("size", [1, 1, 1])),
				"uid": int(entry.get("uid", _allocate_uid())),
			}
			if entry.has("metadata"):
				area["metadata"] = entry["metadata"]
			if String(area["asset"]) != "":
				areas.append(area)
	for b in buildings:
		if not _in_bounds_for(b["pos"], size):
			b["pos"] = Vector3i.ZERO
	for a in areas:
		if not _in_bounds_for(a["pos"], size):
			a["pos"] = Vector3i.ZERO
	_ground_from_dict(data.get("ground", {}))
	_recompute_uids()
	return true


func _ground_to_dict() -> Dictionary:
	var height_rows: Array = []
	for z in ground.depth + 1:
		var row: Array = []
		for x in ground.width + 1:
			row.append(snappedf(ground.get_height(x, z), 0.0001))
		height_rows.append(row)
	var material_rows: Array = []
	for z in ground.depth:
		var row: Array = []
		for x in ground.width:
			row.append(ground.get_material(x, z))
		material_rows.append(row)
	return {
		"enabled": ground.enabled,
		"width": ground.width,
		"depth": ground.depth,
		"heights": height_rows,
		"materials": material_rows,
		"default_material": ground.default_material,
	}


func _ground_from_dict(data: Dictionary) -> void:
	var g := GroundData.new(size.x, size.z, String(data.get("default_material", "mat_grass")))
	g.enabled = bool(data.get("enabled", true))
	g.resize(size.x, size.z, g.default_material)
	var height_rows: Array = data.get("heights", [])
	if height_rows is Array:
		for z in mini(g.depth + 1, height_rows.size()):
			var row: Array = height_rows[z]
			if row is Array:
				for x in mini(g.width + 1, row.size()):
					g.set_height(x, z, float(row[x]))
	var material_rows: Array = data.get("materials", [])
	if material_rows is Array:
		for z in mini(g.depth, material_rows.size()):
			var row: Array = material_rows[z]
			if row is Array:
				for x in mini(g.width, row.size()):
					var mat := String(row[x])
					if mat != "":
						g.set_material(x, z, mat)
	ground = g


func clone() -> RefCounted:
	var copy = get_script().new()
	copy.from_dict(to_dict())
	return copy


func get_used_asset_names() -> Dictionary:
	return {
		"blocks": _unique_values(blocks.values()),
		"buildings": _unique_values(buildings.map(func(b): return String(b.get("asset", "")))),
		"areas": _unique_values(areas.map(func(a): return String(a.get("asset", "")))),
	}


func _unique_values(values: Array) -> Array:
	var seen := {}
	var result: Array = []
	for value in values:
		if value == "" or seen.has(value):
			continue
		seen[value] = true
		result.append(value)
	return result


func _allocate_uid() -> int:
	var uid := _next_uid
	_next_uid += 1
	return uid


func _recompute_uids() -> void:
	var used := {}
	var max_uid := 0
	for b in buildings:
		var uid := int(b.get("uid", 0))
		max_uid = maxi(max_uid, uid)
		if uid > 0 and not used.has(uid):
			used[uid] = true
		else:
			b.erase("uid")
	for a in areas:
		var uid := int(a.get("uid", 0))
		max_uid = maxi(max_uid, uid)
		if uid > 0 and not used.has(uid):
			used[uid] = true
		else:
			a.erase("uid")
	_next_uid = max_uid + 1
	for b in buildings:
		if not b.has("uid"):
			b["uid"] = _allocate_uid()
	for a in areas:
		if not a.has("uid"):
			a["uid"] = _allocate_uid()


static func _vec3_to_array(value: Variant) -> Array:
	var v: Vector3i = value
	return [v.x, v.y, v.z]


static func _array_to_vec3(value: Variant) -> Vector3i:
	if value is Array and value.size() >= 3:
		return Vector3i(int(value[0]), int(value[1]), int(value[2]))
	if value is Vector3i:
		return value
	return Vector3i.ZERO


## 灰度图导入：采样为平滑高度场。image 的 y 轴映射到场景 z 轴。
func apply_height_image(image: Image, height_range: float = 4.0, smooth: bool = true) -> void:
	if image == null or image.is_empty():
		return
	ensure_ground()
	if smooth:
		image = image.duplicate()
		image.resize(maxi(2, ground.width + 1), maxi(2, ground.depth + 1), Image.INTERPOLATE_BILINEAR)
	for z in ground.depth + 1:
		for x in ground.width + 1:
			var px := 0
			var py := 0
			if image.get_width() > 1:
				px = int(round(float(x) / float(ground.width) * float(image.get_width() - 1)))
			if image.get_height() > 1:
				py = int(round(float(z) / float(ground.depth) * float(image.get_height() - 1)))
			var color := image.get_pixel(px, py)
			var value := color.get_luminance()
			ground.set_height(x, z, (value - 0.5) * 2.0 * height_range)


func export_height_image(height_range: float = 4.0) -> Image:
	ensure_ground()
	var image := Image.create(ground.width + 1, ground.depth + 1, false, Image.FORMAT_RGB8)
	for z in ground.depth + 1:
		for x in ground.width + 1:
			var normalized := 0.5 + ground.get_height(x, z) / (maxf(0.001, height_range) * 2.0)
			normalized = clampf(normalized, 0.0, 1.0)
			var c := Color(normalized, normalized, normalized)
			image.set_pixel(x, z, c)
	return image


## 以某个角点为中心抬升/下降，产生平滑地形。
func sculpt_ground(center_x: int, center_z: int, radius: float, delta: float) -> void:
	ensure_ground()
	var r := maxi(1, int(ceil(radius)))
	for z in range(center_z - r, center_z + r + 1):
		for x in range(center_x - r, center_x + r + 1):
			if x < 0 or z < 0 or x > ground.width or z > ground.depth:
				continue
			var distance := Vector2(float(x - center_x), float(z - center_z)).length()
			if distance > radius:
				continue
			var falloff := 1.0 - smoothstep(0.0, radius, distance)
			ground.set_height(x, z, ground.get_height(x, z) + delta * falloff)


func smooth_ground_area(center_x: int, center_z: int, radius: int, strength: float = 0.35) -> void:
	ensure_ground()
	var source := ground.heights.duplicate()
	for z in range(center_z - radius, center_z + radius + 1):
		for x in range(center_x - radius, center_x + radius + 1):
			if x < 1 or z < 1 or x >= ground.width or z >= ground.depth:
				continue
			if Vector2(x - center_x, z - center_z).length() > radius:
				continue
			var average := 0.0
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					average += source[ground.corner_index(x + dx, z + dz)]
			average /= 9.0
			ground.set_height(x, z, lerpf(ground.get_height(x, z), average, strength))


func paint_ground_material(center_x: int, center_z: int, brush_size: int, material_name: String) -> int:
	ensure_ground()
	var painted := 0
	for z in range(center_z - brush_size, center_z + brush_size + 1):
		for x in range(center_x - brush_size, center_x + brush_size + 1):
			if x < 0 or z < 0 or x >= ground.width or z >= ground.depth:
				continue
			ground.set_material(x, z, material_name)
			painted += 1
	return painted
