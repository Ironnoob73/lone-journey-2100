extends Node3D
## 场景运行时基础设施（不含玩家操作/UI）。
##
## 负责从工程数据构建可游玩场景、维护方块/建筑的“剩余血量”，并提供破坏/建造
## API 与独立的游戏存档读写。编辑器也复用同一套渲染组件。
## 本类刻意不依赖 PackedScene：场景来自 MapProject 的序列化数据。

signal block_changed(cell: Vector3i, block_name: String, health: int)
signal building_changed(uid: int, health: int)
signal ground_changed()

const SceneData = preload("res://assets/map_editior/core/scene_data.gd")
const AssetFactory = preload("res://assets/map_editior/core/asset_factory.gd")
const BlockRenderer = preload("res://assets/map_editior/core/block_chunk_renderer.gd")
const BuildingRenderer = preload("res://assets/map_editior/core/building_renderer.gd")
const AreaRenderer = preload("res://assets/map_editior/core/area_renderer.gd")
const GroundRenderer = preload("res://assets/map_editior/core/ground_renderer.gd")
const GameSave = preload("res://assets/map_editior/core/game_save.gd")

var project: RefCounted
var scene: RefCounted
var assets: RefCounted
var camera: Camera3D
var block_renderer: Node3D
var building_renderer: Node3D
var area_renderer: Node3D
var ground_renderer: Node3D

var block_health: Dictionary = {}
var building_health: Dictionary = {}
var _renderers_built: bool = false


func _ready() -> void:
	_build_renderers_if_needed()


func _process(_delta: float) -> void:
	if camera == null:
		var viewport := get_viewport()
		if viewport != null:
			camera = viewport.get_camera_3d()
			if camera != null:
				_apply_camera()


func load_project(p_project: RefCounted) -> void:
	project = p_project
	assets = AssetFactory.new(project)
	scene = project.scene.clone()
	source_health_from_scene()
	_build_renderers_if_needed()
	_refresh_all()
	_apply_camera()


func set_camera(p_camera: Camera3D) -> void:
	camera = p_camera
	if _renderers_built:
		_apply_camera()


func _build_renderers_if_needed() -> void:
	if _renderers_built or project == null:
		return
	_renderers_built = true
	block_renderer = BlockRenderer.new()
	block_renderer.name = "RuntimeBlocks"
	add_child(block_renderer)
	building_renderer = BuildingRenderer.new()
	building_renderer.name = "RuntimeBuildings"
	add_child(building_renderer)
	area_renderer = AreaRenderer.new()
	area_renderer.name = "RuntimeAreas"
	add_child(area_renderer)
	ground_renderer = GroundRenderer.new()
	ground_renderer.name = "RuntimeGround"
	add_child(ground_renderer)
	block_renderer.build_collision = true
	building_renderer.build_collision = true
	building_renderer.show_labels = false
	area_renderer.set_layer_visible(false)


func _refresh_all() -> void:
	if not _renderers_built:
		return
	var diagonal := Vector3(scene.size).length()
	var distance := clampf(diagonal * 1.8, 64.0, 320.0)
	block_renderer.render_distance = distance
	block_renderer.unload_margin = 32.0
	block_renderer.setup(project, scene, assets, camera)
	building_renderer.render_distance = distance + 32.0
	building_renderer.setup(project, scene, assets, camera)
	area_renderer.setup(project, scene, assets)
	ground_renderer.setup(project, scene, assets)


func _apply_camera() -> void:
	if not _renderers_built or camera == null:
		return
	block_renderer.camera = camera
	building_renderer.camera = camera


func source_health_from_scene() -> void:
	block_health.clear()
	building_health.clear()
	if scene == null:
		return
	for cell in scene.blocks.keys():
		var block_name: String = String(scene.blocks[cell])
		var max_hp: int = project.block_base_health(block_name)
		block_health[cell] = int(scene.block_health.get(cell, max_hp))
	for building in scene.buildings:
		var uid := int(building.get("uid", -1))
		if uid < 0:
			continue
		var asset: String = String(building.get("asset", ""))
		var max_hp: int = project.building_base_health(asset)
		building_health[uid] = int(building.get("health", max_hp))


func get_block_health(cell: Vector3i) -> int:
	return int(block_health.get(cell, -1))


func get_building_health(uid: int) -> int:
	return int(building_health.get(uid, -1))


func damage_block(cell: Vector3i, amount: int) -> Dictionary:
	if not scene.blocks.has(cell):
		return {"ok": false, "error": "该位置没有方块"}
	if amount < 0:
		amount = 0
	var block_name := String(scene.blocks[cell])
	var hp := get_block_health(cell)
	if hp < 0:
		hp = project.block_base_health(block_name)
	hp -= amount
	if hp <= 0:
		scene.erase_block(cell)
		block_health.erase(cell)
		block_renderer.mark_dirty(cell)
		block_changed.emit(cell, "", 0)
		return {"ok": true, "destroyed": true, "block": block_name, "health": 0}
	block_health[cell] = hp
	scene.block_health[cell] = hp
	block_changed.emit(cell, block_name, hp)
	return {"ok": true, "destroyed": false, "block": block_name, "health": hp}


func place_block(cell: Vector3i, block_name: String, health: int = -1) -> Dictionary:
	if not project.blocks.has(block_name):
		return {"ok": false, "error": "未知方块素材：" + block_name}
	if not scene.set_block(cell, block_name, health):
		return {"ok": false, "error": "位置越界"}
	if health <= 0:
		health = project.block_base_health(block_name)
	block_health[cell] = health
	scene.block_health[cell] = health
	block_renderer.mark_dirty(cell)
	block_changed.emit(cell, block_name, health)
	return {"ok": true, "block": block_name, "health": health}


func remove_block(cell: Vector3i) -> bool:
	if not scene.blocks.has(cell):
		return false
	scene.erase_block(cell)
	block_health.erase(cell)
	block_renderer.mark_dirty(cell)
	block_changed.emit(cell, "", 0)
	return true


func damage_building(uid: int, amount: int) -> Dictionary:
	var building: Dictionary = scene.get_building_by_uid(uid)
	if building.is_empty():
		return {"ok": false, "error": "建筑不存在"}
	if amount < 0:
		amount = 0
	var asset := String(building.get("asset", ""))
	var hp := get_building_health(uid)
	if hp < 0:
		hp = project.building_base_health(asset)
	hp -= amount
	if hp <= 0:
		scene.remove_building_uid(uid)
		building_health.erase(uid)
		building_renderer.refresh()
		building_changed.emit(uid, 0)
		return {"ok": true, "destroyed": true, "asset": asset, "health": 0}
	building_health[uid] = hp
	building["health"] = hp
	building_changed.emit(uid, hp)
	return {"ok": true, "destroyed": false, "asset": asset, "health": hp}


func remove_building(uid: int) -> bool:
	var removed: bool = scene.remove_building_uid(uid)
	if removed:
		building_health.erase(uid)
		building_renderer.refresh()
		building_changed.emit(uid, 0)
	return removed


func place_building(asset_name: String, pos: Vector3i, rotation: int = 0, health: int = -1) -> Dictionary:
	if not project.buildings.has(asset_name):
		return {"ok": false, "error": "未知建筑素材：" + asset_name}
	var building: Dictionary = scene.add_building({
		"asset": asset_name,
		"pos": pos,
		"rotation": rotation,
	}, project.buildings)
	var uid := int(building.get("uid", -1))
	if health <= 0:
		health = project.building_base_health(asset_name)
	health = mini(health, project.building_base_health(asset_name))
	building_health[uid] = health
	building["health"] = health
	building_renderer.refresh()
	building_changed.emit(uid, health)
	return {"ok": true, "uid": uid, "health": health}


func set_ground_height(corner_x: int, corner_z: int, height: float) -> void:
	scene.ground.set_height(corner_x, corner_z, height)
	ground_renderer.refresh()
	ground_changed.emit()


func set_ground_material(cell_x: int, cell_z: int, material_name: String) -> void:
	scene.ground.set_material(cell_x, cell_z, material_name)
	ground_renderer.refresh()
	ground_changed.emit()


func capture_blocks() -> Array:
	var result: Array = []
	var cells: Array = scene.blocks.keys()
	cells.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		if a.z != b.z:
			return a.z < b.z
		return a.x < b.x)
	for cell in cells:
		result.append({
			"p": [cell.x, cell.y, cell.z],
			"block": String(scene.blocks[cell]),
			"health": get_block_health(cell),
		})
	return result


func capture_buildings() -> Array:
	var result: Array = []
	for building in scene.buildings:
		var uid := int(building.get("uid", -1))
		var entry := {
			"asset": String(building.get("asset", "")),
			"pos": [int(building["pos"].x), int(building["pos"].y), int(building["pos"].z)],
			"rotation": int(building.get("rotation", 0)),
			"uid": uid,
			"health": get_building_health(uid),
		}
		result.append(entry)
	return result


func save_game(path: String) -> Dictionary:
	return GameSave.save_file(path, self)


func load_game(path: String) -> Dictionary:
	var result := GameSave.load_file(path)
	if not result.get("ok", false):
		return result
	return restore_save_data(result["data"])


func restore_save_data(data: Dictionary) -> Dictionary:
	var saved_size: Dictionary = data.get("scene_size", {})
	if not saved_size.is_empty():
		var dims := Vector3i(
			int(saved_size.get("x", scene.size.x)),
			int(saved_size.get("y", scene.size.y)),
			int(saved_size.get("z", scene.size.z))
		)
		if dims != scene.size:
			return {"ok": false, "error": "存档场景尺寸与当前工程不一致：%s != %s" % [str(dims), str(scene.size)]}
	var scene_dict := {
		"size": {"x": scene.size.x, "y": scene.size.y, "z": scene.size.z},
		"ground": data.get("ground", scene.to_dict()["ground"]),
		"layers": {
			"blocks": {"cells": data.get("blocks", [])},
			"buildings": {"objects": data.get("buildings", [])},
			"areas": {"objects": data.get("areas", scene.to_dict()["layers"]["areas"]["objects"])},
		},
	}
	var new_scene = SceneData.new()
	if not new_scene.from_dict(scene_dict):
		return {"ok": false, "error": "存档场景数据无效"}
	scene = new_scene
	block_health.clear()
	building_health.clear()
	for cell in scene.blocks.keys():
		var block_name := String(scene.blocks[cell])
		block_health[cell] = int(scene.block_health.get(cell, project.block_base_health(block_name)))
	for building in scene.buildings:
		var uid := int(building.get("uid", -1))
		var asset := String(building.get("asset", ""))
		building_health[uid] = int(building.get("health", project.building_base_health(asset)))
	_refresh_all()
	return {"ok": true}
