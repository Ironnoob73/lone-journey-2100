extends Node3D
## Ruinfall 3D 体素地图编辑器入口。
##
## 运行方式（在 Godot 中单独运行本场景，或用命令行）：
##   godot --path . res://assets/map_editior/map_editor.tscn
##
## 工程数据独立于 Godot PackedScene；详见 core/map_project.gd 与 README.md。

const MapProject = preload("res://assets/map_editior/core/map_project.gd")
const SceneData = preload("res://assets/map_editior/core/scene_data.gd")
const AssetFactory = preload("res://assets/map_editior/core/asset_factory.gd")
const BlockRenderer = preload("res://assets/map_editior/core/block_chunk_renderer.gd")
const BuildingRenderer = preload("res://assets/map_editior/core/building_renderer.gd")
const AreaRenderer = preload("res://assets/map_editior/core/area_renderer.gd")
const GroundRenderer = preload("res://assets/map_editior/core/ground_renderer.gd")
const MapRuntime = preload("res://assets/map_editior/core/map_runtime.gd")
const CityImporter = preload("res://assets/map_editior/editor/city_importer.gd")
const EditorCamera = preload("res://assets/map_editior/editor/editor_camera.gd")
const EditorUI = preload("res://assets/map_editior/editor/editor_ui.gd")

const BLOCK_COLLISION_LAYER := 2
const BUILDING_COLLISION_LAYER := 4
const GROUND_COLLISION_LAYER := 8
const SAMPLE_PROJECT := "res://map_projects/demo_city"

var project: RefCounted
var assets: RefCounted
var camera: Camera3D
var block_renderer: Node3D
var building_renderer: Node3D
var area_renderer: Node3D
var ground_renderer: Node3D
var ui: Control

var current_layer: String = "blocks"
var active_tool: String = "paint"
var ground_mode: bool = false
var current_y: int = 0
var building_rotation: int = 0
var brush_size: int = 2
var sculpt_strength: float = 0.35
var height_range: float = 4.0
var render_distance: float = 128.0
var grid_visible: bool = true
var show_overlaps: bool = true
var show_labels: bool = false
var dirty: bool = false

var selected_block: String = "grass"
var selected_building: String = "house_small"
var selected_area: String = "area_trigger"
var selected_material: String = "mat_grass"
var selected_model: String = "cube_full"
var selected_texture: String = ""

var active_asset_kind: String = "block"
var selected_object_type: String = ""
var selected_object_uid: int = -1

var undo_stack: Array = []
var redo_stack: Array = []
var _stroke_snapshot: Dictionary = {}
var _stroke_changed: bool = false

var _layer_visibility := {
	"blocks": true,
	"buildings": true,
	"areas": false,
	"ground": true,
}

var _grid_node: Node3D
var _grid_mesh: MeshInstance3D
var _preview_root: Node3D
var _preview_fill: MeshInstance3D
var _preview_outline: MeshInstance3D
var _preview_fill_material: StandardMaterial3D
var _preview_outline_material: StandardMaterial3D

var _last_mouse := Vector2.ZERO
var _orbiting := false
var _panning := false
var _left_down := false
var _last_edit_cell := Vector3i(999999, 999999, 999999)
var _last_ground_key := Vector2i(999999, 999999)

var _cursor_valid := false
var _cursor_block_cell := Vector3i.ZERO
var _cursor_building_pos := Vector3i.ZERO
var _cursor_area_pos := Vector3i.ZERO
var _cursor_ground_cell := Vector2i(-1, -1)
var _cursor_ground_corner := Vector2i(-1, -1)
var _cursor_ground_height := 0.0
var _hover_building_uid := -1
var _hover_area_uid := -1
var _overlap_cells: Array = []
var _global_overlap_cells: Array = []

var _perf_timer := 0.0
var _stats := {}
var _ground_triangles := 0
var _area_count := 0
var _initial_sample_loaded := false


func _ready() -> void:
	_restore_window_border()
	_build_environment()
	project = _load_initial_project()
	assets = AssetFactory.new(project)
	_ensure_selection_defaults()
	_build_camera()
	_build_renderers()
	_build_grid()
	_build_preview()
	_build_ui()
	camera.focus_map(project.scene.size)
	refresh_all_renderers()
	ui.sync_from_project()
	ui.refresh_assets()
	if _initial_sample_loaded:
		ui.set_status("已打开示例城市。你可以直接编辑，或按“生成城市”重新生成；保存时会提示选择位置。")
	else:
		ui.set_status("新建空白工程。右键旋转 · 中键平移 · 滚轮缩放 · F 聚焦。")
	set_process(true)


func _restore_window_border() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	var window := get_window()
	window.borderless = false
	window.transparent = false
	window.mode = Window.MODE_WINDOWED
	window.title = "Ruinfall 地图编辑器"
	window.min_size = Vector2i(1280, 760)
	var screen := DisplayServer.screen_get_usable_rect()
	var target := Vector2i(
		mini(1600, maxi(1280, screen.size.x - 80)),
		mini(960, maxi(760, screen.size.y - 80))
	)
	window.size = target
	window.position = screen.position + (screen.size - target) / 2
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, false)


func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#4a7396")
	sky_material.sky_horizon_color = Color("#c3d3df")
	sky_material.sky_curve = 0.22
	sky_material.ground_bottom_color = Color("#1b2834")
	sky_material.ground_horizon_color = Color("#6f8291")
	sky_material.sun_angle_max = 22.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#cfdae7")
	environment.ambient_light_energy = 0.32
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	var world_environment := WorldEnvironment.new()
	world_environment.name = "EditorEnvironment"
	world_environment.environment = environment
	add_child(world_environment)
	var sun := DirectionalLight3D.new()
	sun.name = "EditorSun"
	sun.rotation_degrees = Vector3(-52.0, -36.0, 0.0)
	sun.light_color = Color("#fff0d2")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "EditorFill"
	fill.rotation_degrees = Vector3(-32.0, 142.0, 0.0)
	fill.light_color = Color("#a9c8e8")
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	add_child(fill)


func _load_initial_project() -> RefCounted:
	var project_path := ProjectSettings.globalize_path(SAMPLE_PROJECT)
	if DirAccess.dir_exists_absolute(project_path):
		var result := MapProject.load_from(SAMPLE_PROJECT)
		if result.get("ok", false):
			var loaded = result["project"]
			loaded.source_path = ""
			loaded.source_kind = ""
			_initial_sample_loaded = true
			return loaded
		push_warning("无法加载示例工程：" + String(result.get("error", "")))
	return MapProject.new()


func _build_camera() -> void:
	camera = EditorCamera.new()
	camera.name = "EditorCamera"
	camera.fov = 58.0
	camera.near = 0.05
	camera.far = 1400.0
	add_child(camera)
	camera.current = true


func _build_renderers() -> void:
	ground_renderer = GroundRenderer.new()
	ground_renderer.name = "GroundRenderer"
	add_child(ground_renderer)
	ground_renderer.mesh_rebuilt.connect(_on_ground_rebuilt)

	area_renderer = AreaRenderer.new()
	area_renderer.name = "AreaRenderer"
	add_child(area_renderer)
	area_renderer.stats_changed.connect(_on_area_stats)

	block_renderer = BlockRenderer.new()
	block_renderer.name = "BlockRenderer"
	add_child(block_renderer)
	block_renderer.build_collision = true
	block_renderer.pick_all_blocks = true
	block_renderer.stats_changed.connect(_on_block_stats)

	building_renderer = BuildingRenderer.new()
	building_renderer.name = "BuildingRenderer"
	add_child(building_renderer)
	building_renderer.build_collision = true
	building_renderer.pick_all_buildings = true
	building_renderer.stats_changed.connect(_on_building_stats)


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "EditorUI"
	canvas.layer = 10
	add_child(canvas)
	ui = EditorUI.new()
	ui.name = "UI"
	canvas.add_child(ui)
	ui.setup(self)


# ---------------------------------------------------------------------------
# 渲染刷新
# ---------------------------------------------------------------------------

func refresh_all_renderers() -> void:
	if project == null or assets == null:
		return
	assets.bind_project(project)
	_map_scene_defaults()
	var diagonal := Vector3(project.scene.size).length()
	render_distance = clampf(render_distance, 24.0, 320.0)
	block_renderer.render_distance = render_distance
	block_renderer.unload_margin = maxf(24.0, diagonal * 0.25)
	block_renderer.set_layer_visible(_layer_visibility["blocks"])
	block_renderer.setup(project, project.scene, assets, camera)
	building_renderer.render_distance = render_distance + 40.0
	building_renderer.set_layer_visible(_layer_visibility["buildings"])
	building_renderer.set_show_labels(show_labels)
	building_renderer.set_show_overlaps(show_overlaps)
	building_renderer.setup(project, project.scene, assets, camera)
	area_renderer.set_show_labels(show_labels)
	area_renderer.set_layer_visible(_layer_visibility["areas"])
	area_renderer.setup(project, project.scene, assets)
	ground_renderer.set_layer_visible(_layer_visibility["ground"])
	ground_renderer.setup(project, project.scene, assets)
	_rebuild_grid()
	_clear_preview()
	if ui != null:
		ui.sync_from_project()


func _map_scene_defaults() -> void:
	project.scene.ensure_ground()
	current_y = clampi(current_y, 0, maxi(0, project.scene.size.y - 1))
	building_rotation = posmod(building_rotation, 360)
	if posmod(building_rotation, 90) != 0:
		building_rotation = 0


func _rebind_scene_renderers() -> void:
	if block_renderer != null:
		block_renderer.set_scene(project.scene)
		block_renderer.set_layer_visible(_layer_visibility["blocks"])
	if building_renderer != null:
		building_renderer.set_scene(project.scene)
		building_renderer.set_layer_visible(_layer_visibility["buildings"])
		building_renderer.set_show_labels(show_labels)
		building_renderer.set_show_overlaps(show_overlaps)
	if area_renderer != null:
		area_renderer.set_scene(project.scene)
		area_renderer.set_layer_visible(_layer_visibility["areas"])
	if ground_renderer != null:
		ground_renderer.set_scene(project.scene)
		ground_renderer.set_layer_visible(_layer_visibility["ground"])


func _on_block_stats(stats: Dictionary) -> void:
	_stats["block"] = stats
	_update_performance()


func _on_building_stats(stats: Dictionary) -> void:
	_stats["building"] = stats
	_update_performance()


func _on_area_stats(stats: Dictionary) -> void:
	_area_count = int(stats.get("areas", 0))
	_update_performance()


func _on_ground_rebuilt(stats: Dictionary) -> void:
	_ground_triangles = int(stats.get("triangles", 0))
	_update_performance()


func _update_performance() -> void:
	if ui == null:
		return
	var block_stats: Dictionary = _stats.get("block", {})
	var building_stats: Dictionary = _stats.get("building", {})
	var result := {
		"fps": Engine.get_frames_per_second(),
		"loaded_chunks": int(block_stats.get("loaded_chunks", 0)),
		"block_instances": int(block_stats.get("block_instances", 0)),
		"buildings": int(building_stats.get("buildings", project.scene.buildings.size() if project != null else 0)),
		"visible_buildings": int(building_stats.get("visible", 0)),
		"areas": _area_count,
		"ground_triangles": _ground_triangles,
	}
	ui.set_performance(result)


# ---------------------------------------------------------------------------
# 网格与预览
# ---------------------------------------------------------------------------

func _build_grid() -> void:
	_grid_node = Node3D.new()
	_grid_node.name = "EditorGrid"
	add_child(_grid_node)
	_grid_mesh = MeshInstance3D.new()
	_grid_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid_node.add_child(_grid_mesh)
	_rebuild_grid()


func _rebuild_grid() -> void:
	if _grid_mesh == null or project == null:
		return
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var y := float(current_y) + 0.006
	var width: int = project.scene.size.x
	var depth: int = project.scene.size.z
	var height: int = project.scene.size.y
	for x in width + 1:
		var color := Color(0.75, 0.82, 0.9, 0.10)
		if x % 8 == 0:
			color = Color(0.86, 0.72, 0.4, 0.32)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(float(x), y, 0.0))
		mesh.surface_add_vertex(Vector3(float(x), y, float(depth)))
	for z in depth + 1:
		var color := Color(0.75, 0.82, 0.9, 0.10)
		if z % 8 == 0:
			color = Color(0.86, 0.72, 0.4, 0.32)
		mesh.surface_set_color(color)
		mesh.surface_add_vertex(Vector3(0.0, y, float(z)))
		mesh.surface_add_vertex(Vector3(float(width), y, float(z)))
	# 当前层外框。
	mesh.surface_set_color(Color(0.98, 0.79, 0.35, 0.9))
	var corners := [
		Vector3(0.0, y, 0.0), Vector3(float(width), y, 0.0),
		Vector3(float(width), y, float(depth)), Vector3(0.0, y, float(depth)),
	]
	for i in 4:
		mesh.surface_add_vertex(corners[i])
		mesh.surface_add_vertex(corners[(i + 1) % 4])
	# 场景体积的竖直边框。
	mesh.surface_set_color(Color(0.55, 0.72, 0.95, 0.4))
	for corner in [Vector3(0, 0, 0), Vector3(width, 0, 0), Vector3(0, 0, depth), Vector3(width, 0, depth)]:
		mesh.surface_add_vertex(Vector3(corner.x, 0.0, corner.z))
		mesh.surface_add_vertex(Vector3(corner.x, float(height), corner.z))
	mesh.surface_end()
	_grid_mesh.mesh = mesh
	_grid_node.visible = grid_visible


func _build_preview() -> void:
	_preview_root = Node3D.new()
	_preview_root.name = "ToolPreview"
	add_child(_preview_root)
	_preview_fill_material = StandardMaterial3D.new()
	_preview_fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_fill_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_fill_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_preview_fill_material.no_depth_test = true
	_preview_fill_material.albedo_color = Color(0.3, 1.0, 0.5, 0.16)
	_preview_outline_material = StandardMaterial3D.new()
	_preview_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_outline_material.no_depth_test = true
	_preview_outline_material.albedo_color = Color(0.4, 1.0, 0.55, 0.95)
	_preview_fill = MeshInstance3D.new()
	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3.ONE
	_preview_fill.mesh = fill_mesh
	_preview_fill.material_override = _preview_fill_material
	_preview_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_root.add_child(_preview_fill)
	_preview_outline = MeshInstance3D.new()
	_preview_outline.mesh = _line_box_mesh()
	_preview_outline.material_override = _preview_outline_material
	_preview_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_root.add_child(_preview_outline)
	_preview_root.visible = false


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
		[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4],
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


func _show_preview_box(origin: Vector3, box_size: Vector3, color: Color) -> void:
	if _preview_root == null:
		return
	_preview_root.visible = true
	_preview_fill.position = origin + box_size * 0.5
	_preview_fill.scale = box_size
	_preview_outline.position = origin + box_size * 0.5
	_preview_outline.scale = box_size
	_preview_fill_material.albedo_color = Color(color.r, color.g, color.b, 0.16)
	_preview_outline_material.albedo_color = Color(color.r, color.g, color.b, 0.95)


func _hide_preview_only() -> void:
	if _preview_root != null:
		_preview_root.visible = false


func _clear_preview() -> void:
	_hide_preview_only()
	_cursor_valid = false
	_overlap_cells.clear()
	if building_renderer != null:
		building_renderer.set_hovered(-1)
		_refresh_overlap_overlay()
	if area_renderer != null:
		area_renderer.set_selected(selected_object_uid if selected_object_type == "area" else -1)


## 扫描所有建筑实例，持久显示“重叠格”提示框。提示框仅属于编辑器视图，
## 不写入场景或工程文件。
func _refresh_overlap_overlay() -> void:
	_global_overlap_cells.clear()
	if building_renderer == null or not show_overlaps:
		return
	var owner_cells := {}
	var overlaps := {}
	var count := 0
	for building in project.scene.buildings:
		var cells: Dictionary = project.scene.building_cell_set(building, project.buildings)
		for cell in cells.keys():
			if owner_cells.has(cell):
				if not overlaps.has(cell):
					overlaps[cell] = true
					count += 1
			else:
				owner_cells[cell] = true
	_global_overlap_cells = overlaps.keys()
	if _global_overlap_cells.size() > 4096:
		_global_overlap_cells.resize(4096)
	building_renderer.show_overlap_cells(_global_overlap_cells)


# ---------------------------------------------------------------------------
# 输入
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_handle_mouse_motion(event)
		return
	if event is InputEventMouseButton:
		_handle_mouse_button(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	_last_mouse = event.position
	if _orbiting:
		camera.orbit(event.relative)
		_update_targets(_last_mouse)
		get_viewport().set_input_as_handled()
		return
	if _panning:
		camera.pan(event.relative)
		_update_targets(_last_mouse)
		get_viewport().set_input_as_handled()
		return
	if ui != null and (ui.is_mouse_over_ui(event.position) or ui.is_blocking_dialog_open()):
		_hide_preview_only()
		return
	_update_targets(event.position)
	if _left_down and _is_drag_edit_tool():
		_apply_tool_at_cursor()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if ui != null and (ui.is_mouse_over_ui(event.position) or ui.is_blocking_dialog_open()):
			return
		camera.zoom(1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0)
		_update_targets(event.position)
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if _event_should_ignore_ui(event):
			return
		_orbiting = event.pressed
		return
	if event.button_index == MOUSE_BUTTON_MIDDLE:
		if _event_should_ignore_ui(event):
			return
		_panning = event.pressed
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if ui != null and (ui.is_mouse_over_ui(event.position) or ui.is_blocking_dialog_open()):
			return
		_last_mouse = event.position
		_left_down = true
		_update_targets(event.position)
		if _cursor_valid or _hover_building_uid >= 0 or _hover_area_uid >= 0:
			_begin_edit()
			_apply_tool_at_cursor()
			# 建筑/区域放置只执行一次，避免拖动时刷出一串重叠实例。
			if not _is_drag_edit_tool():
				_end_edit()
		get_viewport().set_input_as_handled()
	else:
		_left_down = false
		_last_edit_cell = Vector3i(999999, 999999, 999999)
		_last_ground_key = Vector2i(999999, 999999)
		_end_edit()


func _event_should_ignore_ui(event: InputEventMouseButton) -> bool:
	if not event.pressed:
		return false
	return ui != null and (ui.is_mouse_over_ui(event.position) or ui.is_blocking_dialog_open())


func _handle_key(event: InputEventKey) -> void:
	var ctrl := event.ctrl_pressed
	if ctrl and event.keycode == KEY_S:
		_on_save_shortcut(event.shift_pressed)
		return
	if ctrl and event.keycode == KEY_O:
		if ui != null:
			ui.request_open_folder_dialog()
		return
	if ctrl and event.keycode == KEY_N:
		if ui != null:
			ui.request_new_project()
		return
	if ctrl and event.keycode == KEY_Z:
		undo()
		return
	if ctrl and event.keycode == KEY_Y:
		redo()
		return
	match event.keycode:
		KEY_ESCAPE:
			_clear_preview()
			_clear_selection()
			if ui != null:
				ui.refresh_selection_info()
		KEY_F:
			if ui == null or not ui.is_blocking_dialog_open():
				_focus_camera()
		KEY_R:
			if ui == null or not ui.is_blocking_dialog_open():
				if selected_object_type == "building" and selected_object_uid >= 0:
					rotate_selected_object()
				else:
					set_building_rotation(building_rotation + 90)
		KEY_G:
			set_ground_mode(not ground_mode)
		KEY_DELETE, KEY_BACKSPACE:
			if selected_object_uid >= 0 and (ui == null or not ui.is_blocking_dialog_open()):
				delete_selected_object()
		KEY_PAGEUP:
			set_current_y(current_y + 1)
		KEY_PAGEDOWN:
			set_current_y(current_y - 1)
		KEY_UP:
			set_current_y(current_y + 1)
		KEY_DOWN:
			set_current_y(current_y - 1)


func _on_save_shortcut(save_as: bool) -> void:
	if ui == null:
		return
	if save_as or project.source_path == "":
		ui.request_save_folder_dialog()
	else:
		var result := save_project(project.source_path, project.source_kind == "zip")
		if not result.get("ok", false):
			ui.set_status(String(result.get("error", "保存失败")), true)


func _is_drag_edit_tool() -> bool:
	if ground_mode:
		return true
	if current_layer == "blocks":
		return active_tool == "paint" or active_tool == "erase"
	return false


func _process(delta: float) -> void:
	_handle_keyboard_movement(delta)
	_perf_timer += delta
	if _perf_timer >= 0.4:
		_perf_timer = 0.0
		_update_performance()


func _handle_keyboard_movement(delta: float) -> void:
	if not is_inside_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	if ui != null and ui.is_blocking_dialog_open():
		return
	var direction := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		direction.z -= 1.0
	if Input.is_key_pressed(KEY_S):
		direction.z += 1.0
	if Input.is_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		direction.x += 1.0
	if direction == Vector3.ZERO:
		return
	var speed := maxf(2.0, camera.distance * 0.55) * delta
	if Input.is_key_pressed(KEY_SHIFT):
		speed *= 2.5
	var forward := Vector3(-camera.global_transform.basis.z.x, 0.0, -camera.global_transform.basis.z.z).normalized()
	var right := camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	camera.move_ground((right * direction.x + forward * -direction.z) * speed)
	_update_targets(_last_mouse)


# ---------------------------------------------------------------------------
# 光标与工具
# ---------------------------------------------------------------------------

func _update_targets(mouse_position: Vector2) -> void:
	if project == null or camera == null:
		return
	if ui != null and (ui.is_mouse_over_ui(mouse_position) or ui.is_blocking_dialog_open()):
		_hide_preview_only()
		return
	_last_mouse = mouse_position
	_cursor_valid = false
	_hover_building_uid = -1
	_hover_area_uid = -1
	_hide_preview_only()
	if ground_mode:
		if not _layer_visibility["ground"]:
			return
		_update_ground_target(mouse_position)
		return
	if not _layer_visibility.get(current_layer, true):
		return
	match current_layer:
		"blocks":
			_update_block_target(mouse_position)
		"buildings":
			_update_building_target(mouse_position)
		"areas":
			_update_area_target(mouse_position)


func _raycast(mask: int) -> Dictionary:
	var ray: Dictionary = camera.screen_ray(_last_mouse)
	var query := PhysicsRayQueryParameters3D.create(ray["origin"], ray["origin"] + ray["direction"] * 1200.0, mask)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return get_world_3d().direct_space_state.intersect_ray(query)


func _update_block_target(mouse_position: Vector2) -> void:
	var ray: Dictionary = camera.screen_ray(mouse_position)
	if active_tool == "paint":
		var hit := _raycast(BLOCK_COLLISION_LAYER | GROUND_COLLISION_LAYER)
		if not hit.is_empty():
			var collider := hit.get("collider") as CollisionObject3D
			if collider != null and (collider.collision_layer & BLOCK_COLLISION_LAYER) != 0:
				var hit_cell := _cell_from_hit(hit)
				var normal: Vector3 = hit.get("normal", Vector3.UP)
				var target := hit_cell + Vector3i(roundi(normal.x), roundi(normal.y), roundi(normal.z))
				_set_block_cursor(target)
			elif collider != null and (collider.collision_layer & GROUND_COLLISION_LAYER) != 0:
				var point: Vector3 = hit["position"]
				_set_block_cursor(Vector3i(floori(point.x), current_y, floori(point.z)))
		else:
			_set_block_cursor(_plane_block_cell(ray, float(current_y)))
	elif active_tool == "erase" or active_tool == "pick":
		var hit := _raycast(BLOCK_COLLISION_LAYER)
		if not hit.is_empty():
			var cell := _cell_from_hit(hit)
			if project.scene.get_block(cell) != "":
				_cursor_block_cell = cell
				_cursor_valid = true
				_show_preview_box(Vector3(cell), Vector3.ONE, Color(1.0, 0.35, 0.28) if active_tool == "erase" else Color(0.4, 0.85, 1.0))
				_last_edit_cell = cell


func _set_block_cursor(cell: Vector3i) -> void:
	if cell.x < 0 or cell.y < 0 or cell.z < 0:
		return
	if cell.x >= project.scene.size.x or cell.y >= project.scene.size.y or cell.z >= project.scene.size.z:
		return
	_cursor_block_cell = cell
	_cursor_valid = true
	_show_preview_box(Vector3(cell), Vector3.ONE, Color(0.35, 1.0, 0.45))


func _plane_block_cell(ray: Dictionary, plane_y: float) -> Vector3i:
	var origin: Vector3 = ray["origin"]
	var direction: Vector3 = ray["direction"]
	if absf(direction.y) < 0.00001:
		return Vector3i(999999, 999999, 999999)
	var t := (plane_y - origin.y) / direction.y
	if t < 0.0:
		return Vector3i(999999, 999999, 999999)
	var point := origin + direction * t
	return Vector3i(floori(point.x), int(plane_y), floori(point.z))


func _cell_from_hit(hit: Dictionary) -> Vector3i:
	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	var inside := point - normal * 0.01
	return Vector3i(floori(inside.x), floori(inside.y), floori(inside.z))


func _update_building_target(mouse_position: Vector2) -> void:
	if active_tool == "place":
		var ray: Dictionary = camera.screen_ray(mouse_position)
		var cell := _plane_block_cell(ray, float(current_y))
		if cell.x > 100000:
			return
		var def: Dictionary = project.buildings.get(selected_building, {})
		if def.is_empty():
			return
		var base_size := _vec3_from_array(def.get("size", [1, 1, 1]))
		var size := SceneData.rotated_size(base_size, building_rotation)
		if size.x > project.scene.size.x or size.z > project.scene.size.z or size.y > project.scene.size.y:
			_show_preview_box(Vector3(cell), Vector3(size), Color(1.0, 0.25, 0.2))
			return
		cell.x = clampi(cell.x, 0, project.scene.size.x - size.x)
		cell.z = clampi(cell.z, 0, project.scene.size.z - size.z)
		cell.y = clampi(current_y, 0, project.scene.size.y - size.y)
		_cursor_building_pos = cell
		_cursor_valid = true
		var candidate := {
			"asset": selected_building,
			"pos": cell,
			"rotation": building_rotation,
		}
		var overlap: Dictionary = project.scene.overlapping_buildings(candidate, project.buildings, -1, 512)
		_overlap_cells = overlap["cells"]
		var shown := {}
		for c in _global_overlap_cells:
			shown[c] = true
		for c in _overlap_cells:
			shown[c] = true
		building_renderer.show_overlap_cells(shown.keys())
		var color := Color(1.0, 0.62, 0.25) if not _overlap_cells.is_empty() else Color(0.35, 0.9, 1.0)
		_show_preview_box(Vector3(cell), Vector3(size), color)
	else:
		var hit := _raycast(BUILDING_COLLISION_LAYER)
		if not hit.is_empty():
			var collider := hit.get("collider") as CollisionObject3D
			if collider != null and collider.has_meta("building_uid"):
				_hover_building_uid = int(collider.get_meta("building_uid"))
				building_renderer.set_hovered(_hover_building_uid)
		_refresh_overlap_overlay()


func _update_area_target(mouse_position: Vector2) -> void:
	if active_tool == "place":
		var ray: Dictionary = camera.screen_ray(mouse_position)
		var cell := _plane_block_cell(ray, float(current_y))
		if cell.x > 100000:
			return
		var def: Dictionary = project.areas.get(selected_area, {})
		if def.is_empty():
			return
		var size := _vec3_from_array(def.get("size", [1, 1, 1]))
		if size.x > project.scene.size.x or size.z > project.scene.size.z or size.y > project.scene.size.y:
			return
		cell.x = clampi(cell.x, 0, project.scene.size.x - size.x)
		cell.z = clampi(cell.z, 0, project.scene.size.z - size.z)
		cell.y = clampi(current_y, 0, project.scene.size.y - size.y)
		_cursor_area_pos = cell
		_cursor_valid = true
		_show_preview_box(Vector3(cell), Vector3(size), Color(0.85, 0.45, 1.0))
	else:
		var ray: Dictionary = camera.screen_ray(mouse_position)
		var uid: int = area_renderer.pick(ray["origin"], ray["direction"])
		if uid >= 0:
			_hover_area_uid = uid
		area_renderer.set_selected(selected_object_uid if selected_object_type == "area" else -1)


func _update_ground_target(mouse_position: Vector2) -> void:
	if not project.scene.ground.enabled:
		return
	var hit := _raycast(GROUND_COLLISION_LAYER)
	if hit.is_empty():
		# 网格线/格点正好落在三角形共享边上时，单条射线可能擦过。用极小屏幕偏移
		# 重试几次，避免用户点到网格线时笔刷无响应。
		var saved_mouse := _last_mouse
		for offset in [Vector2(0.6, 0.6), Vector2(-0.6, 0.6), Vector2(0.6, -0.6), Vector2(-0.6, -0.6)]:
			_last_mouse = mouse_position + offset
			hit = _raycast(GROUND_COLLISION_LAYER)
			if not hit.is_empty():
				break
		_last_mouse = saved_mouse
	if hit.is_empty():
		return
	var point: Vector3 = hit["position"]
	var cell_x := clampi(floori(point.x), 0, project.scene.size.x - 1)
	var cell_z := clampi(floori(point.z), 0, project.scene.size.z - 1)
	_cursor_ground_cell = Vector2i(cell_x, cell_z)
	_cursor_ground_corner = Vector2i(
		clampi(roundi(point.x), 0, project.scene.ground.width),
		clampi(roundi(point.z), 0, project.scene.ground.depth)
	)
	_cursor_ground_height = ground_renderer.get_height_at(float(cell_x) + 0.5, float(cell_z) + 0.5)
	_cursor_valid = true
	var extent := float(brush_size * 2 + 1)
	var origin := Vector3(
		float(cell_x) + 0.5 - extent * 0.5,
		_cursor_ground_height + 0.05,
		float(cell_z) + 0.5 - extent * 0.5
	)
	var color := Color(0.35, 0.95, 0.9)
	if active_tool == "raise":
		color = Color(0.4, 1.0, 0.55)
	elif active_tool == "lower":
		color = Color(1.0, 0.55, 0.3)
	elif active_tool == "smooth":
		color = Color(0.5, 0.8, 1.0)
	_show_preview_box(origin, Vector3(extent, 0.03, extent), color)


func _apply_tool_at_cursor() -> void:
	if not _cursor_valid and _hover_building_uid < 0 and _hover_area_uid < 0:
		return
	match current_layer:
		"blocks":
			_apply_block_tool()
		"buildings":
			_apply_building_tool()
		"areas":
			_apply_area_tool()
	if ground_mode:
		_apply_ground_tool()


func _apply_block_tool() -> void:
	if current_layer != "blocks" or ground_mode:
		return
	if active_tool == "paint":
		if _last_edit_cell == _cursor_block_cell:
			return
		_last_edit_cell = _cursor_block_cell
		if not project.scene.set_block(_cursor_block_cell, selected_block):
			return
		block_renderer.mark_dirty(_cursor_block_cell)
		_mark_scene_changed()
	elif active_tool == "erase":
		if _last_edit_cell == _cursor_block_cell:
			return
		_last_edit_cell = _cursor_block_cell
		if project.scene.erase_block(_cursor_block_cell):
			block_renderer.mark_dirty(_cursor_block_cell)
			_mark_scene_changed()
	elif active_tool == "pick":
		var block_name: String = project.scene.get_block(_cursor_block_cell)
		if block_name != "":
			selected_block = block_name
			active_asset_kind = "block"
			ui.sync_from_project()
			ui.refresh_assets()
			ui.set_status("已吸取方块：" + block_name)


func _apply_building_tool() -> void:
	if current_layer != "buildings" or ground_mode:
		return
	if active_tool == "place":
		if not _cursor_valid:
			return
		var def: Dictionary = project.buildings.get(selected_building, {})
		if def.is_empty():
			return
		var added: Dictionary = project.scene.add_building({
			"asset": selected_building,
			"pos": _cursor_building_pos,
			"rotation": building_rotation,
		}, project.buildings)
		building_renderer.refresh()
		var uid := int(added.get("uid", -1))
		_set_selected_building(uid)
		var overlap: Dictionary = project.scene.overlapping_buildings({
			"asset": selected_building,
			"pos": _cursor_building_pos,
			"rotation": building_rotation,
		}, project.buildings, uid, 512)
		_overlap_cells = overlap["cells"]
		_refresh_overlap_overlay()
		_mark_scene_changed()
		if int(overlap["total_cells"]) > 0:
			ui.set_status("建筑已放置；与已有建筑重叠 %d 格（红色提示框，不阻止放置，不会写入工程）。" % int(overlap["total_cells"]))
		else:
			ui.set_status("已放置建筑：" + selected_building)
	elif active_tool == "erase":
		if _hover_building_uid < 0:
			return
		if project.scene.remove_building_uid(_hover_building_uid):
			building_renderer.refresh()
			_refresh_overlap_overlay()
			if selected_object_type == "building" and selected_object_uid == _hover_building_uid:
				_clear_selection()
			_hover_building_uid = -1
			_mark_scene_changed()
			ui.set_status("已删除建筑实例。")
	elif active_tool == "select":
		if _hover_building_uid >= 0:
			_set_selected_building(_hover_building_uid)
			ui.set_status("已选中建筑实例，可用右侧按钮或 R 旋转。")


func _apply_area_tool() -> void:
	if current_layer != "areas" or ground_mode:
		return
	if active_tool == "place":
		if not _cursor_valid:
			return
		var def: Dictionary = project.areas.get(selected_area, {})
		if def.is_empty():
			return
		var size := _vec3_from_array(def.get("size", [1, 1, 1]))
		var added: Dictionary = project.scene.add_area({
			"asset": selected_area,
			"pos": _cursor_area_pos,
			"size": size,
			"rotation": 0,
		})
		area_renderer.refresh()
		_set_selected_area(int(added.get("uid", -1)))
		_mark_scene_changed()
		ui.set_status("已放置 Area3D 区域（未来可挂接逻辑）。")
	elif active_tool == "erase":
		if _hover_area_uid >= 0:
			if project.scene.remove_area_uid(_hover_area_uid):
				area_renderer.refresh()
				if selected_object_type == "area" and selected_object_uid == _hover_area_uid:
					_clear_selection()
				_hover_area_uid = -1
				_mark_scene_changed()
				ui.set_status("已删除区域。")
	elif active_tool == "select":
		if _hover_area_uid >= 0:
			_set_selected_area(_hover_area_uid)
			ui.set_status("已选中区域。")


func _apply_ground_tool() -> void:
	if not ground_mode or not _cursor_valid:
		return
	var key := _cursor_ground_cell if active_tool == "ground_paint" else _cursor_ground_corner
	if key == _last_ground_key:
		return
	_last_ground_key = key
	match active_tool:
		"raise":
			project.scene.sculpt_ground(_cursor_ground_corner.x, _cursor_ground_corner.y, float(brush_size) + 0.5, sculpt_strength)
		"lower":
			project.scene.sculpt_ground(_cursor_ground_corner.x, _cursor_ground_corner.y, float(brush_size) + 0.5, -sculpt_strength)
		"smooth":
			project.scene.smooth_ground_area(_cursor_ground_corner.x, _cursor_ground_corner.y, maxi(1, brush_size), 0.45)
		"ground_paint":
			project.scene.paint_ground_material(_cursor_ground_cell.x, _cursor_ground_cell.y, brush_size, selected_material)
		_:
			return
	ground_renderer.refresh()
	_mark_scene_changed()
	_cursor_ground_height = ground_renderer.get_height_at(float(_cursor_ground_cell.x) + 0.5, float(_cursor_ground_cell.y) + 0.5)


func _begin_edit() -> void:
	if not _stroke_snapshot.is_empty():
		return
	_stroke_snapshot = project.scene.to_dict()
	_stroke_changed = false


func _end_edit() -> void:
	if _stroke_snapshot.is_empty():
		return
	if _stroke_changed:
		undo_stack.append(_stroke_snapshot)
		if undo_stack.size() > 32:
			undo_stack.remove_at(0)
		redo_stack.clear()
	_stroke_snapshot = {}
	_stroke_changed = false
	_last_edit_cell = Vector3i(999999, 999999, 999999)
	_last_ground_key = Vector2i(999999, 999999)
	if ui != null:
		ui.sync_from_project()


func _mark_scene_changed() -> void:
	dirty = true
	_stroke_changed = true
	if ui != null:
		ui.update_dirty(true)


# ---------------------------------------------------------------------------
# 撤销 / 重做
# ---------------------------------------------------------------------------

func undo() -> void:
	if undo_stack.is_empty():
		return
	var current: Dictionary = project.scene.to_dict()
	var previous: Dictionary = undo_stack.pop_back()
	redo_stack.append(current)
	_restore_scene_dict(previous)
	_mark_dirty_only()


func redo() -> void:
	if redo_stack.is_empty():
		return
	var current: Dictionary = project.scene.to_dict()
	var next: Dictionary = redo_stack.pop_back()
	undo_stack.append(current)
	_restore_scene_dict(next)
	_mark_dirty_only()


func _restore_scene_dict(data: Dictionary) -> void:
	var new_scene = SceneData.new()
	if not new_scene.from_dict(data):
		return
	project.scene = new_scene
	_clear_selection()
	_map_scene_defaults()
	_rebind_scene_renderers()
	_rebuild_grid()
	_clear_preview()
	if ui != null:
		ui.sync_from_project()


func _mark_dirty_only() -> void:
	dirty = true
	if ui != null:
		ui.update_dirty(true)
		ui.sync_from_project()


# ---------------------------------------------------------------------------
# 选中对象
# ---------------------------------------------------------------------------

func _set_selected_building(uid: int) -> void:
	selected_object_type = "building"
	selected_object_uid = uid
	if building_renderer != null:
		building_renderer.set_selected(uid)
	if area_renderer != null:
		area_renderer.set_selected(-1)
	if ui != null:
		ui.refresh_selection_info()


func _set_selected_area(uid: int) -> void:
	selected_object_type = "area"
	selected_object_uid = uid
	if area_renderer != null:
		area_renderer.set_selected(uid)
	if building_renderer != null:
		building_renderer.set_selected(-1)
	if ui != null:
		ui.refresh_selection_info()


func _clear_selection() -> void:
	selected_object_type = ""
	selected_object_uid = -1
	if building_renderer != null:
		building_renderer.set_selected(-1)
	if area_renderer != null:
		area_renderer.set_selected(-1)
	if ui != null:
		ui.refresh_selection_info()


func get_selection_info() -> Dictionary:
	if selected_object_uid < 0:
		return {}
	if selected_object_type == "building":
		var building: Dictionary = project.scene.get_building_by_uid(selected_object_uid)
		if building.is_empty():
			return {}
		var def: Dictionary = project.buildings.get(String(building.get("asset", "")), {})
		var size: Vector3i = project.scene.building_size_for(building, project.buildings)
		return {
			"text": "建筑实例 · %s\n素材 %s · 尺寸 %d×%d×%d · 旋转 %d°\n基础血量 %d" % [
				String(def.get("display_name", building.get("asset", ""))),
				String(building.get("asset", "")),
				size.x, size.y, size.z, int(building.get("rotation", 0)),
				int(def.get("max_health", 0)),
			],
			"can_rotate": true,
		}
	elif selected_object_type == "area":
		var area: Dictionary = project.scene.get_area_by_uid(selected_object_uid)
		if area.is_empty():
			return {}
		var def: Dictionary = project.areas.get(String(area.get("asset", "")), {})
		var area_size: Vector3i = area.get("size", Vector3i.ONE)
		return {
			"text": "区域实例 · %s\n素材 %s · 类型 %s\n尺寸 %d×%d×%d（Area3D）" % [
				String(def.get("display_name", area.get("asset", ""))),
				String(area.get("asset", "")), String(def.get("area_type", "")),
				area_size.x, area_size.y, area_size.z,
			],
			"can_rotate": false,
		}
	return {}


func delete_selected_object() -> void:
	if selected_object_uid < 0:
		return
	_begin_edit()
	var removed := false
	if selected_object_type == "building":
		removed = project.scene.remove_building_uid(selected_object_uid)
		if removed:
			building_renderer.refresh()
	elif selected_object_type == "area":
		removed = project.scene.remove_area_uid(selected_object_uid)
		if removed:
			area_renderer.refresh()
	if removed:
		_refresh_overlap_overlay()
		_mark_scene_changed()
		_clear_selection()
		_end_edit()
		ui.set_status("已删除选中对象。")
	else:
		_stroke_snapshot = {}
		_stroke_changed = false


func rotate_selected_object() -> void:
	if selected_object_type != "building" or selected_object_uid < 0:
		return
	var building: Dictionary = project.scene.get_building_by_uid(selected_object_uid)
	if building.is_empty():
		return
	_begin_edit()
	building["rotation"] = posmod(int(building.get("rotation", 0)) + 90, 360)
	building_renderer.refresh()
	building_renderer.set_selected(selected_object_uid)
	_refresh_overlap_overlay()
	_mark_scene_changed()
	_end_edit()
	ui.refresh_selection_info()
	ui.set_status("建筑已旋转 90°。")


# ---------------------------------------------------------------------------
# 场景 / 工程操作
# ---------------------------------------------------------------------------

func _ensure_selection_defaults() -> void:
	selected_block = "grass" if project.blocks.has("grass") else _first_key(project.blocks, "grass")
	selected_building = "house_small" if project.buildings.has("house_small") else _first_key(project.buildings, "house_small")
	selected_area = "area_trigger" if project.areas.has("area_trigger") else _first_key(project.areas, "area_trigger")
	selected_material = "mat_grass" if project.materials.has("mat_grass") else _first_key(project.materials, "")
	selected_model = "cube_full" if project.models.has("cube_full") else _first_key(project.models, "")
	selected_texture = _first_key(project.textures, "")
	active_asset_kind = "block"
	current_layer = "blocks"
	active_tool = "paint"
	ground_mode = false
	current_y = clampi(current_y, 0, maxi(0, project.scene.size.y - 1))
	_layer_visibility = {"blocks": true, "buildings": true, "areas": false, "ground": true}


func _first_key(dictionary: Dictionary, fallback: String = "") -> String:
	if dictionary.is_empty():
		return fallback
	var keys: Array = dictionary.keys()
	keys.sort()
	return String(keys[0])


func _ensure_selection_valid() -> void:
	if selected_block == "" or not project.blocks.has(selected_block):
		selected_block = _first_key(project.blocks, "grass")
	if selected_building == "" or not project.buildings.has(selected_building):
		selected_building = _first_key(project.buildings, "house_small")
	if selected_area == "" or not project.areas.has(selected_area):
		selected_area = _first_key(project.areas, "area_trigger")
	if selected_material == "" or not project.materials.has(selected_material):
		selected_material = "mat_grass" if project.materials.has("mat_grass") else _first_key(project.materials, "")
	if selected_model == "" or not project.models.has(selected_model):
		selected_model = "cube_full" if project.models.has("cube_full") else _first_key(project.models, "")
	if selected_texture == "" or not project.textures.has(selected_texture):
		selected_texture = _first_key(project.textures, "")


func set_layer(layer: String) -> void:
	if not ["blocks", "buildings", "areas"].has(layer):
		return
	ground_mode = false
	current_layer = layer
	match layer:
		"buildings":
			active_tool = "place"
		"areas":
			active_tool = "place"
		_:
			active_tool = "paint"
	_layer_visibility[layer] = true
	_apply_layer_visibility()
	_clear_selection()
	_update_targets(_last_mouse)
	if ui != null:
		ui.sync_from_project()


func set_ground_mode(value: bool) -> void:
	ground_mode = value
	if value:
		active_tool = "raise"
		_layer_visibility["ground"] = true
		_apply_layer_visibility()
	_clear_selection()
	_update_targets(_last_mouse)
	if ui != null:
		ui.sync_from_project()


func set_tool(tool: String) -> void:
	var valid: Array = []
	if ground_mode:
		valid = ["raise", "lower", "smooth", "ground_paint"]
	else:
		match current_layer:
			"buildings", "areas":
				valid = ["place", "erase", "select"]
			_:
				valid = ["paint", "erase", "pick"]
	if not valid.has(tool):
		return
	active_tool = tool
	_clear_preview()
	_update_targets(_last_mouse)
	if ui != null:
		ui.sync_from_project()


func set_active_asset(kind: String, id: String) -> void:
	if id == "":
		return
	match kind:
		"block":
			selected_block = id
			if not ground_mode:
				current_layer = "blocks"
				active_tool = "paint" if active_tool not in ["paint", "erase", "pick"] else active_tool
				_layer_visibility["blocks"] = true
		"building":
			selected_building = id
			if not ground_mode:
				current_layer = "buildings"
				active_tool = "place" if active_tool not in ["place", "erase", "select"] else active_tool
				_layer_visibility["buildings"] = true
		"area":
			selected_area = id
			if not ground_mode:
				current_layer = "areas"
				active_tool = "place" if active_tool not in ["place", "erase", "select"] else active_tool
				_layer_visibility["areas"] = true
		"material":
			selected_material = id
		"model":
			selected_model = id
		"texture":
			selected_texture = id
	active_asset_kind = kind
	_apply_layer_visibility()
	_update_ground_material_label()
	_update_targets(_last_mouse)
	if ui != null:
		ui.sync_from_project()


func get_active_asset(kind: String) -> String:
	match kind:
		"block":
			return selected_block
		"building":
			return selected_building
		"area":
			return selected_area
		"material":
			return selected_material
		"model":
			return selected_model
		"texture":
			return selected_texture
	return ""


func set_current_y(value: int) -> void:
	current_y = clampi(value, 0, maxi(0, project.scene.size.y - 1))
	_rebuild_grid()
	_update_targets(_last_mouse)
	if ui != null:
		ui.set_y_value(current_y)


func set_building_rotation(value: int) -> void:
	building_rotation = posmod(value, 360)
	if posmod(building_rotation, 90) != 0:
		building_rotation = 0
	_update_targets(_last_mouse)
	if ui != null:
		ui.set_rotation_value(building_rotation)


func set_brush_size(value: int) -> void:
	brush_size = clampi(value, 0, 12)
	_update_targets(_last_mouse)


func set_sculpt_strength(value: float) -> void:
	sculpt_strength = clampf(value, 0.05, 3.0)


func set_height_range(value: float) -> void:
	height_range = clampf(value, 0.5, 16.0)


func set_render_distance(value: float) -> void:
	render_distance = clampf(value, 24.0, 320.0)
	if block_renderer != null:
		block_renderer.render_distance = render_distance
	if building_renderer != null:
		building_renderer.render_distance = render_distance + 40.0
	_update_targets(_last_mouse)


func set_grid_visible(value: bool) -> void:
	grid_visible = value
	if _grid_node != null:
		_grid_node.visible = value


func set_show_overlaps(value: bool) -> void:
	show_overlaps = value
	if building_renderer != null:
		building_renderer.set_show_overlaps(value)
		_refresh_overlap_overlay()


func set_show_labels(value: bool) -> void:
	show_labels = value
	if building_renderer != null:
		building_renderer.set_show_labels(value)
	if area_renderer != null:
		area_renderer.set_show_labels(value)


func set_ground_enabled(value: bool) -> void:
	if project.scene.ground.enabled == value:
		return
	_begin_edit()
	project.scene.ground.enabled = value
	ground_renderer.refresh()
	_mark_scene_changed()
	_end_edit()
	if not value:
		_clear_preview()
	_update_targets(_last_mouse)


func set_layer_visible(layer: String, value: bool) -> void:
	if not _layer_visibility.has(layer):
		return
	_layer_visibility[layer] = value
	_apply_layer_visibility()
	if ui != null:
		ui.sync_from_project()


func _apply_layer_visibility() -> void:
	if block_renderer != null:
		block_renderer.set_layer_visible(bool(_layer_visibility["blocks"]))
	if building_renderer != null:
		building_renderer.set_layer_visible(bool(_layer_visibility["buildings"]))
		if _layer_visibility["buildings"]:
			_refresh_overlap_overlay()
	if area_renderer != null:
		area_renderer.set_layer_visible(bool(_layer_visibility["areas"]))
	if ground_renderer != null:
		ground_renderer.set_layer_visible(bool(_layer_visibility["ground"]))


func get_layer_visible(layer: String) -> bool:
	return bool(_layer_visibility.get(layer, true))


func apply_dimensions(new_size: Vector3i) -> Dictionary:
	new_size.x = clampi(new_size.x, SceneData.MIN_DIM, SceneData.MAX_DIM)
	new_size.y = clampi(new_size.y, SceneData.MIN_DIM, SceneData.MAX_DIM)
	new_size.z = clampi(new_size.z, SceneData.MIN_DIM, SceneData.MAX_DIM)
	_begin_edit()
	var removed: Dictionary = project.scene.resize(new_size, _default_ground_material(), project.buildings)
	_map_scene_defaults()
	_clear_selection()
	_rebuild_grid()
	_rebind_scene_renderers()
	_clear_preview()
	_mark_scene_changed()
	_end_edit()
	if ui != null:
		ui.sync_from_project()
	return {"ok": true, "removed": removed, "size": new_size}


func generate_city(width: int, depth: int, seed: int, scene_height: int) -> Dictionary:
	width = clampi(width, 10, 96)
	depth = clampi(depth, 10, 96)
	scene_height = clampi(scene_height, 8, 64)
	var data := CityImporter.generate_preview(width, depth, seed)
	_begin_edit()
	var result: Dictionary = CityImporter.apply(project, data, scene_height)
	if not result.get("ok", false):
		_stroke_snapshot = {}
		_stroke_changed = false
		return result
	project.project_name = "演示城市 %d×%d" % [width, depth]
	project.scene_name = "main"
	current_y = 0
	building_rotation = 0
	_ensure_selection_defaults()
	active_asset_kind = "block"
	_rebuild_grid()
	_rebind_scene_renderers()
	_clear_preview()
	_mark_scene_changed()
	_end_edit()
	camera.focus_map(project.scene.size)
	if ui != null:
		ui.sync_from_project()
		ui.refresh_assets()
	return result


func import_height_image(path: String, range: float) -> Dictionary:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return {"ok": false, "error": "无法读取图片：" + path}
	_begin_edit()
	project.scene.apply_height_image(image, range)
	ground_renderer.refresh()
	_mark_scene_changed()
	_end_edit()
	_update_targets(_last_mouse)
	return {"ok": true}


func export_height_image(path: String, range: float) -> Dictionary:
	var image: Image = project.scene.export_height_image(range)
	var error := image.save_png(path)
	if error != OK:
		return {"ok": false, "error": "保存 PNG 失败，错误码 %d" % error}
	return {"ok": true, "path": path}


func save_project(path: String, as_zip: bool, force: bool = false) -> Dictionary:
	var errors: Array = project.validate()
	if not errors.is_empty():
		return {"ok": false, "error": "工程存在无效引用：\n" + "\n".join(errors.slice(0, 8))}
	var result: Dictionary = project.save_to(path, as_zip, force)
	if result.get("ok", false):
		dirty = false
		_initial_sample_loaded = false
		if ui != null:
			ui.update_dirty(false)
			ui.sync_from_project()
		return result
	return result


func open_project(path: String) -> Dictionary:
	var result := MapProject.load_from(path)
	if not result.get("ok", false):
		return result
	project = result["project"]
	assets.bind_project(project)
	_initial_sample_loaded = false
	dirty = false
	undo_stack.clear()
	redo_stack.clear()
	_stroke_snapshot = {}
	_stroke_changed = false
	_clear_selection()
	_ensure_selection_defaults()
	camera.focus_map(project.scene.size)
	refresh_all_renderers()
	if ui != null:
		ui.sync_from_project()
		ui.refresh_assets()
	return {"ok": true}


func new_project() -> void:
	project = MapProject.new()
	assets.bind_project(project)
	_initial_sample_loaded = false
	dirty = false
	undo_stack.clear()
	redo_stack.clear()
	_stroke_snapshot = {}
	_stroke_changed = false
	_clear_selection()
	_ensure_selection_defaults()
	render_distance = 128.0
	camera.focus_map(project.scene.size)
	refresh_all_renderers()
	if ui != null:
		ui.sync_from_project()
		ui.refresh_assets()
		ui.set_status("已新建 16×16×16 空白工程。")


func on_assets_changed() -> void:
	if assets == null:
		return
	assets.refresh_definitions()
	_ensure_selection_valid()
	refresh_all_renderers()
	_mark_dirty_only()
	if ui != null:
		ui.refresh_assets()
		ui.sync_from_project()


func duplicate_asset(kind: String, id: String) -> Dictionary:
	var source_dict: Dictionary = _asset_dict(kind)
	if not source_dict.has(id):
		return {"ok": false, "error": "素材不存在"}
	var new_id: String = project.duplicate_asset_name(kind, id)
	var data: Dictionary = source_dict[id].duplicate(true)
	data["name"] = new_id
	source_dict[new_id] = data
	dirty = true
	assets.refresh_definitions()
	if ui != null:
		ui.update_dirty(true)
	return {"ok": true, "id": new_id}


func delete_asset(kind: String, id: String) -> Dictionary:
	var reason := asset_delete_block_reason(kind, id)
	if reason != "":
		return {"ok": false, "error": reason}
	var source_dict: Dictionary = _asset_dict(kind)
	if not source_dict.has(id):
		return {"ok": false, "error": "素材不存在"}
	source_dict.erase(id)
	if get_active_asset(kind) == id:
		var replacement := _first_key(source_dict, "")
		match kind:
			"block":
				selected_block = replacement
			"building":
				selected_building = replacement
			"area":
				selected_area = replacement
			"material":
				selected_material = replacement
			"model":
				selected_model = replacement
			"texture":
				selected_texture = replacement
	dirty = true
	assets.refresh_definitions()
	refresh_all_renderers()
	if ui != null:
		ui.refresh_assets()
		ui.sync_from_project()
		ui.update_dirty(true)
	return {"ok": true}


func asset_delete_block_reason(kind: String, id: String) -> String:
	match kind:
		"block":
			if project.is_block_used(id):
				return "方块仍被场景中的方块实例引用，无法删除。"
		"building":
			if project.is_building_used(id):
				return "建筑仍被场景中的建筑实例引用，无法删除。"
		"area":
			if project.is_area_used(id):
				return "区域仍被场景中的 Area3D 实例引用，无法删除。"
		"material":
			if project.is_material_used(id):
				return "材质仍被方块或建筑引用，无法删除。"
		"model":
			if project.is_model_used(id):
				return "模型仍被方块或建筑引用，无法删除。"
		"texture":
			if project.is_texture_used(id):
				return "贴图仍被材质引用，无法删除。"
	return ""


func _asset_dict(kind: String) -> Dictionary:
	match kind:
		"block":
			return project.blocks
		"building":
			return project.buildings
		"area":
			return project.areas
		"material":
			return project.materials
		"model":
			return project.models
		"texture":
			return project.textures
	return {}


func set_project_name(value: String) -> void:
	var name := value.strip_edges()
	if name == "":
		name = "未命名地图工程"
	if name == project.project_name:
		return
	project.project_name = name
	dirty = true
	if ui != null:
		ui.update_dirty(true)
		ui.sync_from_project()


func _default_ground_material() -> String:
	if project.materials.has("mat_grass"):
		return "mat_grass"
	return _first_key(project.materials, "")


func _update_ground_material_label() -> void:
	if ui != null:
		ui._update_ground_material_label()


func _focus_camera() -> void:
	var center := Vector3(float(project.scene.size.x) * 0.5, 0.0, float(project.scene.size.z) * 0.5)
	camera.focus_point(center, maxf(6.0, Vector3(project.scene.size).length() * 0.9))


func save_runtime_snapshot(path: String) -> Dictionary:
	var runtime := MapRuntime.new()
	runtime.name = "RuntimeSnapshot"
	runtime.visible = false
	add_child(runtime)
	runtime.load_project(project)
	var result: Dictionary = runtime.save_game(path)
	runtime.queue_free()
	return result


func inspect_runtime_snapshot(path: String) -> Dictionary:
	var runtime := MapRuntime.new()
	runtime.name = "RuntimeSnapshotInspect"
	runtime.visible = false
	add_child(runtime)
	runtime.load_project(project)
	var result: Dictionary = runtime.load_game(path)
	var counts := {
		"ok": result.get("ok", false),
		"error": result.get("error", ""),
		"blocks": runtime.scene.block_count() if result.get("ok", false) else 0,
		"buildings": runtime.scene.buildings.size() if result.get("ok", false) else 0,
	}
	runtime.queue_free()
	return counts


func _vec3_from_array(value: Variant) -> Vector3i:
	if value is Array and value.size() >= 3:
		return Vector3i(int(value[0]), int(value[1]), int(value[2]))
	if value is Vector3i:
		return value
	return Vector3i.ONE
