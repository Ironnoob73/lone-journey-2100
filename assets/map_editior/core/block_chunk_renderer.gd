extends Node3D
## 体素方块分块渲染器。
##
## 方块按 CHUNK_SIZE³ 分块，每个块用 MultiMeshInstance3D 合批渲染，并在摄像机
## 远离时销毁节点（数据仍保存在 MapScene 中），靠近时再按需重建。编辑器与运行时
## 共用该组件；编辑器关闭碰撞以降低开销，运行时可以打开。

signal stats_changed(stats: Dictionary)

const CHUNK_SIZE := 8
const COLLISION_LAYER := 2

var project: RefCounted
var scene: RefCounted
var assets: RefCounted
var camera: Camera3D
var build_collision: bool = false
## 编辑器需要拾取无碰撞素材（如水），因此可以为所有方块建立仅编辑器使用的拾取体。
var pick_all_blocks: bool = false
var render_distance: float = 128.0
var unload_margin: float = 24.0
var layer_visible: bool = true

var _chunks: Dictionary = {}
var _dirty: Dictionary = {}
var _known_empty: Dictionary = {}
var _update_timer: float = 0.0
var _initialized: bool = false
var _last_stats := {"loaded_chunks": 0, "block_instances": 0, "chunks_with_blocks": 0}


func setup(p_project: RefCounted, p_scene: RefCounted, p_assets: RefCounted, p_camera: Camera3D) -> void:
	project = p_project
	scene = p_scene
	assets = p_assets
	camera = p_camera
	_initialized = true
	refresh_all()


func refresh_all() -> void:
	for key in _chunks.keys():
		_free_chunk(key)
	_chunks.clear()
	_dirty.clear()
	_known_empty.clear()
	_initialized = true
	_update_visible_chunks(true)
	_emit_stats()


func set_scene(p_scene: RefCounted) -> void:
	scene = p_scene
	refresh_all()


func set_assets(p_assets: RefCounted) -> void:
	assets = p_assets
	refresh_all()


func set_layer_visible(value: bool) -> void:
	layer_visible = value
	visible = value
	_apply_collision_visibility(value)
	_emit_stats()


func _apply_collision_visibility(value: bool) -> void:
	for key in _chunks.keys():
		var entry: Dictionary = _chunks[key]
		var node: Node = entry.get("node")
		if node == null or not is_instance_valid(node):
			continue
		for child in node.get_children():
			if child is StaticBody3D:
				child.collision_layer = COLLISION_LAYER if value else 0


func mark_dirty(cell: Vector3i) -> void:
	var key := _chunk_key(cell)
	_dirty[key] = true
	_known_empty.erase(key)
	if _chunks.has(key):
		_rebuild_chunk(key)
	elif _initialized:
		_update_visible_chunks(true)
	_emit_stats()


func mark_all_dirty() -> void:
	_known_empty.clear()
	for key in _chunks.keys():
		_dirty[key] = true
	_update_visible_chunks(true)
	_emit_stats()


func _rebuild_chunk(key: Vector3i) -> void:
	_free_chunk(key)
	_build_chunk(key)


func _process(delta: float) -> void:
	if not _initialized or not layer_visible:
		return
	_update_timer += delta
	if _update_timer < 0.15:
		return
	_update_timer = 0.0
	_update_visible_chunks(false)


func _update_visible_chunks(force: bool) -> void:
	if scene == null or camera == null:
		return
	var cam_pos := camera.global_position
	var chunk_count := Vector3i(
		int(ceil(float(scene.size.x) / CHUNK_SIZE)),
		int(ceil(float(scene.size.y) / CHUNK_SIZE)),
		int(ceil(float(scene.size.z) / CHUNK_SIZE))
	)
	var wanted := {}
	for cz in chunk_count.z:
		for cy in chunk_count.y:
			for cx in chunk_count.x:
				var key := Vector3i(cx, cy, cz)
				var box := _chunk_aabb(key)
				var center := box.get_center()
				var distance := cam_pos.distance_to(center)
				var inside := box.has_point(cam_pos)
				if not inside and distance > render_distance:
					continue
				if not inside and not camera.is_position_in_frustum(center):
					continue
				wanted[key] = true
				if _known_empty.has(key) and not _dirty.has(key):
					continue
				if not _chunks.has(key):
					_build_chunk(key)
				else:
					var entry: Dictionary = _chunks[key]
					var node: Node3D = entry["node"]
					if node != null and is_instance_valid(node):
						node.visible = layer_visible
					if force and _dirty.has(key):
						_rebuild_chunk(key)
				_dirty.erase(key)
	# 隐藏并卸载远离的块。
	for key in _chunks.keys():
		var entry: Dictionary = _chunks[key]
		var node: Node3D = entry["node"]
		var center: Vector3 = entry["center"]
		var distance := cam_pos.distance_to(center)
		if not wanted.has(key):
			node.visible = false
			if distance > render_distance + unload_margin:
				_free_chunk(key)
		else:
			node.visible = layer_visible
	_emit_stats()


func _build_chunk(key: Vector3i) -> void:
	if _chunks.has(key):
		_free_chunk(key)
	if assets == null or scene == null or project == null:
		return
	var origin := Vector3(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE, key.z * CHUNK_SIZE)
	var groups := {}
	var collision_cells: Array = []
	var min_cell := Vector3i(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE, key.z * CHUNK_SIZE)
	var max_cell := Vector3i(
		mini(min_cell.x + CHUNK_SIZE, scene.size.x),
		mini(min_cell.y + CHUNK_SIZE, scene.size.y),
		mini(min_cell.z + CHUNK_SIZE, scene.size.z)
	)
	for y in range(min_cell.y, max_cell.y):
		for z in range(min_cell.z, max_cell.z):
			for x in range(min_cell.x, max_cell.x):
				var cell := Vector3i(x, y, z)
				var block_name: String = scene.get_block(cell)
				if block_name == "":
					continue
				var def: Dictionary = project.blocks.get(block_name, {})
				var model_name := String(def.get("model", "cube_full"))
				var material_name := String(def.get("material", "mat_stone"))
				var group_key := model_name + "\n" + material_name
				if not groups.has(group_key):
					groups[group_key] = {
						"model": model_name,
						"material": material_name,
						"cells": [],
					}
				groups[group_key]["cells"].append(cell)
				if build_collision and (pick_all_blocks or bool(def.get("collision", true))):
					collision_cells.append(cell)
	if groups.is_empty():
		# 空块不创建节点；记录后避免每次摄像机动一下都重新扫描。
		_known_empty[key] = true
		_dirty.erase(key)
		return
	var node := Node3D.new()
	node.name = "BlockChunk_%d_%d_%d" % [key.x, key.y, key.z]
	node.position = origin
	add_child(node)
	var total_instances := 0
	for group_key in groups.keys():
		var group: Dictionary = groups[group_key]
		var cells: Array = group["cells"]
		if cells.is_empty():
			continue
		var model_name := String(group["model"])
		var material_name := String(group["material"])
		var mesh: Mesh = assets.get_model_mesh(model_name)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = cells.size()
		multimesh.visible_instance_count = cells.size()
		var offset: Vector3 = assets.get_model_offset(model_name)
		for i in cells.size():
			var cell: Vector3i = cells[i]
			var local_center: Vector3 = Vector3(
				float(cell.x - min_cell.x) + 0.5,
				float(cell.y - min_cell.y) + 0.5,
				float(cell.z - min_cell.z) + 0.5
			) + offset
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, local_center))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Blocks_%s" % material_name
		mmi.multimesh = multimesh
		mmi.material_override = assets.get_material(material_name)
		node.add_child(mmi)
		total_instances += cells.size()
	if build_collision and not collision_cells.is_empty():
		var body := StaticBody3D.new()
		body.name = "BlockCollision"
		body.collision_layer = COLLISION_LAYER if layer_visible else 0
		body.collision_mask = 0
		node.add_child(body)
		for cell in collision_cells:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3.ONE
			shape.shape = box
			shape.position = Vector3(
				float(cell.x - min_cell.x) + 0.5,
				float(cell.y - min_cell.y) + 0.5,
				float(cell.z - min_cell.z) + 0.5
			)
			shape.set_meta("block_cell", cell)
			body.add_child(shape)
	_chunks[key] = {
		"node": node,
		"center": _chunk_aabb(key).get_center(),
		"instances": total_instances,
	}
	_dirty.erase(key)


func _free_chunk(key: Vector3i) -> void:
	if not _chunks.has(key):
		return
	var entry: Dictionary = _chunks[key]
	var node: Node = entry.get("node")
	if node != null and is_instance_valid(node):
		node.free()
	_chunks.erase(key)


func _chunk_aabb(key: Vector3i) -> AABB:
	var min_cell := Vector3(key.x * CHUNK_SIZE, key.y * CHUNK_SIZE, key.z * CHUNK_SIZE)
	var max_cell := Vector3i(
		mini((key.x + 1) * CHUNK_SIZE, scene.size.x if scene != null else CHUNK_SIZE),
		mini((key.y + 1) * CHUNK_SIZE, scene.size.y if scene != null else CHUNK_SIZE),
		mini((key.z + 1) * CHUNK_SIZE, scene.size.z if scene != null else CHUNK_SIZE)
	)
	var maximum := Vector3(max_cell)
	return AABB(min_cell, maximum - min_cell)


func _chunk_key(cell: Vector3i) -> Vector3i:
	return Vector3i(
		floori(float(cell.x) / CHUNK_SIZE),
		floori(float(cell.y) / CHUNK_SIZE),
		floori(float(cell.z) / CHUNK_SIZE)
	)


func _aabb_in_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for plane in planes:
		var normal := plane.normal
		var center := box.get_center()
		var extents := box.size * 0.5
		var radius := absf(normal.x) * extents.x + absf(normal.y) * extents.y + absf(normal.z) * extents.z
		if plane.distance_to(center) + radius < 0.0:
			return false
	return true


func _emit_stats() -> void:
	var loaded := 0
	var instances := 0
	var with_blocks := 0
	for key in _chunks.keys():
		var entry: Dictionary = _chunks[key]
		if entry.get("node") != null:
			var node: Node3D = entry["node"]
			if node.visible:
				loaded += 1
		if int(entry.get("instances", 0)) > 0:
			with_blocks += 1
			instances += int(entry["instances"])
	var stats := {
		"loaded_chunks": loaded,
		"block_instances": instances,
		"chunks_with_blocks": with_blocks,
		"allocated_chunks": _chunks.size(),
	}
	if stats != _last_stats:
		_last_stats = stats
		stats_changed.emit(stats)


func get_loaded_chunk_count() -> int:
	var count := 0
	for key in _chunks.keys():
		var entry: Dictionary = _chunks[key]
		if entry.get("node") != null and entry["node"].visible:
			count += 1
	return count


func get_block_instance_count() -> int:
	var count := 0
	for key in _chunks.keys():
		var entry: Dictionary = _chunks[key]
		if int(entry.get("instances", 0)) > 0:
			count += int(entry["instances"])
	return count
