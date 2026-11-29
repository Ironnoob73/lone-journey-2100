extends RefCounted
## 把 assets/map_generator/demo 生成的二维城市数据转换为编辑器场景。
##
## 修改后的 demo_tile_generator.gd 提供静态 generate_editor_data()，不创建任何
## Node2D / Label。这里再把 tile 映射到材质、建筑素材与区域层对象。

const DemoGenerator = preload("res://assets/map_generator/demo/demo_tile_generator.gd")
const SceneData = preload("res://assets/map_editior/core/scene_data.gd")

const ZONE_NAMES := ["居民区", "商业区", "工业区", "园区"]
const ZONE_AREA_ASSETS := ["area_residential", "area_commercial", "area_industrial", "area_park"]
const ZONE_MATERIALS := [
	["mat_brick", "mat_wood", "mat_concrete"],
	["mat_concrete", "mat_brick", "mat_metal"],
	["mat_metal", "mat_concrete", "mat_brick"],
	["mat_wood", "mat_stone", "mat_concrete"],
]
const POI_MATERIALS := {
	"hospital": "mat_concrete",
	"fire": "mat_brick",
	"police": "mat_concrete",
	"school": "mat_brick",
	"city_hall": "mat_stone",
}
const POI_NAMES := {
	"hospital": "市立医院",
	"fire": "消防站",
	"police": "警察局",
	"school": "第一中学",
	"city_hall": "市政厅",
}


static func generate_preview(width: int, height: int, seed: int) -> Dictionary:
	return DemoGenerator.generate_editor_data(width, height, seed)


static func apply(project: RefCounted, data: Dictionary, scene_height: int = 16) -> Dictionary:
	var width := int(data.get("width", 0))
	var depth := int(data.get("height", 0))
	if width <= 0 or depth <= 0:
		return {"ok": false, "error": "生成器返回了空地图"}
	scene_height = clampi(scene_height, 8, SceneData.MAX_DIM)
	var tiles: Array = data.get("tiles", [])
	var zones: Array = data.get("zones", [])
	var materials: Array = data.get("materials", [])
	var generated_buildings: Array = data.get("buildings", [])
	var seed_value := int(data.get("seed", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var scene = SceneData.new()
	scene.resize(Vector3i(width, scene_height, depth))
	scene.setup_ground(width, depth, "mat_grass")
	scene.ground.enabled = true

	# 地面材质：道路/水/公园/广场/建筑基座。
	for z in depth:
		for x in width:
			var material_name := "mat_grass"
			if z < materials.size() and materials[z] is Array and x < materials[z].size():
				material_name = String(materials[z][x])
			if material_name == "" or not project.materials.has(material_name):
				material_name = "mat_grass"
			scene.ground.set_material(x, z, material_name)

	# 公园里撒树木/绿篱方块，让方块层也真正参与场景；树干与树冠各占一格。
	var can_grow_trees: bool = project.blocks.has("fence") and project.blocks.has("tree_canopy")
	for z in depth:
		for x in width:
			var tile := _tile_at(tiles, x, z)
			if tile != "G":
				continue
			var roll := _hash01(x, z, seed_value + 5)
			if can_grow_trees and roll < 0.13:
				scene.set_block(Vector3i(x, 0, z), "fence")
				if scene_height >= 2:
					scene.set_block(Vector3i(x, 1, z), "tree_canopy")
			elif project.blocks.has("hedge") and roll < 0.18:
				scene.set_block(Vector3i(x, 0, z), "hedge")

	# 建筑基座使用广场材质，避免建筑直接压在一片草地上。
	for building in generated_buildings:
		var bx := int(building.get("x", 0))
		var bz := int(building.get("y", 0))
		var bw := int(building.get("w", 1))
		var bh := int(building.get("h", 1))
		for z in range(bz, mini(bz + bh, depth)):
			for x in range(bx, mini(bx + bw, width)):
				scene.ground.set_material(x, z, "mat_plaza")

	var building_count := 0
	for building in generated_buildings:
		var bx := int(building.get("x", 0))
		var bz := int(building.get("y", 0))
		var bw := int(building.get("w", 1))
		var bd := int(building.get("h", 1))
		var zone := int(building.get("zone", 0))
		var poi := String(building.get("poi", ""))
		if bw <= 0 or bd <= 0:
			continue
		var height := _building_height(zone, poi, bx, bz, seed_value, scene_height)
		var asset_name := _ensure_building_asset(project, zone, poi, bw, height, bd, bx, bz, seed_value)
		if asset_name == "":
			continue
		var base := Vector3i(bx, 0, bz)
		if base.x + bw > width or base.z + bd > depth or base.y + height > scene_height:
			continue
		scene.add_building({
			"asset": asset_name,
			"pos": base,
			"rotation": 0,
		}, project.buildings)
		building_count += 1

	# 区域层：每个分区一个覆盖包围盒的 Area3D 实例，默认尺寸为分区范围和高度。
	var area_count := _add_zone_areas(project, scene, zones, width, depth, scene_height)

	# 清掉上一次生成后遗留、当前场景未使用的 gen_ 建筑素材。
	_prune_generated_assets(project, scene)

	project.scene = scene
	return {
		"ok": true,
		"blocks": scene.block_count(),
		"buildings": building_count,
		"areas": area_count,
		"seed": seed_value,
		"width": width,
		"depth": depth,
		"stats": data.get("stats", {}),
	}


static func _tile_at(tiles: Array, x: int, z: int) -> String:
	if z < 0 or z >= tiles.size() or not (tiles[z] is Array):
		return " "
	if x < 0 or x >= tiles[z].size():
		return " "
	return String(tiles[z][x])


static func _zone_at(zones: Array, x: int, z: int) -> int:
	if z < 0 or z >= zones.size() or not (zones[z] is Array):
		return -1
	if x < 0 or x >= zones[z].size():
		return -1
	return int(zones[z][x])


static func _building_height(zone: int, poi: String, x: int, z: int, seed_value: int, scene_height: int) -> int:
	var height := 2
	if poi != "":
		height = 4
	elif zone == 1:
		height = 3 + int(_hash01(x, z, seed_value + 17) * 4.0)
	elif zone == 2:
		height = 2 + int(_hash01(x, z, seed_value + 29) * 2.0)
	elif zone == 0:
		height = 2 + int(_hash01(x, z, seed_value + 43) * 3.0)
	else:
		height = 2
	return clampi(height, 2, mini(7, scene_height - 1))


static func _ensure_building_asset(project: RefCounted, zone: int, poi: String, width: int, height: int, depth: int, bx: int, bz: int, seed_value: int) -> String:
	var zone_prefix := "res"
	match zone:
		1:
			zone_prefix = "com"
		2:
			zone_prefix = "ind"
		3:
			zone_prefix = "park"
	var prefix := zone_prefix
	var display_prefix := String(ZONE_NAMES[clampi(zone, 0, ZONE_NAMES.size() - 1)])
	if poi != "":
		prefix = "poi_" + poi
		display_prefix = String(POI_NAMES.get(poi, poi))
	var asset_name := "gen_%s_%dx%dx%d" % [prefix, width, height, depth]
	if project.buildings.has(asset_name):
		return asset_name
	var material_name := "mat_concrete"
	if poi != "" and POI_MATERIALS.has(poi):
		material_name = String(POI_MATERIALS[poi])
	elif zone >= 0 and zone < ZONE_MATERIALS.size():
		var list: Array = ZONE_MATERIALS[zone]
		material_name = String(list[int(_hash01(bx, bz, seed_value + 71) * list.size()) % list.size()])
	if not project.materials.has(material_name):
		material_name = "mat_concrete" if project.materials.has("mat_concrete") else String(project.materials.keys()[0])
	var model_name := "cube_full" if project.models.has("cube_full") else String(project.models.keys()[0])
	var max_health := 180 + width * depth * height * 12
	project.buildings[asset_name] = {
		"name": asset_name,
		"display_name": "%s %d×%d" % [display_prefix, width, depth],
		"size": [width, height, depth],
		"material": material_name,
		"model": model_name,
		"collision": true,
		"max_health": max_health,
		"poi": poi,
		"description": "由演示城市生成器自动创建",
		"script": "",
	}
	return asset_name


static func _add_zone_areas(project: RefCounted, scene: RefCounted, zones: Array, width: int, depth: int, scene_height: int) -> int:
	var bounds := {}
	for z in depth:
		for x in width:
			var zone := _zone_at(zones, x, z)
			if zone < 0 or zone > 3:
				continue
			if not bounds.has(zone):
				bounds[zone] = {"min_x": x, "min_z": z, "max_x": x, "max_z": z}
			else:
				var b: Dictionary = bounds[zone]
				b["min_x"] = mini(int(b["min_x"]), x)
				b["min_z"] = mini(int(b["min_z"]), z)
				b["max_x"] = maxi(int(b["max_x"]), x)
				b["max_z"] = maxi(int(b["max_z"]), z)
	var area_count := 0
	for zone in bounds.keys():
		var b: Dictionary = bounds[zone]
		var size_x := int(b["max_x"]) - int(b["min_x"]) + 1
		var size_z := int(b["max_z"]) - int(b["min_z"]) + 1
		var area_height := 4
		if zone == 1:
			area_height = 8
		elif zone == 3:
			area_height = 3
		area_height = mini(area_height, scene_height)
		var asset_name := String(ZONE_AREA_ASSETS[int(zone)])
		if not project.areas.has(asset_name):
			if project.areas.is_empty():
				continue
			asset_name = String(project.areas.keys()[0])
		scene.add_area({
			"asset": asset_name,
			"pos": Vector3i(int(b["min_x"]), 0, int(b["min_z"])),
			"size": Vector3i(size_x, area_height, size_z),
			"rotation": 0,
			"metadata": {"source": "demo_city", "zone": int(zone)},
		})
		area_count += 1
	return area_count


static func _prune_generated_assets(project: RefCounted, scene: RefCounted) -> void:
	var used := {}
	for building in scene.buildings:
		used[String(building.get("asset", ""))] = true
	var remove_keys: Array = []
	for key in project.buildings.keys():
		var id := String(key)
		if id.begins_with("gen_") and not used.has(id):
			remove_keys.append(key)
	for key in remove_keys:
		project.buildings.erase(key)


static func _hash01(a: int, b: int, c: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = absi(h)
	return float(h % 10000) / 10000.0
