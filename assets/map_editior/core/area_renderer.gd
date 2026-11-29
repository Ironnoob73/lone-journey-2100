extends Node3D
## 区域层：每个区域实例化真正的 Area3D（未来可在其中挂脚本/触发器），
## 编辑器额外绘制半透明盒体与边框，方便查看范围。

signal stats_changed(stats: Dictionary)

var project: RefCounted
var scene: RefCounted
var assets: RefCounted
var show_labels: bool = true
var layer_visible: bool = true

var _content: Node3D
var _overlay: Node3D
var _entries: Array = []
var _selected_uid: int = -1
var _selection_fill: MeshInstance3D
var _selection_outline: MeshInstance3D
var _font: SystemFont


func _ready() -> void:
	_content = Node3D.new()
	_content.name = "Areas"
	add_child(_content)
	_overlay = Node3D.new()
	_overlay.name = "AreaOverlays"
	add_child(_overlay)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"Noto Sans SC", "PingFang SC", "WenQuanYi Micro Hei", "Arial"
	])
	_selection_fill = _make_fill(Color(1.0, 0.8, 0.25, 0.12))
	_selection_outline = _make_outline(Color(1.0, 0.8, 0.25, 0.95))
	_selection_fill.visible = false
	_selection_outline.visible = false


func setup(p_project: RefCounted, p_scene: RefCounted, p_assets: RefCounted) -> void:
	project = p_project
	scene = p_scene
	assets = p_assets
	refresh()


func set_scene(p_scene: RefCounted) -> void:
	scene = p_scene
	refresh()


func set_layer_visible(value: bool) -> void:
	layer_visible = value
	visible = value


func set_show_labels(value: bool) -> void:
	show_labels = value
	for entry in _entries:
		var node: Node3D = entry["node"]
		if node != null:
			for child in node.get_children():
				if child is Label3D:
					child.visible = show_labels


func refresh() -> void:
	if _content == null:
		return
	for child in _content.get_children():
		child.free()
	_entries.clear()
	_selected_uid = -1
	if scene != null and project != null:
		for area in scene.areas:
			var asset_name := String(area.get("asset", ""))
			var def: Dictionary = project.areas.get(asset_name, {})
			if def.is_empty():
				continue
			var node := _create_area_node(area, def)
			_content.add_child(node)
			var area_size: Vector3i = area.get("size", Vector3i.ONE)
			var base: Vector3 = area["pos"]
			_entries.append({
				"uid": int(area.get("uid", -1)),
				"node": node,
				"aabb": AABB(base, Vector3(area_size)),
				"size": area_size,
				"base": base,
			})
	_apply_selection_visibility()
	stats_changed.emit({"areas": _entries.size()})


func _create_area_node(area: Dictionary, def: Dictionary) -> Node3D:
	var pos: Vector3i = area["pos"]
	var area_size: Vector3i = area.get("size", Vector3i.ONE)
	var rotation := int(area.get("rotation", 0))
	var color := Color(String(def.get("color", "#7aa2ff")))
	var root := Node3D.new()
	root.name = "Area_%s_%d" % [String(area.get("asset", "")), int(area.get("uid", 0))]
	root.position = Vector3(pos)
	root.rotation_degrees.y = float(rotation)

	var area3d := Area3D.new()
	area3d.name = "Area3D"
	area3d.collision_layer = int(def.get("collision_layer", 0))
	area3d.collision_mask = int(def.get("collision_mask", 0))
	area3d.monitoring = false
	area3d.monitorable = bool(def.get("monitorable", true))
	area3d.set_meta("area_uid", int(area.get("uid", -1)))
	area3d.set_meta("area_asset", String(area.get("asset", "")))
	area3d.set_meta("area_type", String(def.get("area_type", "generic")))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(area_size)
	shape.shape = box
	shape.position = Vector3(area_size) * 0.5
	area3d.add_child(shape)
	root.add_child(area3d)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Volume"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(area_size) - Vector3(0.04, 0.04, 0.04)
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(color.r, color.g, color.b, 0.09)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = false
	mesh_instance.material_override = material
	mesh_instance.position = Vector3(area_size) * 0.5
	root.add_child(mesh_instance)

	var outline := MeshInstance3D.new()
	outline.name = "Outline"
	outline.mesh = _line_box_mesh()
	outline.scale = Vector3(area_size)
	outline.position = Vector3(area_size) * 0.5
	var outline_material := StandardMaterial3D.new()
	outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline_material.albedo_color = Color(color.r, color.g, color.b, 0.8)
	outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outline.material_override = outline_material
	root.add_child(outline)

	var label := Label3D.new()
	label.text = String(def.get("display_name", area.get("asset", "")))
	label.font = _font
	label.font_size = 38
	label.outline_size = 9
	label.pixel_size = 0.003
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true
	label.modulate = Color(color.r, color.g, color.b, 0.95)
	label.outline_modulate = Color(0.03, 0.04, 0.05, 0.95)
	label.position = Vector3(area_size.x * 0.5, area_size.y + 0.6, area_size.z * 0.5)
	label.visible = show_labels
	root.add_child(label)
	return root


func _line_box_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var corners := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5),
		Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5),
		Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5),
	]
	var edges := [
		[0, 1], [1, 2], [2, 3], [3, 0],
		[4, 5], [5, 6], [6, 7], [7, 4],
		[0, 4], [1, 5], [2, 6], [3, 7],
	]
	for edge in edges:
		vertices.append(corners[edge[0]])
		vertices.append(corners[edge[1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


func _make_fill(color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	node.mesh = box
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	_overlay.add_child(node)
	return node


func _make_outline(color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _line_box_mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = material
	_overlay.add_child(node)
	return node


func set_selected(uid: int) -> void:
	_selected_uid = uid
	var entry := _find_entry(uid)
	if entry.is_empty():
		_selection_fill.visible = false
		_selection_outline.visible = false
		return
	var aabb: AABB = entry["aabb"]
	_selection_fill.position = aabb.get_center()
	_selection_fill.scale = aabb.size + Vector3(0.02, 0.02, 0.02)
	_selection_outline.position = aabb.get_center()
	_selection_outline.scale = aabb.size + Vector3(0.06, 0.06, 0.06)
	_apply_selection_visibility()


func _apply_selection_visibility() -> void:
	var has := _selected_uid >= 0 and not _find_entry(_selected_uid).is_empty()
	_selection_fill.visible = has and layer_visible
	_selection_outline.visible = has and layer_visible


func _find_entry(uid: int) -> Dictionary:
	for entry in _entries:
		if int(entry["uid"]) == uid:
			return entry
	return {}


func pick(ray_origin: Vector3, ray_direction: Vector3) -> int:
	if not layer_visible:
		return -1
	var best_uid := -1
	var best_distance := INF
	for entry in _entries:
		var aabb: AABB = entry["aabb"]
		var hit = _ray_aabb(ray_origin, ray_direction, aabb)
		if hit >= 0.0 and hit < best_distance:
			best_distance = hit
			best_uid = int(entry["uid"])
	return best_uid


func _ray_aabb(origin: Vector3, direction: Vector3, box: AABB) -> float:
	var tmin := -INF
	var tmax := INF
	for axis in 3:
		var origin_axis := origin[axis]
		var dir_axis := direction[axis]
		var min_axis := box.position[axis]
		var max_axis := box.position[axis] + box.size[axis]
		if absf(dir_axis) < 0.00001:
			if origin_axis < min_axis or origin_axis > max_axis:
				return -1.0
			continue
		var t1 := (min_axis - origin_axis) / dir_axis
		var t2 := (max_axis - origin_axis) / dir_axis
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		tmin = maxf(tmin, t1)
		tmax = minf(tmax, t2)
		if tmin > tmax:
			return -1.0
	if tmax < 0.0:
		return -1.0
	return maxf(tmin, 0.0)


func get_area_uid_from_collider(collider: Object) -> int:
	if collider != null and collider.has_meta("area_uid"):
		return int(collider.get_meta("area_uid"))
	return -1
