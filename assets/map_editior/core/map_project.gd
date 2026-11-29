extends RefCounted
## 地图编辑器工程模型。
##
## 工程不是 Godot 的“项目/工程文件”，而是本编辑器自定义的可序列化文档：
##   project.map.json                 工程元文件
##   scenes/main.scene.json           场景
##   assets/block/blocks.collection.json
##   assets/building/<name>.building.json
##   assets/area/areas.collection.json
##   resource/material/<name>.material.json
##   resource/model/<name>.model.json
##   resource/texture/<name>.texture.json
##
## 方块/建筑/区域只保存素材名称，材质/模型/贴图作为独立资源被引用。

const SceneData = preload("res://assets/map_editior/core/scene_data.gd")
const ProjectIO = preload("res://assets/map_editior/core/project_io.gd")

const FORMAT := "ruinfall.map_project"
const FORMAT_VERSION := 1
const META_FILE := "project.map.json"
const SCENE_FILE := "scenes/main.scene.json"
const BLOCK_FILE := "assets/block/blocks.collection.json"
const BUILDING_DIR := "assets/building"
const AREA_FILE := "assets/area/areas.collection.json"
const MATERIAL_DIR := "resource/material"
const MODEL_DIR := "resource/model"
const TEXTURE_DIR := "resource/texture"
const README_FILE := "README.md"

var project_name: String = "未命名地图工程"
var scene_name: String = "main"
var created_at: String = ""
var updated_at: String = ""
var scene: RefCounted = SceneData.new()
var blocks: Dictionary = {}
var buildings: Dictionary = {}
var areas: Dictionary = {}
var materials: Dictionary = {}
var models: Dictionary = {}
var textures: Dictionary = {}

## 当前工程在磁盘上的位置。保存时若目录/压缩包不同则更新。
var source_path: String = ""
var source_kind: String = "" # "folder" / "zip"
var extra_files: Dictionary = {}


func _init(create_defaults: bool = true) -> void:
	if create_defaults:
		_populate_defaults()
		created_at = _now_string()
		updated_at = created_at


func _now_string() -> String:
	return Time.get_datetime_string_from_system(false, true)


func new_project(dimensions: Vector3i = SceneData.DEFAULT_SIZE) -> void:
	project_name = "未命名地图工程"
	scene_name = "main"
	blocks.clear()
	buildings.clear()
	areas.clear()
	materials.clear()
	models.clear()
	textures.clear()
	_populate_defaults()
	scene = SceneData.new()
	scene.resize(dimensions)
	scene.setup_ground(dimensions.x, dimensions.z, _default_ground_material())
	created_at = _now_string()
	updated_at = created_at
	source_path = ""
	source_kind = ""
	extra_files.clear()


func _default_ground_material() -> String:
	if materials.has("mat_grass"):
		return "mat_grass"
	if not materials.is_empty():
		return String(materials.keys()[0])
	return ""


func _populate_defaults() -> void:
	_add_texture("tex_grass_noise", {
		"generator": "noise",
		"color_a": "#69964d",
		"color_b": "#42662f",
		"width": 256,
		"height": 256,
		"frequency": 0.075,
		"seed": 17,
		"description": "草地噪点占位贴图",
	})
	_add_texture("tex_asphalt_noise", {
		"generator": "noise",
		"color_a": "#52565c",
		"color_b": "#33363b",
		"width": 256,
		"height": 256,
		"frequency": 0.22,
		"seed": 31,
		"description": "沥青噪点占位贴图",
	})
	_add_texture("tex_stone_noise", {
		"generator": "noise",
		"color_a": "#a4a5a1",
		"color_b": "#747773",
		"width": 256,
		"height": 256,
		"frequency": 0.14,
		"seed": 7,
		"description": "石材噪点占位贴图",
	})
	_add_texture("tex_wood_noise", {
		"generator": "noise",
		"color_a": "#a87945",
		"color_b": "#684727",
		"width": 256,
		"height": 256,
		"frequency": 0.11,
		"seed": 5,
		"description": "木纹噪点占位贴图",
	})
	_add_texture("tex_water_gradient", {
		"generator": "gradient",
		"color_a": "#4d92b2",
		"color_b": "#23516a",
		"width": 256,
		"height": 256,
		"fill": 1,
		"description": "水面渐变占位贴图",
	})
	_add_texture("tex_roof_gradient", {
		"generator": "gradient",
		"color_a": "#b7685f",
		"color_b": "#6f3b36",
		"width": 128,
		"height": 128,
		"fill": 2,
		"description": "屋顶渐变占位贴图",
	})
	_add_texture("tex_sand_noise", {
		"generator": "noise",
		"color_a": "#d8c392",
		"color_b": "#b39e6f",
		"width": 256,
		"height": 256,
		"frequency": 0.16,
		"seed": 41,
		"description": "沙地噪点占位贴图",
	})
	_add_texture("tex_glass_tint", {
		"generator": "gradient",
		"color_a": "#d3edf2",
		"color_b": "#7eacbb",
		"width": 128,
		"height": 128,
		"fill": 1,
		"description": "玻璃渐变占位贴图",
	})

	_add_material("mat_grass", "#ffffff", 0.98, 0.0, "tex_grass_noise")
	_add_material("mat_dirt", "#6d5138", 1.0, 0.0, "")
	_add_material("mat_stone", "#ffffff", 0.92, 0.0, "tex_stone_noise")
	_add_material("mat_asphalt", "#ffffff", 0.95, 0.0, "tex_asphalt_noise")
	_add_material("mat_sidewalk", "#b2ad9f", 0.9, 0.0, "")
	_add_material("mat_plaza", "#c3bbaa", 0.88, 0.0, "")
	_add_material("mat_brick", "#a95c48", 0.88, 0.0, "")
	_add_material("mat_concrete", "#b8b6ad", 0.9, 0.0, "")
	_add_material("mat_wood", "#ffffff", 0.86, 0.0, "tex_wood_noise")
	_add_material("mat_glass", "#ffffff", 0.15, 0.15, "tex_glass_tint")
	_add_material("mat_water", "#ffffff", 0.22, 0.10, "tex_water_gradient")
	_add_material("mat_metal", "#858c94", 0.42, 0.65, "")
	_add_material("mat_sand", "#ffffff", 0.95, 0.0, "tex_sand_noise")
	_add_material("mat_roof_red", "#ffffff", 0.75, 0.0, "tex_roof_gradient")
	_add_material("mat_roof_blue", "#57708c", 0.7, 0.05, "")
	_add_material("mat_park", "#5c8b47", 0.95, 0.0, "")
	_add_material("mat_leaf", "#4f7d38", 0.9, 0.0, "")
	_add_material("mat_magenta", "#c15b9c", 0.6, 0.0, "")

	_add_model("cube_full", [1.0, 1.0, 1.0], [0.0, 0.0, 0.0], "整块立方体占位模型")
	_add_model("cube_slab", [1.0, 0.5, 1.0], [0.0, -0.25, 0.0], "半砖立方体占位模型")
	_add_model("cube_post", [0.4, 1.0, 0.4], [0.0, 0.0, 0.0], "柱子立方体占位模型")
	_add_model("cube_wide", [1.0, 1.0, 0.6], [0.0, 0.0, 0.0], "宽体立方体占位模型")
	_add_model("cube_canopy", [1.5, 1.5, 1.5], [0.0, 0.25, 0.0], "树冠立方体占位模型")

	_add_block("grass", "草地", "mat_grass", "cube_full", true, 40, "地面草地")
	_add_block("dirt", "泥土", "mat_dirt", "cube_full", true, 45, "")
	_add_block("stone", "石块", "mat_stone", "cube_full", true, 90, "")
	_add_block("asphalt", "沥青路面", "mat_asphalt", "cube_full", true, 60, "")
	_add_block("sidewalk", "人行道", "mat_sidewalk", "cube_slab", true, 50, "")
	_add_block("plaza", "广场砖", "mat_plaza", "cube_slab", true, 55, "")
	_add_block("brick", "砖块", "mat_brick", "cube_full", true, 100, "")
	_add_block("concrete", "混凝土", "mat_concrete", "cube_full", true, 95, "")
	_add_block("wood", "木板", "mat_wood", "cube_full", true, 70, "")
	_add_block("glass", "玻璃", "mat_glass", "cube_full", true, 30, "")
	_add_block("water", "水体", "mat_water", "cube_full", false, 5, "无碰撞，可流水")
	_add_block("metal", "金属", "mat_metal", "cube_full", true, 140, "")
	_add_block("sand", "沙地", "mat_sand", "cube_full", true, 35, "")
	_add_block("fence", "木栅栏", "mat_wood", "cube_post", true, 30, "")
	_add_block("hedge", "绿篱", "mat_leaf", "cube_slab", true, 25, "")
	_add_block("tree_canopy", "树冠", "mat_leaf", "cube_canopy", false, 25, "树冠占位块；可配合木栅栏做树干")
	_add_block("roof_tile", "红瓦", "mat_roof_red", "cube_slab", true, 65, "")

	_add_building("house_small", "小屋", [2, 2, 2], "mat_wood", "cube_full", true, 120, "")
	_add_building("house_medium", "住宅楼", [3, 3, 3], "mat_brick", "cube_full", true, 220, "")
	_add_building("apartment", "公寓", [4, 3, 4], "mat_brick", "cube_full", true, 320, "")
	_add_building("shop", "商店", [2, 2, 2], "mat_glass", "cube_full", true, 160, "")
	_add_building("office", "写字楼", [3, 4, 6], "mat_concrete", "cube_full", true, 420, "")
	_add_building("factory", "厂房", [4, 3, 3], "mat_metal", "cube_full", true, 340, "")
	_add_building("park_pavilion", "公园凉亭", [2, 2, 2], "mat_wood", "cube_full", true, 90, "")
	_add_building("hospital", "市立医院", [4, 4, 4], "mat_concrete", "cube_full", true, 600, "hospital")
	_add_building("fire_station", "消防站", [3, 3, 2], "mat_brick", "cube_full", true, 400, "fire")
	_add_building("police_station", "警察局", [3, 3, 3], "mat_concrete", "cube_full", true, 380, "police")
	_add_building("school", "第一中学", [4, 4, 3], "mat_brick", "cube_full", true, 500, "school")
	_add_building("city_hall", "市政厅", [4, 4, 4], "mat_stone", "cube_full", true, 650, "city_hall")

	_add_area("area_residential", "居民区", [8, 6, 8], "#6f9fe8", "district")
	_add_area("area_commercial", "商业区", [8, 8, 8], "#e8a66f", "district")
	_add_area("area_industrial", "工业区", [8, 5, 8], "#9b9b9b", "district")
	_add_area("area_park", "公园区域", [6, 4, 6], "#78c36a", "district")
	_add_area("area_water", "水域", [6, 1, 6], "#5a9fd4", "water")
	_add_area("area_trigger", "通用触发区域", [2, 2, 2], "#d05aa5", "trigger")


func _add_texture(id: String, data: Dictionary) -> void:
	var entry := data.duplicate(true)
	entry["name"] = id
	textures[id] = entry


func _add_material(id: String, albedo: String, roughness: float, metallic: float, texture: String) -> void:
	materials[id] = {
		"name": id,
		"albedo": albedo,
		"roughness": roughness,
		"metallic": metallic,
		"texture": texture,
	}


func _add_model(id: String, model_size: Array, offset: Array, description: String) -> void:
	models[id] = {
		"name": id,
		"mesh": "cube",
		"size": model_size.duplicate(),
		"offset": offset.duplicate(),
		"source": "",
		"description": description,
	}


func _add_block(id: String, display_name: String, material: String, model: String, collision: bool, health: int, description: String) -> void:
	blocks[id] = {
		"name": id,
		"display_name": display_name,
		"material": material,
		"model": model,
		"collision": collision,
		"max_health": health,
		"description": description,
	}


func _add_building(id: String, display_name: String, building_size: Array, material: String, model: String, collision: bool, health: int, poi: String) -> void:
	buildings[id] = {
		"name": id,
		"display_name": display_name,
		"size": building_size.duplicate(),
		"material": material,
		"model": model,
		"collision": collision,
		"max_health": health,
		"poi": poi,
		"description": "",
		"script": "",
	}


func _add_area(id: String, display_name: String, area_size: Array, color: String, area_type: String) -> void:
	areas[id] = {
		"name": id,
		"display_name": display_name,
		"size": area_size.duplicate(),
		"color": color,
		"area_type": area_type,
		"collision_layer": 0,
		"collision_mask": 0,
		"monitorable": true,
		"description": "",
	}


func get_scene_dictionary() -> Dictionary:
	return scene.to_dict()


func set_scene_dictionary(data: Dictionary) -> bool:
	var new_scene = SceneData.new()
	if not new_scene.from_dict(data):
		return false
	scene = new_scene
	return true


func asset_count() -> Dictionary:
	return {
		"blocks": blocks.size(),
		"buildings": buildings.size(),
		"areas": areas.size(),
		"materials": materials.size(),
		"models": models.size(),
		"textures": textures.size(),
	}


func building_base_health(asset: String) -> int:
	return int(buildings.get(asset, {}).get("max_health", 100))


func block_base_health(asset: String) -> int:
	return int(blocks.get(asset, {}).get("max_health", 100))


func area_size(asset: String) -> Vector3i:
	var raw = areas.get(asset, {}).get("size", [1, 1, 1])
	if raw is Array and raw.size() >= 3:
		return Vector3i(int(raw[0]), int(raw[1]), int(raw[2]))
	if raw is Vector3i:
		return raw
	return Vector3i.ONE


func to_file_map() -> Dictionary:
	updated_at = _now_string()
	var files := {}
	files[META_FILE] = JSON.stringify({
		"format": FORMAT,
		"format_version": FORMAT_VERSION,
		"name": project_name,
		"scene": SCENE_FILE,
		"created_at": created_at,
		"updated_at": updated_at,
		"block_collection": BLOCK_FILE,
		"building_directory": BUILDING_DIR,
		"area_collection": AREA_FILE,
		"resource_directories": {
			"material": MATERIAL_DIR,
			"model": MODEL_DIR,
			"texture": TEXTURE_DIR,
		},
		"asset_counts": asset_count(),
	}, "  ", false, true)
	files[SCENE_FILE] = JSON.stringify(scene.to_dict(), "  ", false, true)

	var block_list: Array = []
	var block_keys: Array = blocks.keys()
	block_keys.sort()
	for id in block_keys:
		block_list.append(blocks[id].duplicate(true))
	files[BLOCK_FILE] = JSON.stringify({
		"format": "ruinfall.block_collection",
		"version": 1,
		"description": "方块素材集合。方块通过名称引用材质与模型。",
		"blocks": block_list,
	}, "  ", false, true)

	var building_keys: Array = buildings.keys()
	building_keys.sort()
	for id in building_keys:
		var def: Dictionary = buildings[id]
		files[BUILDING_DIR + "/" + _safe_file_stem(id) + ".building.json"] = JSON.stringify({
			"format": "ruinfall.building",
			"version": 1,
			"building": def.duplicate(true),
		}, "  ", false, true)

	var area_list: Array = []
	var area_keys: Array = areas.keys()
	area_keys.sort()
	for id in area_keys:
		area_list.append(areas[id].duplicate(true))
	files[AREA_FILE] = JSON.stringify({
		"format": "ruinfall.area_collection",
		"version": 1,
		"areas": area_list,
	}, "  ", false, true)

	for id in materials.keys():
		files[MATERIAL_DIR + "/" + _safe_file_stem(id) + ".material.json"] = JSON.stringify({
			"format": "ruinfall.material",
			"version": 1,
			"material": materials[id].duplicate(true),
		}, "  ", false, true)
	for id in models.keys():
		files[MODEL_DIR + "/" + _safe_file_stem(id) + ".model.json"] = JSON.stringify({
			"format": "ruinfall.model",
			"version": 1,
			"model": models[id].duplicate(true),
		}, "  ", false, true)
	for id in textures.keys():
		files[TEXTURE_DIR + "/" + _safe_file_stem(id) + ".texture.json"] = JSON.stringify({
			"format": "ruinfall.texture",
			"version": 1,
			"texture": textures[id].duplicate(true),
		}, "  ", false, true)

	files[README_FILE] = readme_text()
	for path in extra_files.keys():
		if not files.has(path) and not String(path).ends_with("project.map.json"):
			files[path] = extra_files[path]
	return files


func save_to(path: String, as_zip: bool, force: bool = false) -> Dictionary:
	var files := to_file_map()
	var result := ProjectIO.write_project(path, files, as_zip, force)
	if result.get("ok", false):
		source_path = path
		source_kind = "zip" if as_zip else "folder"
	return result


static func load_from(path: String) -> Dictionary:
	var read_result := ProjectIO.read_project(path)
	if not read_result.get("ok", false):
		return read_result
	var parsed := from_file_map(read_result["files"])
	if not parsed.get("ok", false):
		return parsed
	var project = parsed["project"]
	project.source_path = path
	project.source_kind = read_result["kind"]
	return {"ok": true, "project": project}


static func from_file_map(files: Dictionary) -> Dictionary:
	if not files.has(META_FILE):
		return {"ok": false, "error": "工程缺少元文件 " + META_FILE}
	var meta_value: Variant = JSON.parse_string(String(files[META_FILE]))
	if typeof(meta_value) != TYPE_DICTIONARY:
		return {"ok": false, "error": "工程元文件不是有效 JSON"}
	var meta: Dictionary = meta_value
	if String(meta.get("format", "")) != FORMAT:
		return {"ok": false, "error": "不是 Ruinfall 地图编辑器工程（format 不匹配）"}
	if int(meta.get("format_version", 0)) > FORMAT_VERSION:
		return {"ok": false, "error": "工程版本高于当前编辑器支持的版本"}
	var project = load("res://assets/map_editior/core/map_project.gd").new(false)
	project.project_name = String(meta.get("name", "未命名地图工程"))
	project.created_at = String(meta.get("created_at", ""))
	project.updated_at = String(meta.get("updated_at", ""))
	project.scene_name = "main"

	var block_file := String(meta.get("block_collection", BLOCK_FILE))
	if files.has(block_file):
		var block_data: Variant = JSON.parse_string(String(files[block_file]))
		if typeof(block_data) == TYPE_DICTIONARY and block_data.get("blocks", []) is Array:
			for entry in block_data["blocks"]:
				if typeof(entry) == TYPE_DICTIONARY and String(entry.get("name", "")) != "":
					project.blocks[String(entry["name"])] = entry.duplicate(true)
	var building_dir := String(meta.get("building_directory", BUILDING_DIR))
	for path in files.keys():
		var path_string := String(path)
		if not path_string.begins_with(building_dir + "/") or not path_string.ends_with(".building.json"):
			continue
		var data: Variant = JSON.parse_string(String(files[path]))
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = data.get("building", data)
		var id := String(entry.get("name", _file_stem(path_string, ".building.json")))
		if id != "":
			project.buildings[id] = entry.duplicate(true)
	var area_file := String(meta.get("area_collection", AREA_FILE))
	if files.has(area_file):
		var area_data: Variant = JSON.parse_string(String(files[area_file]))
		if typeof(area_data) == TYPE_DICTIONARY and area_data.get("areas", []) is Array:
			for entry in area_data["areas"]:
				if typeof(entry) == TYPE_DICTIONARY and String(entry.get("name", "")) != "":
					project.areas[String(entry["name"])] = entry.duplicate(true)

	var resource_dirs: Dictionary = meta.get("resource_directories", {})
	_load_resource_files(project.materials, files, String(resource_dirs.get("material", MATERIAL_DIR)), ".material.json", "material")
	_load_resource_files(project.models, files, String(resource_dirs.get("model", MODEL_DIR)), ".model.json", "model")
	_load_resource_files(project.textures, files, String(resource_dirs.get("texture", TEXTURE_DIR)), ".texture.json", "texture")

	var scene_file := String(meta.get("scene", SCENE_FILE))
	if not files.has(scene_file):
		return {"ok": false, "error": "工程缺少场景文件 " + scene_file}
	var scene_value: Variant = JSON.parse_string(String(files[scene_file]))
	if typeof(scene_value) != TYPE_DICTIONARY:
		return {"ok": false, "error": "场景文件不是有效 JSON"}
	var new_scene = SceneData.new()
	if not new_scene.from_dict(scene_value):
		return {"ok": false, "error": "场景文件结构无效"}
	project.scene = new_scene

	for path in files.keys():
		var p := String(path)
		if p == META_FILE or p == SCENE_FILE or p == block_file or p == area_file:
			continue
		if p.begins_with(building_dir + "/") or p.begins_with(String(resource_dirs.get("material", MATERIAL_DIR)) + "/") \
				or p.begins_with(String(resource_dirs.get("model", MODEL_DIR)) + "/") \
				or p.begins_with(String(resource_dirs.get("texture", TEXTURE_DIR)) + "/"):
			continue
		project.extra_files[p] = files[p]
	return {"ok": true, "project": project}


static func _load_resource_files(target: Dictionary, files: Dictionary, directory: String, suffix: String, key: String) -> void:
	for path in files.keys():
		var path_string := String(path)
		if not path_string.begins_with(directory + "/") or not path_string.ends_with(suffix):
			continue
		var data: Variant = JSON.parse_string(String(files[path]))
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = data.get(key, data)
		var id := String(entry.get("name", _file_stem(path_string, suffix)))
		if id != "":
			target[id] = entry.duplicate(true)


static func _file_stem(path: String, suffix: String) -> String:
	var file_name := path.get_file()
	if file_name.ends_with(suffix):
		return file_name.substr(0, file_name.length() - suffix.length())
	return file_name


static func _safe_file_stem(id: String) -> String:
	var result := ""
	for i in id.length():
		var c := id[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" or c == "-":
			result += c
		else:
			result += "_"
	return result if result != "" else "asset"


func validate() -> Array:
	var errors: Array = []
	if scene == null:
		errors.append("场景为空")
		return errors
	for cell in scene.blocks.keys():
		var name := String(scene.blocks[cell])
		if not blocks.has(name):
			errors.append("场景引用了不存在的方块：%s" % name)
	for b in scene.buildings:
		var name := String(b.get("asset", ""))
		if not buildings.has(name):
			errors.append("场景引用了不存在的建筑：%s" % name)
	for a in scene.areas:
		var name := String(a.get("asset", ""))
		if not areas.has(name):
			errors.append("场景引用了不存在的区域：%s" % name)
	for id in blocks.keys():
		var def: Dictionary = blocks[id]
		if not materials.has(String(def.get("material", ""))):
			errors.append("方块 %s 引用了不存在的材质 %s" % [id, def.get("material", "")])
		if not models.has(String(def.get("model", ""))):
			errors.append("方块 %s 引用了不存在的模型 %s" % [id, def.get("model", "")])
	for id in buildings.keys():
		var def: Dictionary = buildings[id]
		if not materials.has(String(def.get("material", ""))):
			errors.append("建筑 %s 引用了不存在的材质 %s" % [id, def.get("material", "")])
		if not models.has(String(def.get("model", ""))):
			errors.append("建筑 %s 引用了不存在的模型 %s" % [id, def.get("model", "")])
	for id in materials.keys():
		var tex := String(materials[id].get("texture", ""))
		if tex != "" and not textures.has(tex):
			errors.append("材质 %s 引用了不存在的贴图 %s" % [id, tex])
	if scene.ground != null:
		for material_name in scene.ground.materials:
			if String(material_name) != "" and not materials.has(String(material_name)):
				errors.append("地面引用了不存在的材质：%s" % material_name)
				break
	return errors


func is_block_used(id: String) -> bool:
	for cell in scene.blocks.keys():
		if String(scene.blocks[cell]) == id:
			return true
	return false


func is_building_used(id: String) -> bool:
	for building in scene.buildings:
		if String(building.get("asset", "")) == id:
			return true
	return false


func is_area_used(id: String) -> bool:
	for area in scene.areas:
		if String(area.get("asset", "")) == id:
			return true
	return false


func is_material_used(id: String) -> bool:
	for block in blocks.values():
		if String(block.get("material", "")) == id:
			return true
	for building in buildings.values():
		if String(building.get("material", "")) == id:
			return true
	if scene != null and scene.ground != null:
		for material_name in scene.ground.materials:
			if String(material_name) == id:
				return true
	return false


func is_model_used(id: String) -> bool:
	for block in blocks.values():
		if String(block.get("model", "")) == id:
			return true
	for building in buildings.values():
		if String(building.get("model", "")) == id:
			return true
	return false


func is_texture_used(id: String) -> bool:
	for material in materials.values():
		if String(material.get("texture", "")) == id:
			return true
	return false


func duplicate_asset_name(kind: String, base_id: String) -> String:
	var source := blocks
	match kind:
		"building":
			source = buildings
		"area":
			source = areas
		"material":
			source = materials
		"model":
			source = models
		"texture":
			source = textures
	if not source.has(base_id):
		return base_id + "_copy"
	var index := 2
	while source.has(base_id + "_copy" + ("" if index == 2 else str(index))):
		index += 1
	return base_id + "_copy" + ("" if index == 2 else str(index))


func readme_text() -> String:
	return """# Ruinfall 地图工程

本目录由 Ruinfall 地图编辑器生成，不使用 Godot 的 PackedScene。

- `%s`：工程元文件（名称、版本、场景与素材入口）。
- `%s`：场景文件，包含体素方块层、建筑层、区域层、地面高度与材质。
- `%s`：方块素材集合。
- `%s/`：每个建筑一个 `.building.json` 文件。
- `%s`：区域素材集合。
- `%s/`：材质定义，引用贴图名称。
- `%s/`：模型定义，目前使用立方体占位。
- `%s/`：贴图定义，使用纯色、GradientTexture2D 或 NoiseTexture2D 占位。

工程内所有引用都使用素材名称，不使用纯数字 id。场景中仅保存实例的位置、旋转与素材名。
""" % [META_FILE, SCENE_FILE, BLOCK_FILE, BUILDING_DIR, AREA_FILE, MATERIAL_DIR, MODEL_DIR, TEXTURE_DIR]
