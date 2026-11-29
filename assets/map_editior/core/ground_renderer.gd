extends Node3D
## 平滑高度场地面。
##
## 高度保存在场景 JSON 的四舍五入浮点数组中（不是灰度图片），每个网格单元有
## 独立材质。渲染时按材质合并成多个表面；碰撞使用同一网格的三角面。

signal mesh_rebuilt(stats: Dictionary)

const COLLISION_LAYER := 8

var project: RefCounted
var scene: RefCounted
var assets: RefCounted
var layer_visible: bool = true

var _mesh_instance: MeshInstance3D
var _collision_body: StaticBody3D
var _collision_shape: CollisionShape3D
var _height_cache: PackedFloat32Array = PackedFloat32Array()
var _cache_width: int = 0
var _cache_depth: int = 0


func _ready() -> void:
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "GroundMesh"
	add_child(_mesh_instance)
	_collision_body = StaticBody3D.new()
	_collision_body.name = "GroundCollision"
	_collision_body.collision_layer = COLLISION_LAYER
	_collision_body.collision_mask = 0
	add_child(_collision_body)
	_collision_shape = CollisionShape3D.new()
	_collision_body.add_child(_collision_shape)


func setup(p_project: RefCounted, p_scene: RefCounted, p_assets: RefCounted) -> void:
	project = p_project
	scene = p_scene
	assets = p_assets
	refresh()


func set_scene(p_scene: RefCounted) -> void:
	scene = p_scene
	refresh()


func set_assets(p_assets: RefCounted) -> void:
	assets = p_assets
	refresh()


func set_layer_visible(value: bool) -> void:
	layer_visible = value
	var enabled: bool = scene != null and scene.ground != null and scene.ground.enabled
	visible = value and enabled
	if _collision_body != null:
		_collision_body.collision_layer = COLLISION_LAYER if value and enabled else 0


func set_ground_enabled(value: bool) -> void:
	if scene != null:
		scene.ground.enabled = value
	refresh()


func refresh() -> void:
	if _mesh_instance == null:
		return
	for child in _mesh_instance.get_children():
		child.free()
	_mesh_instance.mesh = null
	_collision_shape.shape = null
	if scene == null or assets == null:
		return
	var ground = scene.ground
	visible = layer_visible and ground.enabled
	_collision_body.collision_layer = COLLISION_LAYER if layer_visible and ground.enabled else 0
	if not ground.enabled or ground.width <= 0 or ground.depth <= 0:
		mesh_rebuilt.emit({"cells": 0, "surfaces": 0, "triangles": 0})
		return
	var surface_tools := {}
	var material_names: Array = []
	for z in ground.depth:
		for x in ground.width:
			var material_name: String = ground.get_material(x, z)
			if material_name == "":
				material_name = "mat_grass"
			if not surface_tools.has(material_name):
				var tool := SurfaceTool.new()
				tool.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface_tools[material_name] = tool
				material_names.append(material_name)
			_append_cell(surface_tools[material_name], ground, x, z)
	var combined := ArrayMesh.new()
	var triangle_count := 0
	for material_name in material_names:
		var tool: SurfaceTool = surface_tools[material_name]
		var surface_mesh := tool.commit()
		if surface_mesh == null:
			continue
		var surface_index := surface_mesh.get_surface_count() - 1
		if surface_index < 0:
			continue
		surface_mesh.surface_set_material(surface_index, assets.get_ground_material(material_name))
		var arrays := surface_mesh.surface_get_arrays(surface_index)
		if arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			triangle_count += arrays[Mesh.ARRAY_VERTEX].size() / 3
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if combined.get_surface_count() > 0:
			combined.surface_set_material(combined.get_surface_count() - 1, assets.get_ground_material(material_name))
	_mesh_instance.mesh = combined
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var trimesh := combined.create_trimesh_shape()
	# 地面材质关闭了背面剔除，物理面也必须是双面的，否则从上向下的编辑射线会
	# 打到三角形的背面而直接穿透。
	trimesh.backface_collision = true
	_collision_shape.shape = trimesh
	_height_cache = ground.heights.duplicate()
	_cache_width = ground.width
	_cache_depth = ground.depth
	mesh_rebuilt.emit({
		"cells": ground.width * ground.depth,
		"surfaces": combined.get_surface_count(),
		"triangles": triangle_count,
	})


func _append_cell(tool: SurfaceTool, ground, x: int, z: int) -> void:
	var p00 := Vector3(float(x), ground.get_height(x, z), float(z))
	var p10 := Vector3(float(x + 1), ground.get_height(x + 1, z), float(z))
	var p01 := Vector3(float(x), ground.get_height(x, z + 1), float(z + 1))
	var p11 := Vector3(float(x + 1), ground.get_height(x + 1, z + 1), float(z + 1))
	var n00 := _normal_at(ground, x, z)
	var n10 := _normal_at(ground, x + 1, z)
	var n01 := _normal_at(ground, x, z + 1)
	var n11 := _normal_at(ground, x + 1, z + 1)
	var uv00 := Vector2(float(x) * 0.5, float(z) * 0.5)
	var uv10 := Vector2(float(x + 1) * 0.5, float(z) * 0.5)
	var uv01 := Vector2(float(x) * 0.5, float(z + 1) * 0.5)
	var uv11 := Vector2(float(x + 1) * 0.5, float(z + 1) * 0.5)
	_add_vertex(tool, p00, n00, uv00)
	_add_vertex(tool, p01, n01, uv01)
	_add_vertex(tool, p11, n11, uv11)
	_add_vertex(tool, p00, n00, uv00)
	_add_vertex(tool, p11, n11, uv11)
	_add_vertex(tool, p10, n10, uv10)


func _add_vertex(tool: SurfaceTool, vertex: Vector3, normal: Vector3, uv: Vector2) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.add_vertex(vertex)


func _normal_at(ground, x: int, z: int) -> Vector3:
	var h: float = ground.get_height(x, z)
	var h_left: float = ground.get_height(maxi(0, x - 1), z)
	var h_right: float = ground.get_height(mini(ground.width, x + 1), z)
	var h_up: float = ground.get_height(x, maxi(0, z - 1))
	var h_down: float = ground.get_height(x, mini(ground.depth, z + 1))
	var dx: float = (h_right - h_left) * 0.5
	var dz: float = (h_down - h_up) * 0.5
	return Vector3(-dx, 1.0, -dz).normalized()


func get_height_at(x: float, z: float) -> float:
	if _cache_width <= 0 or _cache_depth <= 0:
		return 0.0
	var gx := clampf(x, 0.0, float(_cache_width))
	var gz := clampf(z, 0.0, float(_cache_depth))
	var x0 := mini(int(floor(gx)), _cache_width)
	var z0 := mini(int(floor(gz)), _cache_depth)
	var x1 := mini(x0 + 1, _cache_width)
	var z1 := mini(z0 + 1, _cache_depth)
	var tx := gx - float(x0)
	var tz := gz - float(z0)
	var stride := _cache_width + 1
	var h00 := _height_cache[z0 * stride + x0]
	var h10 := _height_cache[z0 * stride + x1]
	var h01 := _height_cache[z1 * stride + x0]
	var h11 := _height_cache[z1 * stride + x1]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)


func get_ground_collision_layer() -> int:
	return COLLISION_LAYER
