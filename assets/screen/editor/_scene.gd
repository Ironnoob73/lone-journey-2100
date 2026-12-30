class_name EditorMainInterface
extends VBoxContainer

signal on_running
signal switch_overlay_viewport(switch: bool)
signal operate_object(operate: EditorOperate)

var _palette_expanded: bool = true
var _inspector_expanded: bool = false
## 上次打开或保存场景时所在的目录（用于下次文件对话框）。
var _scene_dialog_dir: String = ""

var mouse_cursor_depth_offset: float = 0.01

var is_running: bool = false

@onready var tool_bar: PanelContainer = $ToolBar
@onready var files_menu: MenuButton = $ToolBar/Top/Files
@onready var edit_menu: MenuButton = $ToolBar/Top/Edit
@onready var scene_menu: MenuButton = $ToolBar/Top/Scene
@onready var view_menu: MenuButton = $ToolBar/Top/View

@onready var bottom_bar: PanelContainer = $BottomBar

@onready var palette_panel: Panel = $Main/PalettePanel
@onready var palette: PalettePanel = $Main/PalettePanel/VBox/Margin/Palette
@onready var palette_expand_button: Button = $Main/PalettePanel/Expand
@onready var inspector_panel: Panel = $Main/InspectorPanel
@onready var inspector: InspectorPanel = $Main/InspectorPanel/Inspector/Margin/Inspector
@onready var inspector_expand_button: Button = $Main/InspectorPanel/Expand

@onready var open_scene_dialog: FileDialog = $OpenSceneDialog
@onready var save_scene_dialog: FileDialog = $SaveSceneDialog
@onready var message_dialog: AcceptDialog = $MessageDialog

@onready var viewport: GameViewport = $SubViewport
@onready var camera: Camera3D = $SubViewport/CameraMarker/Camera3D
@onready var viewport_mouse_input: HBoxContainer = $Main

@onready var preview: MeshInstance3D = $SubViewport/Preview
@onready var preview_outline: MeshInstance3D = $SubViewport/Preview/Outline
@onready var cursor: MeshInstance3D = $SubViewport/Cursor
@onready var cursor_area: Area3D = $SubViewport/CursorArea

@onready var y_level_limit: StaticBody3D = $SubViewport/YLevelLimit
@onready var y_level_grid: MeshInstance3D = $SubViewport/YLevelLimit/Grid


func _ready() -> void:
	var files_pop: PopupMenu= files_menu.get_popup()
	files_pop.index_pressed.connect(_on_files_menu_opt_pressed)
	var edit_pop: PopupMenu= edit_menu.get_popup()
	edit_pop.index_pressed.connect(_on_edit_menu_opt_pressed)
	var scene_pop: PopupMenu= scene_menu.get_popup()
	scene_pop.index_pressed.connect(_on_scene_menu_opt_pressed)
	open_scene_dialog.title = tr("editor.scene.open_scene")
	open_scene_dialog.file_selected.connect(_on_open_scene_dialog_file_selected)
	save_scene_dialog.title = tr("editor.scene.save_scene_as")
	save_scene_dialog.file_selected.connect(_on_save_scene_dialog_file_selected)
	message_dialog.title = tr("editor.scene.file_error")
	
	# Mesh Generator by Deepseek V4.1-1017
	
	# Preview Outline
	var outline_mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var outline_corners := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5),
		Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5),
		Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5),
	]
	var edges := [
		[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4],
		[0, 4], [1, 5], [2, 6], [3, 7],
	]
	for edge in edges:
		vertices.append(outline_corners[edge[0]])
		vertices.append(outline_corners[edge[1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	outline_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	
	preview_outline.mesh = outline_mesh
	
	# By Deepseek V4.1 flash 1214
	# 光标区域（非鼠标操作）需要检测游戏对象层与编辑器对象层，才能选中地图物件。
	for i: int in Layer3DName.GAME_SCOPE:
		cursor_area.set_collision_mask_value(i, true)
	for i: int in Layer3DName.EDITOR_SCOPE:
		cursor_area.set_collision_mask_value(i, true)
	
	# Y Level Grid
	var grid_mesh := ImmediateMesh.new()
	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES, null)
	var y := palette.current_y_level
	var width: int = 15
	var depth: int = 15
	for x in width + 1:
		grid_mesh.surface_add_vertex(Vector3(float(x), y, 0.0))
		grid_mesh.surface_add_vertex(Vector3(float(x), y, float(depth)))
	for z in depth + 1:
		grid_mesh.surface_add_vertex(Vector3(0.0, y, float(z)))
		grid_mesh.surface_add_vertex(Vector3(float(width), y, float(z)))
	# 当前层外框。
	var grid_corners := [
		Vector3(0.0, y, 0.0), Vector3(float(width), y, 0.0),
		Vector3(float(width), y, float(depth)), Vector3(0.0, y, float(depth)),
	]
	for i in 4:
		grid_mesh.surface_add_vertex(grid_corners[i])
		grid_mesh.surface_add_vertex(grid_corners[(i + 1) % 4])
	grid_mesh.surface_end()
	y_level_grid.mesh = grid_mesh


func _process(delta: float) -> void:
	viewport.camera_pos_marker.position.y = viewport.camera.size * sin(- viewport.camera_pos_marker.rotation.x)
	viewport.camera_pos_marker.position.z = viewport.camera.size * cos(viewport.camera_pos_marker.rotation.x)
	
	if Global.viewport_has_focus() or get_viewport().gui_get_focus_owner() == null:
		viewport.marker.rotation.y += (
				Input.get_action_strength("perspective_right")
				- Input.get_action_strength("perspective_left")) * delta
		viewport.camera.size += (
				Input.get_action_strength("perspective_down")
				- Input.get_action_strength("perspective_up")) * delta * 5
				
		viewport.marker.global_position += (
				(viewport.camera_pos_marker.global_position.direction_to(viewport.marker.global_position)
						* Vector3(1, 0, 1)
				).normalized() * Input.get_axis("ui_down", "ui_up") +
				(viewport.camera_pos_marker.global_position.direction_to(viewport.marker.global_position)
						* Vector3(1, 0, 1)).rotated(Vector3(0, 1, 0), deg_to_rad(90)
				).normalized() * Input.get_axis("ui_right", "ui_left") +
				Vector3(0, 1, 0) * Input.get_axis("sneak", "jump")
			) * delta * 5
	
	cursor.global_position = viewport.marker.global_position
	# 非鼠标操作时用固定在光标格子上的区域检测靠近的地图对象。
	cursor_area.global_position = round(viewport.marker.global_position)
	
	if palette.mode == PalettePanel.ToolMode.BRUSH:
		var brush_target: Dictionary = get_brush_target()
		if brush_target.is_empty():
			# 笔刷没有可作用的表面时不显示立方体选择框。
			preview.visible = false
			preview.global_position = round(viewport.marker.global_position)
		else:
			_show_brush_preview(brush_target)
	else:
		_show_box_preview()
	y_level_limit.position.x = preview.position.x
	y_level_limit.position.z = preview.position.z


## 锤、镐等工具使用的立方体选择框。
func _show_box_preview() -> void:
	preview.visible = true
	preview.basis = Basis.from_scale(Vector3(1.01, 1.01, 1.01))
	if palette.always_use_cursor.button_pressed and viewport.ray_cast.is_colliding():
		preview.global_position = round(viewport.cursor.global_position + (viewport.ray_cast.get_collision_point().direction_to(camera.global_position) * mouse_cursor_depth_offset))
	else:
		preview.global_position = round(viewport.marker.global_position)


## 笔刷使用的薄片选择框：贴合目标面的法线，覆盖命中的小块 / 面。
func _show_brush_preview(target: Dictionary) -> void:
	preview.visible = true
	var normal: Vector3 = target["normal"]
	var thickness := 0.04
	preview.basis = _sheet_basis(normal).scaled_local(Vector3(1.04, 1.04, thickness))
	preview.global_position = target["center"] + normal * (thickness * 0.5 + 0.003)


## 生成一个局部 +Z 轴指向 normal、薄片厚度方向为 Z 的基。
func _sheet_basis(normal: Vector3) -> Basis:
	var up := Vector3.UP
	if absf(normal.dot(up)) > 0.99:
		up = Vector3.FORWARD
	return Basis.looking_at(-normal, up)


## By Deepseek V4.1 flash 1214
## 取得笔刷当前作用的表面信息：{obj, face, tile, center, normal, distance}；
## 没有有效目标时返回空字典。
## - 总是使用鼠标：直接使用射线投射命中的位置与法线；
## - 非鼠标操作：在与当前层匹配、且与光标区域重叠的对象中，取离光标最近的面。
func get_brush_target() -> Dictionary:
	if palette.mode != PalettePanel.ToolMode.BRUSH or not _is_brush_layer():
		return {}
	if palette.always_use_cursor.button_pressed:
		if not viewport.ray_cast.is_colliding():
			return {}
		var collider: Object = viewport.ray_cast.get_collider()
		return resolve_brush_target_hit(collider, viewport.ray_cast.get_collision_point(), viewport.ray_cast.get_collision_normal())
	var best: Dictionary = {}
	var best_distance := INF
	var cursor_world: Vector3 = viewport.marker.global_position
	for body in cursor_area.get_overlapping_bodies():
		if not body is Node3D or not _brush_object_matches_layer(body):
			continue
		var candidate := resolve_brush_target_near(body, cursor_world)
		if candidate.is_empty():
			continue
		var distance: float = candidate["distance"]
		if distance < best_distance:
			best_distance = distance
			best = candidate
	return best


func _is_brush_layer() -> bool:
	return palette.layer == PalettePanel.MapLayer.MULTI_BLOCK or palette.layer == PalettePanel.MapLayer.SINGLE_BLOCK


func _brush_object_matches_layer(obj: Variant) -> bool:
	match palette.layer:
		PalettePanel.MapLayer.MULTI_BLOCK:
			return obj is MultiBlock
		PalettePanel.MapLayer.SINGLE_BLOCK:
			return obj is SingleBlock
	return false


## By Deepseek V4.1 flash 1214
## 鼠标操作：由射线命中的碰撞体、命中点、命中法线解析出笔刷目标。
func resolve_brush_target_hit(obj: Variant, world_point: Vector3, world_normal: Vector3) -> Dictionary:
	if not obj is Node3D or not _brush_object_matches_layer(obj):
		return {}
	var node: Node3D = obj
	var local_normal: Vector3 = node.global_transform.basis.inverse() * world_normal
	if obj is MultiBlock:
		var block: MultiBlock = obj
		var face := MultiBlock.face_from_normal(local_normal)
		if face < 0:
			return {}
		var tile := block.tile_from_local_position(face, block.to_local(world_point))
		return {
			"obj": block,
			"face": face,
			"tile": tile,
			"center": block.to_global(block.tile_face_center_local(face, tile)),
			"normal": (block.global_transform.basis * MultiBlock.face_normal(face)).normalized(),
			"distance": 0.0,
		}
	if obj is SingleBlock:
		var single: SingleBlock = obj
		var face := SingleBlock.face_from_normal(local_normal)
		if face < 0:
			return {}
		var face_normal := SingleBlock.face_normal(face)
		return {
			"obj": single,
			"face": face,
			"tile": Vector2i.ZERO,
			"center": single.to_global(face_normal * 0.5),
			"normal": (single.global_transform.basis * face_normal).normalized(),
			"distance": 0.0,
		}
	return {}


## By Deepseek V4.1 flash 1214
## 非鼠标操作：由对象与光标位置解析出离光标最近的面（大型方块还会定位到小块）。
func resolve_brush_target_near(obj: Node3D, world_point: Vector3) -> Dictionary:
	if not _brush_object_matches_layer(obj):
		return {}
	if obj is MultiBlock:
		var block: MultiBlock = obj
		var info: Dictionary = block.nearest_face_to_local_point(block.to_local(world_point))
		var face: int = info["face"]
		return {
			"obj": block,
			"face": face,
			"tile": info["tile"],
			"center": block.to_global(info["center"]),
			"normal": (block.global_transform.basis * MultiBlock.face_normal(face)).normalized(),
			"distance": block.to_global(info["nearest_point"]).distance_to(world_point),
		}
	if obj is SingleBlock:
		var single: SingleBlock = obj
		var info: Dictionary = single.nearest_face_to_local_point(single.to_local(world_point))
		var face: int = info["face"]
		return {
			"obj": single,
			"face": face,
			"tile": Vector2i.ZERO,
			"center": single.to_global(info["center"]),
			"normal": (single.global_transform.basis * SingleBlock.face_normal(face)).normalized(),
			"distance": single.to_global(info["nearest_point"]).distance_to(world_point),
		}
	return {}


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event
		if mouse_button.button_index == MouseButton.MOUSE_BUTTON_LEFT and mouse_button.pressed:
			if get_viewport().gui_get_hovered_control() == viewport_mouse_input:
				click_on_obj()
	if event.is_action_pressed("left_click"):
		click_on_obj()
		
	if event.is_action_released("ui_undo", true):
		print("Undo ", Global.undo_redo.get_current_action_name())
		Global.undo_redo.undo()
		inspector.refresh_panel()
	if event.is_action_released("ui_redo", true):
		Global.undo_redo.redo()
		inspector.refresh_panel()
		print("Redo ", Global.undo_redo.get_current_action_name())

	if event.is_action_pressed("controller_select"):
		files_menu.grab_focus()
	

func _on_files_menu_opt_pressed(index: int) -> void:
	var pop: PopupMenu = files_menu.get_popup()
	match pop.get_item_text(index):
		"editor.files.new_proj":
			pass
		"editor.files.save_proj":
			pass


func _on_edit_menu_opt_pressed(index: int) -> void:
	var pop: PopupMenu = edit_menu.get_popup()
	match pop.get_item_text(index):
		"editor.edit.undo":
			Global.undo_redo.undo()
		"editor.edit.redo":
			Global.undo_redo.redo()
	inspector.refresh_panel()


func _on_scene_menu_opt_pressed(index: int) -> void:
	var pop: PopupMenu = scene_menu.get_popup()
	# 菜单项 id 与 _scene.tscn 中 Scene 菜单的 popup/item_* /id 对应。
	match pop.get_item_id(index):
		2:
			_new_scene()
		3:
			_open_scene_dialog()
		4:
			_save_scene()
		5:
			_save_scene_as_dialog()


func _new_scene() -> void:
	if Global.world == null:
		return
	Global.world.import_scene(SceneDataResource.new_scene())
	inspector.select_an_object(null)


func _open_scene_dialog() -> void:
	if Global.world == null:
		return
	open_scene_dialog.current_dir = _scene_file_dialog_dir()
	open_scene_dialog.current_file = ""
	open_scene_dialog.popup_centered_ratio(0.8)


func _save_scene() -> void:
	if Global.world == null:
		return
	if Global.world.current_scene_path.is_empty():
		_save_scene_as_dialog()
		return
	_write_scene_file(Global.world.current_scene_path)


func _save_scene_as_dialog() -> void:
	if Global.world == null:
		return
	var current_path: String = Global.world.current_scene_path
	if not current_path.is_empty():
		save_scene_dialog.current_dir = current_path.get_base_dir()
		save_scene_dialog.current_file = current_path.get_file()
	else:
		save_scene_dialog.current_dir = _scene_file_dialog_dir()
		save_scene_dialog.current_file = "scene.json"
	save_scene_dialog.popup_centered_ratio(0.8)


func _write_scene_file(path: String) -> void:
	var save_error := Global.world.save_scene_to_file(path)
	if save_error != OK:
		_show_scene_error(tr("editor.scene.save_failed"), save_error)
		return
	_scene_dialog_dir = path.get_base_dir()
	print("Scene saved: ", path)


func _on_save_scene_dialog_file_selected(path: String) -> void:
	var save_path := path
	if save_path.get_extension().to_lower() != "json":
		save_path += ".json"
	_write_scene_file(save_path)


func _on_open_scene_dialog_file_selected(path: String) -> void:
	var load_error := Global.world.load_scene_from_file(path)
	if load_error != OK:
		_show_scene_error(tr("editor.scene.load_failed"), load_error)
		return
	_scene_dialog_dir = path.get_base_dir()
	inspector.select_an_object(null)
	print("Scene loaded: ", path)


func _scene_file_dialog_dir() -> String:
	if not _scene_dialog_dir.is_empty() and DirAccess.dir_exists_absolute(_scene_dialog_dir):
		return _scene_dialog_dir
	var default_dir := ProjectSettings.globalize_path("user://scenes")
	DirAccess.make_dir_recursive_absolute(default_dir)
	return default_dir


func _show_scene_error(message_key: String, error: Error) -> void:
	message_dialog.dialog_text = "%s\n%s" % [tr(message_key), error_string(error)]
	message_dialog.popup_centered()


func _on_run_pressed() -> void:
	is_running = true
	set_process(false)
	viewport.cursor.hide()
	preview.hide()
	cursor.hide()
	var tween: Tween = get_tree().create_tween()
	tween.tween_callback(on_running.emit)
	tween.tween_property(tool_bar, "offset_transform_position_ratio:y", -1.5, (1.5 + tool_bar.offset_transform_position_ratio.y) * 0.1)
	tween.parallel().tween_property(bottom_bar, "offset_transform_position_ratio:y", 1.5, (1.5 - bottom_bar.offset_transform_position_ratio.y) * 0.1)
	tween.parallel().tween_property(palette_panel, "offset_transform_position_ratio:x", -1.5, (1.5 + palette_panel.offset_transform_position_ratio.x) * 0.1)
	tween.parallel().tween_property(inspector_panel, "offset_transform_position_ratio:x", 1.5, (1.5 - inspector_panel.offset_transform_position_ratio.x) * 0.1)
	tween.tween_callback(hide)
	

func _on_palette_expand_pressed() -> void:
	var tween: Tween = get_tree().create_tween()
	if _palette_expanded:
		tween.tween_property(palette_panel, "offset_transform_position_ratio:x", -1.0, (1 + palette_panel.offset_transform_position_ratio.x) * 0.1)
		palette_expand_button.text = "\u25B6"
		palette_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		_palette_expanded = false
	else:
		tween.tween_property(palette_panel, "offset_transform_position_ratio:x", 0.0, abs(palette_panel.offset_transform_position_ratio.x) * 0.1)
		palette_expand_button.text = "\u25C0"
		palette_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_palette_expanded = true
		
		
func _on_inspector_expand_pressed() -> void:
	var tween: Tween = get_tree().create_tween()
	if _inspector_expanded:
		tween.tween_property(inspector_panel, "offset_transform_position_ratio:x", 1.0, (1 - inspector_panel.offset_transform_position_ratio.x) * 0.1)
		inspector_expand_button.text = "\u25C0"
		palette_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		_inspector_expanded = false
	else:
		tween.tween_property(inspector_panel, "offset_transform_position_ratio:x", 0.0, inspector_panel.offset_transform_position_ratio.x * 0.1)
		inspector_expand_button.text = "\u25B6"
		palette_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		palette_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		_inspector_expanded = true


func _on_palette_do_limit_y(toggle: bool) -> void:
	y_level_limit.visible = toggle
	viewport.ray_cast.set_collision_mask_value(Layer3DName.Name.EDITOR_Y_LIMIT, toggle)
	mouse_cursor_depth_offset = 0.01 if toggle else mouse_cursor_depth_match_mode(palette.mode)
	viewport.ray_cast.hit_from_inside = false if toggle else palette.mode == PalettePanel.ToolMode.PICKAXE


func _on_palette_limited_y_level(value: int) -> void:
	y_level_limit.position.y = value - 0.5


func _on_palette_layer_switch(layer: PalettePanel.MapLayer) -> void:
	var off_bool: bool = layer == PalettePanel.MapLayer.NONE or palette.use_other_layer_collision.button_pressed
	for i in Layer3DName.GAME_SCOPE:
		viewport.camera.set_cull_mask_value(i, off_bool)
		viewport.ray_cast.set_collision_mask_value(i, off_bool)
	for i in Layer3DName.EDITOR_SCOPE:
		viewport.camera.set_cull_mask_value(i, off_bool)
		viewport.ray_cast.set_collision_mask_value(i, off_bool)
	if not off_bool:
		viewport.camera.set_cull_mask_value(Layer3DName.match_editor_layer(layer), true)
		viewport.ray_cast.set_collision_mask_value(Layer3DName.match_editor_layer(layer), true)
	switch_overlay_viewport.emit(not off_bool)


func _on_palette_mode_switch(mode_name: String) -> void:
	mouse_cursor_depth_offset = mouse_cursor_depth_match_mode(mode_name)
	viewport.ray_cast.hit_from_inside = mode_name == "pickaxe"


func view_setup(pos: Vector2, not_init: bool = true) -> void:
	if viewport.perspective_in_rotate:
		viewport.marker.rotation.y = viewport.perspective_rad - deg_to_rad((pos.x if not_init else 0.0) - viewport.perspective_from.x)
		viewport.camera_pos_marker.rotation.x = clamp(viewport.perspective_angle - deg_to_rad((pos.y if not_init else -30.0) - viewport.perspective_from.y), deg_to_rad(-90), deg_to_rad(90))


func mouse_cursor_depth_match_mode(mode_name) -> float:
	match mode_name:
		"hammer":
			return 0.01
		_:
			return -0.01


func click_on_obj() -> void:
	# Brush function by Deepseek V4.1 flash 1214
	if palette.mode == PalettePanel.ToolMode.BRUSH:
		var target := get_brush_target()
		if target.is_empty():
			return
		var operate: EditorOperate = EditorOperate.new()
		operate.layer = palette.layer
		operate.obj = target["obj"]
		operate.pos = Vector3i((target["center"] as Vector3).round())
		operate.action = palette.mode
		operate.material = palette.current_material
		operate.face = target["face"]
		operate.tile = target["tile"]
		operate_object.emit(operate)
		return
	
	var obj: Node3D = null
	if viewport.ray_cast.is_colliding() and palette.always_use_cursor.button_pressed:
		obj = viewport.ray_cast.get_collider()
	elif cursor_area.has_overlapping_bodies():
		obj = ExtendedMath.area_get_nearest_obj(cursor_area, cursor_area.get_overlapping_bodies())
	
	match palette.mode:
		PalettePanel.ToolMode.HAMMER, PalettePanel.ToolMode.PICKAXE:
			var operate: EditorOperate = EditorOperate.new()
			operate.layer = palette.layer
			operate.obj = obj
			operate.pos = Vector3i(preview.global_position)
			operate.action = palette.mode
			if palette.current_material:
				operate.material = palette.current_material
			operate_object.emit(operate)
		PalettePanel.ToolMode.SELECT:
			inspector.select_an_object(obj)
			_inspector_expanded = obj == null
			_on_inspector_expand_pressed()


func on_run_ending() -> void:
	is_running = false
	set_process(true)
	viewport.cursor.show()
	preview.show()
	cursor.show()
	var tween: Tween = get_tree().create_tween()
	tween.tween_callback(show)
	tween.tween_property(tool_bar, "offset_transform_position_ratio:y", 0, abs(tool_bar.offset_transform_position_ratio.y) * 0.1)
	tween.parallel().tween_property(bottom_bar, "offset_transform_position_ratio:y", 0, bottom_bar.offset_transform_position_ratio.y * 0.1)
	tween.parallel().tween_property(palette_panel, "offset_transform_position_ratio:x", 0 if _palette_expanded else -1, abs(palette_panel.offset_transform_position_ratio.x) * 0.1)
	tween.parallel().tween_property(inspector_panel, "offset_transform_position_ratio:x", 0 if _inspector_expanded else 1, inspector_panel.offset_transform_position_ratio.x * 0.1)
	tween.parallel().tween_property(viewport.camera_pos_marker, "position:x", 0, 0.1)
	tween.parallel().tween_property(viewport.camera_pos_marker, "rotation:x", viewport.perspective_angle, 0.1)
	tween.parallel().tween_property(viewport.camera_pos_marker, "rotation:y", 0, 0.1)
	tween.parallel().tween_property(viewport.camera_pos_marker, "rotation:z", 0, 0.1)
