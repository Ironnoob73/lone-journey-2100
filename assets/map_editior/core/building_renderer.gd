extends Node3D
## 建筑层渲染。建筑是独立素材实例，可以跨多个网格并允许互相重叠。
## 重叠提示框是编辑器临时节点，不属于场景数据，也不写入工程文件。

signal stats_changed(stats: Dictionary)

const COLLISION_LAYER := 4

var project: RefCounted
var scene: RefCounted
var assets: RefCounted
var camera: Camera3D
var build_collision: bool = false
## 编辑器可为无碰撞建筑素材建立仅用于点选的碰撞体。
var pick_all_buildings: bool = false
var show_labels: bool = true
var show_overlaps: bool = true
var layer_visible: bool = true
var render_distance: float = 220.0

var _content: Node3D
var _overlay: Node3D
var _selection_fill: MeshInstance3D
var _selection_outline: MeshInstance3D
var _hover_fill: MeshInstance3D
var _hover_outline: MeshInstance3D
var _overlap_node: Node3D
var _entries: Array = []
var _selected_uid: int = -1
var _hover_uid: int = -1
var _overlap_cells: Array = []
var _update_timer: float = 0.0
var _font: SystemFont
var _stats := {"buildings": 0, "visible": 0}


func _ready() -> void:
	_content = Node3D.new()
	_content.name = "Buildings"
	add_child(_content)
	_overlay = Node3D.new()
	_overlay.name = "BuildingOverlays"
	add_child(_overlay)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"Noto Sans SC", "PingFang SC", "WenQuanYi Micro Hei", "Arial"
	])
	_create_selection_nodes()
	if project != null and scene != null and assets != null:
		refresh()


func setup(p_project: RefCounted, p_scene: RefCounted, p_assets: RefCounted, p_camera: Camera3D) -> void:
	project = p_project
	scene = p_scene
	assets = p_assets
	camera = p_camera
	refresh()


func set_scene(p_scene: RefCounted) -> void:
	scene = p_scene
	refresh()


func set_assets(p_assets: RefCounted) -> void:
	assets = p_assets
	refresh()


func set_layer_visible(value: bool) -> void:
	layer_visible = value
	visible = value
	_apply_collision_visibility(value)
	_emit_stats()


func _apply_collision_visibility(value: bool) -> void:
	for entry in _entries:
		var node: Node = entry.get("node")
		if node == null or not is_instance_valid(node):
			continue
		for child in node.get_children():
			if child is StaticBody3D:
				child.collision_layer = COLLISION_LAYER if value else 0


func set_show_labels(value: bool) -> void:
	show_labels = value
	_apply_label_visibility()


func set_show_overlaps(value: bool) -> void:
	show_overlaps = value
	if _overlap_node != null:
		_overlap_node.visible = value and layer_visible and not _overlap_cells.is_empty()


func refresh() -> void:
	if _content == null:
		return
	for child in _content.get_children():
		child.free()
	_entries.clear()
	if scene == null or project == null or assets == null:
		_emit_stats()
		return
	for building in scene.buildings:
		var asset_name := String(building.get("asset", ""))
		if asset_name == "":
			continue
		var def: Dictionary = project.buildings.get(asset_name, {})
		if def.is_empty():
			continue
		var uid := int(building.get("uid", -1))
		var bsize: Vector3i = scene.building_size_for(building, project.buildings)
		if bsize.x <= 0 or bsize.y <= 0 or bsize.z <= 0:
			continue
		# 节点本地使用素材的原始尺寸，旋转由 Node3D 完成；占用检测使用旋转后的尺寸。
		var local_size := _vec3_from_array(def.get("size", [1, 1, 1]))
		var node := _create_building_node(building, def, local_size, bsize)
		_content.add_child(node)
		var base: Vector3 = building["pos"]
		_entries.append({
			"uid": uid,
			"node": node,
			"center": base + Vector3(bsize) * 0.5,
			"radius": Vector3(bsize).length() * 0.5,
			"aabb": AABB(base, Vector3(bsize)),
		})
	_selected_uid = -1
	_hover_uid = -1
	_apply_selection_visibility()
	_apply_label_visibility()
	_apply_collision_visibility(layer_visible)
	_emit_stats()


func _vec3_from_array(value: Variant) -> Vector3i:
	if value is Array and value.size() >= 3:
		return Vector3i(int(value[0]), int(value[1]), int(value[2]))
	if value is Vector3i:
		return value
	return Vector3i.ONE


func _create_building_node(building: Dictionary, def: Dictionary, local_size: Vector3i, rotated_size: Vector3i) -> Node3D:
	var root := Node3D.new()
	var pos: Vector3i = building["pos"]
	var rotation := int(building.get("rotation", 0))
	var basis := Basis(Vector3.UP, deg_to_rad(float(rotation)))
	# 建筑以本地素材原点建模。旋转后要让世界 AABB 正好等于
	# pos .. pos + rotated_size，因此把节点原点从本地角点平移到旋转后的角点。
	root.position = Vector3(pos) + Vector3(rotated_size) * 0.5 - basis * (Vector3(local_size) * 0.5)
	root.rotation_degrees.y = float(rotation)
	root.name = "Building_%s_%d" % [String(building.get("asset", "")), int(building.get("uid", 0))]
	var material_name := String(def.get("material", "mat_concrete"))
	var size := Vector3(local_size)
	var body_size := size - Vector3(0.06, 0.04, 0.06)
	var body := MeshInstance3D.new()
	body.name = "Body"
	# 建筑素材同样引用独立模型；当前模型都是 1m 立方体占位，按建筑格数缩放。
	var model_name := String(def.get("model", "cube_full"))
	var model_mesh: BoxMesh = assets.get_model_mesh(model_name)
	body.mesh = model_mesh
	var mesh_extent := model_mesh.size
	body.scale = Vector3(
		body_size.x / maxf(0.001, mesh_extent.x),
		body_size.y / maxf(0.001, mesh_extent.y),
		body_size.z / maxf(0.001, mesh_extent.z)
	)
	# BoxMesh 以原点为中心；体块必须放在建筑格的中心，而不是格子的角上。
	body.position = Vector3(size.x * 0.5, size.y * 0.5, size.z * 0.5)
	body.material_override = assets.get_material(material_name)
	root.add_child(body)

	# 屋顶压顶，让占位建筑有更清晰的体块轮廓。
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var roof_size := Vector3(size.x + 0.08, 0.12, size.z + 0.08)
	roof.mesh = assets.make_box_mesh(roof_size, "building_roof_%s" % roof_size)
	roof.position = Vector3(size.x * 0.5, size.y - 0.02 + 0.06, size.z * 0.5)
	var roof_material := "mat_roof_red"
	if int(building.get("uid", 0)) % 3 == 0:
		roof_material = "mat_roof_blue"
	elif int(building.get("uid", 0)) % 3 == 1:
		roof_material = "mat_metal"
	roof.material_override = assets.get_material(roof_material)
	root.add_child(roof)

	# 四面玻璃带：仍然由立方体构成，但让城市立面不那么单调。
	if size.y >= 2.0:
		_add_window_bands(root, size)

	if build_collision and (pick_all_buildings or bool(def.get("collision", true))):
		var body_node := StaticBody3D.new()
		body_node.name = "Collision"
		body_node.collision_layer = COLLISION_LAYER
		body_node.collision_mask = 0
		body_node.set_meta("building_uid", int(building.get("uid", -1)))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(size.x, size.y + 0.10, size.z)
		shape.shape = box
		shape.position = Vector3(size.x * 0.5, (size.y + 0.10) * 0.5, size.z * 0.5)
		body_node.add_child(shape)
		root.add_child(body_node)

	var poi := String(def.get("poi", ""))
	if poi != "":
		var label := Label3D.new()
		label.name = "PoiLabel"
		label.text = String(def.get("display_name", poi))
		label.font = _font
		label.font_size = 22
		label.outline_size = 10
		label.pixel_size = 0.002
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.modulate = Color(1.0, 0.92, 0.68, 0.95)
		label.outline_modulate = Color(0.04, 0.05, 0.06, 0.95)
		label.position = Vector3(size.x * 0.5, size.y + 1.1, size.z * 0.5)
		label.set_meta("poi_label", true)
		label.visible = show_labels
		root.add_child(label)
	return root


func _add_window_bands(root: Node3D, size: Vector3) -> void:
	var window_mat: Material = assets.get_material("mat_glass")
	var band_height := minf(1.0, maxf(0.45, size.y * 0.22))
	var band_y := maxf(1.0, size.y * 0.52)
	var thickness := 0.035
	var front := MeshInstance3D.new()
	front.name = "WindowFront"
	front.mesh = assets.make_box_mesh(
		Vector3(size.x * 0.62, band_height, thickness),
		"window_front_%s" % Vector3(size.x * 0.62, band_height, thickness)
	)
	# 窗带贴在体块外侧；体块边缘距格子边界 0.03m。
	var face_x := 0.03 - thickness * 0.5
	var face_z := 0.03 - thickness * 0.5
	front.position = Vector3(size.x * 0.5, band_y, size.z - face_z)
	front.material_override = window_mat
	root.add_child(front)
	var back := MeshInstance3D.new()
	back.name = "WindowBack"
	back.mesh = front.mesh
	back.position = Vector3(size.x * 0.5, band_y, face_z)
	back.material_override = window_mat
	root.add_child(back)
	var side := MeshInstance3D.new()
	side.name = "WindowSide"
	side.mesh = assets.make_box_mesh(
		Vector3(thickness, band_height, size.z * 0.62),
		"window_side_%s" % Vector3(thickness, band_height, size.z * 0.62)
	)
	side.position = Vector3(size.x - face_x, band_y, size.z * 0.5)
	side.material_override = window_mat
	root.add_child(side)
	var side_left := MeshInstance3D.new()
	side_left.name = "WindowSideLeft"
	side_left.mesh = side.mesh
	side_left.position = Vector3(face_x, band_y, size.z * 0.5)
	side_left.material_override = window_mat
	root.add_child(side_left)


func _create_selection_nodes() -> void:
	_selection_fill = _make_fill("SelectionFill", Color(1.0, 0.85, 0.25, 0.18))
	_selection_outline = _make_outline("SelectionOutline", Color(1.0, 0.82, 0.22, 0.95))
	_hover_fill = _make_fill("HoverFill", Color(0.35, 0.85, 1.0, 0.12))
	_hover_outline = _make_outline("HoverOutline", Color(0.42, 0.9, 1.0, 0.85))
	_selection_fill.visible = false
	_selection_outline.visible = false
	_hover_fill.visible = false
	_hover_outline.visible = false


func _make_fill(name: String, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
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


func _make_outline(name: String, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = _line_box_mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	node.material_override = material
	_overlay.add_child(node)
	return node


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


func set_selected(uid: int) -> void:
	_selected_uid = uid
	_update_selection_mesh(_selection_fill, _selection_outline, uid, Vector3.ZERO)
	_apply_selection_visibility()


func set_hovered(uid: int) -> void:
	if _hover_uid == uid:
		return
	_hover_uid = uid
	_update_selection_mesh(_hover_fill, _hover_outline, uid, Vector3.ZERO)
	_apply_selection_visibility()


func _apply_selection_visibility() -> void:
	var has_selection := _selected_uid >= 0 and _find_entry(_selected_uid).size() > 0
	var has_hover := _hover_uid >= 0 and _hover_uid != _selected_uid and _find_entry(_hover_uid).size() > 0
	_selection_fill.visible = has_selection and layer_visible
	_selection_outline.visible = has_selection and layer_visible
	_hover_fill.visible = has_hover and layer_visible
	_hover_outline.visible = has_hover and layer_visible


func _find_entry(uid: int) -> Dictionary:
	for entry in _entries:
		if int(entry["uid"]) == uid:
			return entry
	return {}


func _update_selection_mesh(fill: MeshInstance3D, outline: MeshInstance3D, uid: int, extra: Vector3) -> void:
	var entry := _find_entry(uid)
	if entry.is_empty():
		fill.visible = false
		outline.visible = false
		return
	var aabb: AABB = entry["aabb"]
	var center := aabb.get_center() + extra
	fill.position = center
	fill.scale = aabb.size + Vector3(0.1, 0.1, 0.1)
	outline.position = center
	outline.scale = aabb.size + Vector3(0.16, 0.16, 0.16)


func show_overlap_cells(cells: Array) -> void:
	_overlap_cells = cells.duplicate()
	if _overlap_node != null and is_instance_valid(_overlap_node):
		_overlap_node.free()
	_overlap_node = null
	if cells.is_empty() or not show_overlaps or not layer_visible or assets == null:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(1.02, 1.02, 1.02)
	multimesh.mesh = box
	multimesh.instance_count = cells.size()
	for i in cells.size():
		var cell: Vector3i = cells[i]
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cell) + Vector3(0.5, 0.5, 0.5)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "OverlapCells"
	mmi.multimesh = multimesh
	var overlap_material := StandardMaterial3D.new()
	overlap_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlap_material.albedo_color = Color(1.0, 0.16, 0.10, 0.48)
	overlap_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlap_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	overlap_material.no_depth_test = true
	overlap_material.render_priority = 8
	mmi.material_override = overlap_material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overlap_node = mmi
	_overlay.add_child(mmi)


func clear_overlap() -> void:
	show_overlap_cells([])


func _process(delta: float) -> void:
	if not layer_visible or camera == null:
		return
	_update_timer += delta
	if _update_timer < 0.2:
		return
	_update_timer = 0.0
	var cam_pos := camera.global_position
	var visible_count := 0
	for entry in _entries:
		var node: Node3D = entry["node"]
		if node == null or not is_instance_valid(node):
			continue
		var center: Vector3 = entry["center"]
		var aabb: AABB = entry["aabb"]
		var distance := cam_pos.distance_to(center)
		var is_visible := distance <= render_distance and (camera.is_position_in_frustum(center) or aabb.has_point(cam_pos))
		node.visible = is_visible
		if is_visible:
			visible_count += 1
	if visible_count != int(_stats.get("visible", -1)):
		_stats["visible"] = visible_count
		stats_changed.emit({"buildings": _entries.size(), "visible": visible_count})
	# 选择框跟随时保持可见性正确。
	_apply_selection_visibility()


func _apply_label_visibility() -> void:
	if _content == null:
		return
	for entry in _entries:
		var node: Node3D = entry["node"]
		if node == null:
			continue
		for child in node.get_children():
			if child is Label3D and child.has_meta("poi_label"):
				child.visible = show_labels and layer_visible


func _aabb_in_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for plane in planes:
		var normal := plane.normal
		var center := box.get_center()
		var extents := box.size * 0.5
		var radius := absf(normal.x) * extents.x + absf(normal.y) * extents.y + absf(normal.z) * extents.z
		if plane.distance_to(center) + radius < 0.0:
			return false
	return true


func get_building_uid_from_collider(collider: Object) -> int:
	if collider != null and collider.has_meta("building_uid"):
		return int(collider.get_meta("building_uid"))
	return -1


func _emit_stats() -> void:
	var stats := {
		"buildings": _entries.size() if _entries != null else 0,
		"visible": _stats["visible"],
	}
	if stats != _stats:
		_stats = stats
		stats_changed.emit(stats)
