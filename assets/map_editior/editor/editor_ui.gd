extends Control
## 地图编辑器 UI。全部由代码构建，方便随编辑器版本调整布局。
## 3D 视图铺满窗口，UI 浮在左右和上下边缘。

const AssetEditorDialog = preload("res://assets/map_editior/editor/asset_editor_dialog.gd")

const COLOR_BG := Color("#0b1017")
const COLOR_PANEL := Color(0.055, 0.078, 0.108, 0.96)
const COLOR_PANEL_2 := Color(0.072, 0.102, 0.137, 0.98)
const COLOR_BORDER := Color("#2a394b")
const COLOR_GOLD := Color("#d8b36a")
const COLOR_ACCENT := Color("#5ca8ff")
const COLOR_TEXT := Color("#d4deeb")
const COLOR_MUTED := Color("#8c9aab")
const COLOR_DANGER := Color("#ff7d72")

const ASSET_KINDS := ["block", "building", "area", "material", "model", "texture"]
const ASSET_TAB_NAMES := {
	"block": "方块",
	"building": "建筑",
	"area": "区域",
	"material": "材质",
	"model": "模型",
	"texture": "贴图",
}

var main: Node

var _top_bar: PanelContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _bottom_bar: PanelContainer
var _theme: Theme
var _font: SystemFont
var _syncing := false

var _title_name: Label
var _dirty_label: Label
var _layer_buttons: Dictionary = {}
var _ground_mode_button: Button
var _undo_button: Button
var _redo_button: Button

var _asset_tabs: TabContainer
var _asset_lists: Dictionary = {}
var _asset_counts_label: Label
var _search_edit: LineEdit
var _asset_detail: Label
var _active_tab_kind: String = "block"

var _context_label: Label
var _tool_grid: GridContainer
var _tool_buttons: Dictionary = {}
var _tool_hint: Label
var _y_spin: SpinBox
var _rotation_option: OptionButton
var _brush_spin: SpinBox
var _strength_spin: SpinBox
var _height_range_spin: SpinBox
var _ground_material_label: Label

var _project_name_edit: LineEdit
var _size_x: SpinBox
var _size_y: SpinBox
var _size_z: SpinBox
var _ground_check: CheckBox
var _grid_check: CheckBox
var _overlap_check: CheckBox
var _labels_check: CheckBox
var _layer_checks: Dictionary = {}
var _render_distance_slider: HSlider
var _render_distance_label: Label

var _selection_label: Label
var _selection_delete_button: Button
var _selection_rotate_button: Button

var _status_label: Label
var _performance_label: Label

var _open_folder_dialog: FileDialog
var _open_zip_dialog: FileDialog
var _save_folder_dialog: FileDialog
var _save_zip_dialog: FileDialog
var _import_height_dialog: FileDialog
var _export_height_dialog: FileDialog
var _confirm_dialog: ConfirmationDialog
var _error_dialog: AcceptDialog
var _help_dialog: AcceptDialog
var _generator_dialog: ConfirmationDialog
var _generator_width: SpinBox
var _generator_depth: SpinBox
var _generator_height: SpinBox
var _generator_seed: SpinBox
var _asset_editor: ConfirmationDialog

var _pending_save_path: String = ""
var _pending_save_zip: bool = false
var _pending_delete_kind: String = ""
var _pending_delete_id: String = ""
var _pending_open_path: String = ""


func setup(p_main: Node) -> void:
	main = p_main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "Noto Sans CJK SC",
		"Noto Sans SC", "PingFang SC", "WenQuanYi Micro Hei", "Arial"
	])
	_theme = _build_theme()
	theme = _theme
	_build_top_bar()
	_build_left_panel()
	_build_right_panel()
	_build_bottom_bar()
	_build_dialogs()
	sync_from_project()
	refresh_assets()


# ---------------------------------------------------------------------------
# 主题与基础控件
# ---------------------------------------------------------------------------

func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font
	t.default_font_size = 13
	t.set_color("font_color", "Label", COLOR_TEXT)
	t.set_color("font_color", "Button", COLOR_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", COLOR_GOLD)
	t.set_color("font_color", "CheckBox", COLOR_TEXT)
	t.set_color("font_color", "CheckButton", COLOR_TEXT)
	t.set_color("font_color", "LineEdit", COLOR_TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(COLOR_MUTED, 0.75))
	t.set_color("font_color", "ItemList", COLOR_TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_color", "TabContainer", COLOR_MUTED)
	t.set_color("font_selected_color", "TabContainer", COLOR_GOLD)

	t.set_stylebox("panel", "PanelContainer", _style(COLOR_PANEL, COLOR_BORDER, 1, 7, 10))
	t.set_stylebox("panel", "Panel", _style(COLOR_PANEL, COLOR_BORDER, 1, 7, 10))
	t.set_stylebox("panel", "ItemList", _style(Color("#0d151f"), COLOR_BORDER, 1, 4, 4))
	t.set_stylebox("selected", "ItemList", _style(Color("#234a71"), Color("#3d76aa"), 1, 3, 4))
	t.set_stylebox("selected_focus", "ItemList", _style(Color("#2c5a88"), Color("#5ca8ff"), 1, 3, 4))
	t.set_stylebox("cursor", "ItemList", _style(Color(0, 0, 0, 0), COLOR_ACCENT, 1, 3, 2))
	t.set_stylebox("panel", "TabContainer", _style(COLOR_PANEL_2, COLOR_BORDER, 1, 5, 5))
	t.set_stylebox("tab_selected", "TabContainer", _style(Color("#1b2b3d"), COLOR_GOLD, 1, 4, 6))
	t.set_stylebox("tab_unselected", "TabContainer", _style(Color("#111a25"), COLOR_BORDER, 1, 4, 6))
	t.set_stylebox("tab_hovered", "TabContainer", _style(Color("#1a2838"), COLOR_ACCENT, 1, 4, 6))
	t.set_stylebox("normal", "Button", _style(Color("#16212e"), COLOR_BORDER, 1, 4, 7))
	t.set_stylebox("hover", "Button", _style(Color("#203247"), Color("#3b5c7d"), 1, 4, 7))
	t.set_stylebox("pressed", "Button", _style(Color("#28476b"), COLOR_ACCENT, 1, 4, 7))
	t.set_stylebox("disabled", "Button", _style(Color("#101821"), Color("#1c2734"), 1, 4, 7))
	t.set_stylebox("focus", "Button", _style(Color(0, 0, 0, 0), Color(COLOR_ACCENT, 0.7), 1, 4, 7))
	t.set_stylebox("normal", "LineEdit", _style(Color("#0d151e"), COLOR_BORDER, 1, 4, 6))
	t.set_stylebox("focus", "LineEdit", _style(Color("#101b27"), COLOR_ACCENT, 1, 4, 6))
	t.set_stylebox("read_only", "LineEdit", _style(Color("#0b1219"), Color("#1c2734"), 1, 4, 6))
	t.set_stylebox("panel", "PopupMenu", _style(Color("#101923"), Color("#394b60"), 1, 5, 6))
	t.set_stylebox("panel", "TooltipPanel", _style(Color("#0d151f"), COLOR_GOLD, 1, 4, 6))
	t.set_color("font_color", "TooltipLabel", COLOR_TEXT)
	t.set_color("font_color", "PopupMenu", COLOR_TEXT)
	t.set_color("font_hover_color", "PopupMenu", COLOR_GOLD)
	t.set_stylebox("panel", "AcceptDialog", _style(COLOR_PANEL_2, COLOR_BORDER, 1, 7, 12))
	t.set_stylebox("panel", "ConfirmationDialog", _style(COLOR_PANEL_2, COLOR_BORDER, 1, 7, 12))
	t.set_color("font_color", "AcceptDialog", COLOR_TEXT)
	return t


func _style(bg: Color, border: Color, border_width: int, radius: int, padding: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_width
	s.border_width_top = border_width
	s.border_width_right = border_width
	s.border_width_bottom = border_width
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = padding
	s.content_margin_right = padding
	s.content_margin_top = maxi(4, padding - 3)
	s.content_margin_bottom = maxi(4, padding - 3)
	return s


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", COLOR_GOLD)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _muted(text: String, size: int = 11) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", COLOR_MUTED)
	return label


func _field_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 118
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", COLOR_MUTED)
	return label


func _separator() -> HSeparator:
	var sep := HSeparator.new()
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_BORDER
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	sep.add_theme_stylebox_override("separator", style)
	return sep


func _spacer(horizontal: bool = true) -> Control:
	var spacer := Control.new()
	if horizontal:
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _button(text: String, callback: Callable, tooltip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(callback)
	return button


func _menu_button(text: String, items: Array) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = text
	menu.add_theme_font_size_override("font_size", 12)
	menu.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		menu.get_popup().add_item(String(items[i]), i + 1)
	return menu


# ---------------------------------------------------------------------------
# 顶部工具栏
# ---------------------------------------------------------------------------

func _build_top_bar() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.anchor_left = 0.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = 0.0
	_top_bar.offset_right = 0.0
	_top_bar.offset_top = 0.0
	_top_bar.offset_bottom = 58.0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := _style(Color(0.035, 0.052, 0.073, 0.98), Color("#223244"), 1, 0, 9)
	style.border_width_top = 0
	style.border_width_left = 0
	style.border_width_right = 0
	style.border_width_bottom = 2
	style.border_color = Color(COLOR_GOLD, 0.55)
	_top_bar.add_theme_stylebox_override("panel", style)
	add_child(_top_bar)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_top_bar.add_child(box)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", -2)
	brand.custom_minimum_size.x = 180
	var title := Label.new()
	title.text = "RUINFALL"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", COLOR_GOLD)
	brand.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "VOXEL MAP EDITOR"
	subtitle.add_theme_font_size_override("font_size", 9)
	subtitle.add_theme_color_override("font_color", COLOR_MUTED)
	brand.add_child(subtitle)
	box.add_child(brand)
	var divider := VSeparator.new()
	box.add_child(divider)
	box.add_child(_button("新建", _on_new_pressed, "新建空白工程 (Ctrl+N)"))
	var open_menu := _menu_button("打开", ["工程文件夹...", "工程压缩包..."])
	open_menu.get_popup().id_pressed.connect(_on_open_menu)
	box.add_child(open_menu)
	box.add_child(_button("保存", _on_save_pressed, "保存到当前工程路径 (Ctrl+S)"))
	var save_as := _menu_button("另存为", ["工程文件夹...", "压缩为单文件 (.zip)..."])
	save_as.get_popup().id_pressed.connect(_on_save_as_menu)
	box.add_child(save_as)
	box.add_child(_button("生成城市", _on_generate_pressed, "调用地图生成器生成场景"))
	_undo_button = _button("↶", _on_undo_pressed, "撤销 (Ctrl+Z)")
	_redo_button = _button("↷", _on_redo_pressed, "重做 (Ctrl+Y)")
	_undo_button.custom_minimum_size.x = 34
	_redo_button.custom_minimum_size.x = 34
	box.add_child(_undo_button)
	box.add_child(_redo_button)
	box.add_child(_spacer())
	var layer_group := ButtonGroup.new()
	for item in [
		{"id": "blocks", "text": "方块层"},
		{"id": "buildings", "text": "建筑层"},
		{"id": "areas", "text": "区域层"},
	]:
		var button := Button.new()
		button.text = String(item["text"])
		button.toggle_mode = true
		button.button_group = layer_group
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_on_layer_button.bind(String(item["id"])))
		box.add_child(button)
		_layer_buttons[String(item["id"])] = button
	_ground_mode_button = Button.new()
	_ground_mode_button.text = "地面"
	_ground_mode_button.toggle_mode = true
	_ground_mode_button.focus_mode = Control.FOCUS_NONE
	_ground_mode_button.add_theme_font_size_override("font_size", 12)
	_ground_mode_button.toggled.connect(_on_ground_mode_toggled)
	box.add_child(_ground_mode_button)
	box.add_child(_spacer())
	_title_name = Label.new()
	_title_name.text = "未命名地图工程"
	_title_name.add_theme_font_size_override("font_size", 12)
	_title_name.add_theme_color_override("font_color", COLOR_MUTED)
	_title_name.custom_minimum_size.x = 190
	_title_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_title_name)
	_dirty_label = Label.new()
	_dirty_label.text = "● 未保存"
	_dirty_label.add_theme_font_size_override("font_size", 11)
	_dirty_label.add_theme_color_override("font_color", Color("#f0a65b"))
	_dirty_label.visible = false
	box.add_child(_dirty_label)
	box.add_child(_button("?", _on_help_pressed, "帮助与快捷键"))


# ---------------------------------------------------------------------------
# 左侧素材库
# ---------------------------------------------------------------------------

func _build_left_panel() -> void:
	_left_panel = PanelContainer.new()
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_top = 0.0
	_left_panel.anchor_bottom = 1.0
	_left_panel.offset_left = 12.0
	_left_panel.offset_right = 330.0
	_left_panel.offset_top = 70.0
	_left_panel.offset_bottom = -44.0
	_left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_left_panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 7)
	_left_panel.add_child(root)
	var header := HBoxContainer.new()
	header.add_child(_section("素材库"))
	header.add_child(_spacer())
	_asset_counts_label = Label.new()
	_asset_counts_label.text = ""
	_asset_counts_label.custom_minimum_size.x = 178
	_asset_counts_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_asset_counts_label.add_theme_font_size_override("font_size", 10)
	_asset_counts_label.add_theme_color_override("font_color", COLOR_MUTED)
	header.add_child(_asset_counts_label)
	root.add_child(header)
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "搜索当前分类..."
	_search_edit.clear_button_enabled = true
	_search_edit.text_changed.connect(_on_search_changed)
	root.add_child(_search_edit)
	_asset_tabs = TabContainer.new()
	_asset_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_asset_tabs.tab_changed.connect(_on_tab_changed)
	root.add_child(_asset_tabs)
	for kind in ASSET_KINDS:
		var page := VBoxContainer.new()
		page.name = String(ASSET_TAB_NAMES[kind])
		page.add_theme_constant_override("separation", 4)
		var list := ItemList.new()
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.allow_reselect = true
		list.fixed_icon_size = Vector2i(18, 18)
		list.icon_mode = ItemList.ICON_MODE_LEFT
		list.item_selected.connect(_on_asset_selected.bind(kind))
		list.item_activated.connect(_on_asset_activated.bind(kind))
		page.add_child(list)
		_asset_lists[kind] = list
		_asset_tabs.add_child(page)
		_asset_tabs.set_tab_title(_asset_tabs.get_tab_count() - 1, String(ASSET_TAB_NAMES[kind]))
	_asset_detail = _muted("选择一个素材查看详情。", 11)
	root.add_child(_asset_detail)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	actions.add_child(_button("+ 新建", _on_new_asset_pressed, "新建当前分类素材"))
	actions.add_child(_button("编辑", _on_edit_asset_pressed, "编辑选中素材"))
	actions.add_child(_button("复制", _on_duplicate_asset_pressed, "复制选中素材"))
	actions.add_child(_button("删除", _on_delete_asset_pressed, "删除选中素材"))
	root.add_child(actions)


# ---------------------------------------------------------------------------
# 右侧检查器
# ---------------------------------------------------------------------------

func _build_right_panel() -> void:
	_right_panel = PanelContainer.new()
	_right_panel.anchor_left = 1.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_bottom = 1.0
	_right_panel.offset_left = -444.0
	_right_panel.offset_right = -12.0
	_right_panel.offset_top = 70.0
	_right_panel.offset_bottom = -44.0
	_right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_right_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_right_panel.add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 7)
	scroll.add_child(root)

	_context_label = Label.new()
	_context_label.text = "方块层 · 画笔"
	_context_label.add_theme_font_size_override("font_size", 14)
	_context_label.add_theme_color_override("font_color", COLOR_ACCENT)
	root.add_child(_context_label)
	_tool_grid = GridContainer.new()
	_tool_grid.columns = 3
	_tool_grid.add_theme_constant_override("h_separation", 4)
	_tool_grid.add_theme_constant_override("v_separation", 4)
	root.add_child(_tool_grid)
	_tool_hint = _muted("", 11)
	root.add_child(_tool_hint)
	root.add_child(_separator())

	var tool_form := GridContainer.new()
	tool_form.columns = 2
	tool_form.add_theme_constant_override("h_separation", 8)
	tool_form.add_theme_constant_override("v_separation", 5)
	root.add_child(tool_form)
	tool_form.add_child(_field_label("当前层 Y"))
	_y_spin = SpinBox.new()
	_y_spin.min_value = 0
	_y_spin.max_value = 15
	_y_spin.step = 1
	_y_spin.value_changed.connect(_on_y_changed)
	tool_form.add_child(_y_spin)
	tool_form.add_child(_field_label("建筑旋转"))
	_rotation_option = OptionButton.new()
	for angle in [0, 90, 180, 270]:
		_rotation_option.add_item("%d°" % angle)
	_rotation_option.item_selected.connect(_on_rotation_changed)
	tool_form.add_child(_rotation_option)
	tool_form.add_child(_field_label("地面笔刷半径"))
	_brush_spin = SpinBox.new()
	_brush_spin.min_value = 0
	_brush_spin.max_value = 12
	_brush_spin.value = 2
	_brush_spin.value_changed.connect(_on_brush_changed)
	tool_form.add_child(_brush_spin)
	tool_form.add_child(_field_label("起伏强度"))
	_strength_spin = SpinBox.new()
	_strength_spin.min_value = 0.05
	_strength_spin.max_value = 3.0
	_strength_spin.step = 0.05
	_strength_spin.value = 0.35
	_strength_spin.value_changed.connect(_on_strength_changed)
	tool_form.add_child(_strength_spin)
	tool_form.add_child(_field_label("灰度高度范围"))
	_height_range_spin = SpinBox.new()
	_height_range_spin.min_value = 0.5
	_height_range_spin.max_value = 16.0
	_height_range_spin.step = 0.5
	_height_range_spin.value = 4.0
	_height_range_spin.value_changed.connect(_on_height_range_changed)
	tool_form.add_child(_height_range_spin)
	_ground_material_label = _muted("地面材质：mat_grass", 11)
	root.add_child(_ground_material_label)
	root.add_child(_separator())

	root.add_child(_section("场景与尺寸"))
	var name_box := GridContainer.new()
	name_box.columns = 2
	name_box.add_theme_constant_override("h_separation", 6)
	root.add_child(name_box)
	name_box.add_child(_field_label("工程名称"))
	_project_name_edit = LineEdit.new()
	_project_name_edit.placeholder_text = "工程名称"
	_project_name_edit.custom_minimum_size.x = 220
	_project_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_project_name_edit.text_submitted.connect(_on_project_name_submitted)
	_project_name_edit.focus_exited.connect(func() -> void:
		if _project_name_edit != null and _project_name_edit.text.strip_edges() != "":
			main.set_project_name(_project_name_edit.text)
	)
	name_box.add_child(_project_name_edit)
	var size_box := GridContainer.new()
	size_box.columns = 2
	size_box.add_theme_constant_override("h_separation", 6)
	size_box.add_theme_constant_override("v_separation", 4)
	root.add_child(size_box)
	size_box.add_child(_field_label("长度 X / 高 Y / 宽 Z"))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 3)
	_size_x = _size_spin(16)
	_size_y = _size_spin(16)
	_size_z = _size_spin(16)
	for spin in [_size_x, _size_y, _size_z]:
		spin.custom_minimum_size.x = 62
		sizes.add_child(spin)
	size_box.add_child(sizes)
	var apply_size := _button("应用尺寸", _on_apply_size_pressed, "裁剪/扩展场景；超出范围的内容会被移除")
	root.add_child(apply_size)
	root.add_child(_muted("基础最大边长 16 米，可在 1–128 之间调整。\n网格单位始终为 1 米。", 10))
	_ground_check = CheckBox.new()
	_ground_check.text = "启用地面（平滑高度场）"
	_ground_check.toggled.connect(_on_ground_enabled_toggled)
	root.add_child(_ground_check)
	var ground_actions := HBoxContainer.new()
	ground_actions.add_theme_constant_override("separation", 4)
	ground_actions.add_child(_button("导入灰度图", _on_import_height_pressed, "从灰度图生成平滑起伏"))
	ground_actions.add_child(_button("导出灰度图", _on_export_height_pressed, "把当前高度场导出为 PNG"))
	root.add_child(ground_actions)
	var view_grid := GridContainer.new()
	view_grid.columns = 2
	view_grid.add_theme_constant_override("h_separation", 4)
	root.add_child(view_grid)
	_grid_check = CheckBox.new()
	_grid_check.text = "显示网格"
	_grid_check.button_pressed = true
	_grid_check.toggled.connect(_on_view_option_toggled.bind("grid"))
	view_grid.add_child(_grid_check)
	_overlap_check = CheckBox.new()
	_overlap_check.text = "显示重叠提示"
	_overlap_check.button_pressed = true
	_overlap_check.toggled.connect(_on_view_option_toggled.bind("overlaps"))
	view_grid.add_child(_overlap_check)
	_labels_check = CheckBox.new()
	_labels_check.text = "显示地标标签"
	_labels_check.button_pressed = false
	_labels_check.toggled.connect(_on_view_option_toggled.bind("labels"))
	view_grid.add_child(_labels_check)
	var layer_box := GridContainer.new()
	layer_box.columns = 2
	root.add_child(layer_box)
	for item in [
		{"id": "blocks", "text": "方块层可见"},
		{"id": "buildings", "text": "建筑层可见"},
		{"id": "areas", "text": "区域层可见"},
		{"id": "ground", "text": "地面可见"},
	]:
		var check := CheckBox.new()
		check.text = String(item["text"])
		check.button_pressed = true
		check.toggled.connect(_on_layer_visible_toggled.bind(String(item["id"])))
		layer_box.add_child(check)
		_layer_checks[String(item["id"])] = check
	root.add_child(_separator())

	root.add_child(_section("选中对象"))
	_selection_label = _muted("没有选中对象。使用建筑/区域层的选择工具点击对象。", 11)
	root.add_child(_selection_label)
	var selection_actions := HBoxContainer.new()
	selection_actions.add_theme_constant_override("separation", 4)
	_selection_rotate_button = _button("旋转 90°", _on_rotate_selected_pressed, "旋转选中的建筑或区域")
	_selection_delete_button = _button("删除", _on_delete_selected_pressed, "删除选中的建筑或区域 (Delete)")
	selection_actions.add_child(_selection_rotate_button)
	selection_actions.add_child(_selection_delete_button)
	root.add_child(selection_actions)
	root.add_child(_separator())

	root.add_child(_section("性能 / 动态剔除"))
	_render_distance_label = _muted("渲染距离：128 米", 11)
	root.add_child(_render_distance_label)
	_render_distance_slider = HSlider.new()
	_render_distance_slider.min_value = 24
	_render_distance_slider.max_value = 320
	_render_distance_slider.step = 8
	_render_distance_slider.value = 128
	_render_distance_slider.value_changed.connect(_on_render_distance_changed)
	root.add_child(_render_distance_slider)
	root.add_child(_muted("方块按 8³ 分块合批；远离的块会释放渲染节点，靠近后自动重建。", 10))
	root.add_child(_separator())
	root.add_child(_section("工程格式"))
	root.add_child(_muted("保存为文件夹或单个 .zip。\n场景、方块集合、独立建筑文件、材质/模型/贴图\n均以可读 JSON 保存；场景只引用素材名称。", 10))
	var snapshot_actions := HBoxContainer.new()
	snapshot_actions.add_theme_constant_override("separation", 4)
	snapshot_actions.add_child(_button("保存运行时快照…", _on_save_runtime_snapshot, "按游戏内存档格式保存当前场景状态（独立于工程）"))
	snapshot_actions.add_child(_button("读取快照…", _on_load_runtime_snapshot, "读取游戏存档并应用到临时运行时，不修改工程"))
	root.add_child(snapshot_actions)
	root.add_child(_spacer(false))


# ---------------------------------------------------------------------------
# 底部状态栏
# ---------------------------------------------------------------------------

func _build_bottom_bar() -> void:
	_bottom_bar = PanelContainer.new()
	_bottom_bar.anchor_left = 0.0
	_bottom_bar.anchor_right = 1.0
	_bottom_bar.anchor_top = 1.0
	_bottom_bar.anchor_bottom = 1.0
	_bottom_bar.offset_left = 0.0
	_bottom_bar.offset_right = 0.0
	_bottom_bar.offset_top = -34.0
	_bottom_bar.offset_bottom = 0.0
	_bottom_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := _style(Color(0.035, 0.052, 0.073, 0.98), Color("#223244"), 1, 0, 6)
	style.border_width_left = 0
	style.border_width_right = 0
	style.border_width_bottom = 0
	_bottom_bar.add_theme_stylebox_override("panel", style)
	add_child(_bottom_bar)
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_bottom_bar.add_child(box)
	_status_label = Label.new()
	_status_label.text = "就绪"
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", COLOR_MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_status_label)
	_performance_label = Label.new()
	_performance_label.text = "FPS 0 · 载入块 0 · 方块 0 · 建筑 0 · 区域 0"
	_performance_label.add_theme_font_size_override("font_size", 10)
	_performance_label.add_theme_color_override("font_color", Color("#748397"))
	box.add_child(_performance_label)


# ---------------------------------------------------------------------------
# 对话框
# ---------------------------------------------------------------------------

func _build_dialogs() -> void:
	_open_folder_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "打开工程文件夹")
	_open_folder_dialog.dir_selected.connect(_on_open_folder_selected)
	_open_zip_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "打开工程压缩包")
	_open_zip_dialog.filters = PackedStringArray(["*.zip ; 地图工程压缩包"])
	_open_zip_dialog.file_selected.connect(_on_open_zip_selected)
	_save_folder_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_DIR, "保存为工程文件夹")
	_save_folder_dialog.dir_selected.connect(_on_save_folder_selected)
	_save_zip_dialog = _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "压缩为单个工程文件")
	_save_zip_dialog.filters = PackedStringArray(["*.zip ; 地图工程压缩包"])
	_save_zip_dialog.file_selected.connect(_on_save_zip_selected)
	_import_height_dialog = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "导入灰度高度图")
	_import_height_dialog.filters = PackedStringArray(["*.png ; PNG 灰度图", "*.jpg,*.jpeg ; 图片"])
	_import_height_dialog.file_selected.connect(_on_import_height_selected)
	_export_height_dialog = _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "导出灰度高度图")
	_export_height_dialog.filters = PackedStringArray(["*.png ; PNG 灰度图"])
	_export_height_dialog.file_selected.connect(_on_export_height_selected)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.title = "确认"
	_confirm_dialog.ok_button_text = "确认"
	_confirm_dialog.cancel_button_text = "取消"
	_confirm_dialog.confirmed.connect(_on_confirm_accepted)
	_confirm_dialog.theme = _theme
	_confirm_dialog.dialog_autowrap = true
	add_child(_confirm_dialog)

	_error_dialog = AcceptDialog.new()
	_error_dialog.title = "提示"
	_error_dialog.ok_button_text = "知道了"
	_error_dialog.theme = _theme
	_error_dialog.dialog_autowrap = true
	add_child(_error_dialog)

	_help_dialog = AcceptDialog.new()
	_help_dialog.title = "Ruinfall 地图编辑器 · 帮助"
	_help_dialog.ok_button_text = "开始编辑"
	_help_dialog.theme = _theme
	_help_dialog.dialog_autowrap = true
	_help_dialog.dialog_text = _help_text()
	_help_dialog.min_size = Vector2i(720, 540)
	add_child(_help_dialog)

	_generator_dialog = ConfirmationDialog.new()
	_generator_dialog.title = "从演示地图生成器生成场景"
	_generator_dialog.ok_button_text = "生成"
	_generator_dialog.cancel_button_text = "取消"
	_generator_dialog.theme = _theme
	_generator_dialog.confirmed.connect(_on_generate_confirmed)
	add_child(_generator_dialog)
	var generator_box := VBoxContainer.new()
	generator_box.add_theme_constant_override("separation", 7)
	_generator_dialog.add_child(generator_box)
	generator_box.add_child(_muted("调用 assets/map_generator/demo 的城市生成器。生成结果会替换当前场景，并自动创建所需建筑素材。", 11))
	var gen_grid := GridContainer.new()
	gen_grid.columns = 2
	gen_grid.add_theme_constant_override("h_separation", 10)
	gen_grid.add_theme_constant_override("v_separation", 6)
	generator_box.add_child(gen_grid)
	gen_grid.add_child(_muted("城市长度（X）", 12))
	_generator_width = _generator_spin(10, 96, 24)
	gen_grid.add_child(_generator_width)
	gen_grid.add_child(_muted("城市宽度（Z）", 12))
	_generator_depth = _generator_spin(10, 96, 32)
	gen_grid.add_child(_generator_depth)
	gen_grid.add_child(_muted("场景高度（Y，米）", 12))
	_generator_height = _generator_spin(8, 64, 16)
	gen_grid.add_child(_generator_height)
	gen_grid.add_child(_muted("随机种子（0 = 随机）", 12))
	_generator_seed = _generator_spin(0, 2147483647, 0)
	gen_grid.add_child(_generator_seed)

	_asset_editor = AssetEditorDialog.new()
	_asset_editor.theme = _theme
	add_child(_asset_editor)


func _file_dialog(mode: FileDialog.FileMode, title_text: String) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.title = title_text
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = false
	dialog.min_size = Vector2i(900, 600)
	dialog.current_dir = _default_project_dir()
	dialog.theme = _theme
	add_child(dialog)
	return dialog


func _size_spin(value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = 1
	spin.max_value = 128
	spin.step = 1
	spin.value = value
	return spin


func _generator_spin(minimum: int, maximum: int, value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 1
	spin.value = value
	return spin


func _help_text() -> String:
	return """Ruinfall 3D 体素地图编辑器

视图：右键旋转 · 中键平移 · 滚轮缩放 · F 聚焦
      W/A/S/D 平移 · Shift 加速

方块层：左键画笔，右键旋转视角、中键平移。
        方块面点击放在相邻格；地面点击放在当前 Y。
        橡皮移除，吸取读取方块素材。
建筑层：左键放置，R 旋转。允许重叠；红色提示框可关闭，
        且不会写入场景文件。选择工具可点击建筑。
区域层：放置真正的 Area3D；选择工具可选中、删除。
地面：  G 切换地面编辑；抬高/降低/平滑/刷材质。
       左侧“材质”页选择地面笔刷材质。

↑/↓ 或 PgUp/PgDn：当前层 Y
Ctrl+Z / Ctrl+Y：撤销 / 重做
Ctrl+S / Ctrl+Shift+S：保存 / 另存为文件夹
Ctrl+O / Ctrl+N：打开工程文件夹 / 新建
Delete：删除选中的建筑或区域

工程可保存为文件夹或 .zip。场景、方块集合、独立建筑文件，
以及材质/模型/贴图资源都是可读 JSON；场景仅用素材名称引用。
“保存运行时快照”使用独立的 .sav.json 游戏存档格式，与工程分离。"""


# ---------------------------------------------------------------------------
# 同步与刷新
# ---------------------------------------------------------------------------

func sync_from_project() -> void:
	if main == null or main.project == null:
		return
	_syncing = true
	var project = main.project
	_title_name.text = String(project.project_name)
	_title_name.tooltip_text = project.source_path
	_project_name_edit.text = String(project.project_name)
	_size_x.value = project.scene.size.x
	_size_y.value = project.scene.size.y
	_size_z.value = project.scene.size.z
	_y_spin.max_value = maxi(1, project.scene.size.y - 1)
	_y_spin.value = clampi(main.current_y, 0, int(_y_spin.max_value))
	_ground_check.button_pressed = project.scene.ground.enabled
	_rotation_option.select(_angle_to_index(main.building_rotation))
	_brush_spin.value = main.brush_size
	_strength_spin.value = main.sculpt_strength
	_height_range_spin.value = main.height_range
	_render_distance_slider.value = main.render_distance
	_update_render_distance_label(main.render_distance)
	for layer in _layer_checks.keys():
		var check: CheckBox = _layer_checks[layer]
		check.button_pressed = main.get_layer_visible(layer)
	_grid_check.button_pressed = main.grid_visible
	_overlap_check.button_pressed = main.show_overlaps
	_labels_check.button_pressed = main.show_labels
	_ground_mode_button.set_pressed_no_signal(main.ground_mode)
	for layer in _layer_buttons.keys():
		var button: Button = _layer_buttons[layer]
		button.set_pressed_no_signal(not main.ground_mode and layer == main.current_layer)
	_update_asset_counts()
	_update_ground_material_label()
	_refresh_context()
	_update_selection_ui()
	_update_dirty_ui()
	_undo_button.disabled = main.undo_stack.is_empty()
	_redo_button.disabled = main.redo_stack.is_empty()
	_syncing = false


func refresh_assets() -> void:
	if main == null or main.project == null:
		return
	for kind in ASSET_KINDS:
		_rebuild_asset_list(kind)
	_update_asset_counts()
	var selected_kind := _active_tab_kind
	var list: ItemList = _asset_lists[selected_kind]
	var selected_id: String = main.get_active_asset(selected_kind)
	_select_item_by_id(list, selected_id)
	_update_asset_detail(selected_kind, selected_id)


func _rebuild_asset_list(kind: String) -> void:
	var list: ItemList = _asset_lists.get(kind)
	if list == null:
		return
	list.clear()
	var query := _search_edit.text.strip_edges().to_lower()
	var items := _asset_items(kind)
	for item in items:
		var id := String(item["id"])
		var text := String(item["text"])
		if query != "" and not text.to_lower().contains(query) and not id.to_lower().contains(query):
			continue
		var index := list.add_item(text, item.get("icon"))
		list.set_item_metadata(index, id)
		if id == main.get_active_asset(kind):
			list.select(index)


func _asset_items(kind: String) -> Array:
	var result: Array = []
	var project = main.project
	match kind:
		"block":
			for id in project.blocks.keys():
				var def: Dictionary = project.blocks[id]
				result.append({
					"id": id,
					"text": "%s  ·  %s" % [String(def.get("display_name", id)), id],
					"icon": _asset_icon(_material_color(String(def.get("material", "")))),
				})
		"building":
			for id in project.buildings.keys():
				var def: Dictionary = project.buildings[id]
				var size: Array = def.get("size", [1, 1, 1])
				result.append({
					"id": id,
					"text": "%s  %d×%d×%d  ·  %s" % [
						String(def.get("display_name", id)),
						int(size[0]), int(size[1]), int(size[2]), id
					],
					"icon": _asset_icon(_material_color(String(def.get("material", "")))),
				})
		"area":
			for id in project.areas.keys():
				var def: Dictionary = project.areas[id]
				result.append({
					"id": id,
					"text": "%s  ·  %s" % [String(def.get("display_name", id)), id],
					"icon": _asset_icon(Color(String(def.get("color", "#7aa2ff")))),
				})
		"material":
			for id in project.materials.keys():
				var def: Dictionary = project.materials[id]
				var color := Color(String(def.get("albedo", "#ffffff")))
				var suffix := ""
				var texture_name := String(def.get("texture", ""))
				if texture_name != "":
					suffix = "  ◈ " + texture_name
				result.append({
					"id": id,
					"text": id + suffix,
					"icon": _asset_icon(color),
				})
		"model":
			for id in project.models.keys():
				var def: Dictionary = project.models[id]
				var size: Array = def.get("size", [1, 1, 1])
				result.append({
					"id": id,
					"text": "%s  %s×%s×%s" % [id, str(size[0]), str(size[1]), str(size[2])],
					"icon": _asset_icon(Color("#7f8fa3")),
				})
		"texture":
			for id in project.textures.keys():
				var def: Dictionary = project.textures[id]
				result.append({
					"id": id,
					"text": "%s  ·  %s" % [id, String(def.get("generator", "solid"))],
					"icon": _asset_icon(Color(String(def.get("color_a", "#ffffff")))),
				})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["id"]) < String(b["id"]))
	return result


func _asset_icon(color: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 14:
			var c := color
			if x < 2 or y < 2 or x > 11 or y > 11:
				c = color.darkened(0.35)
			image.set_pixel(x, y, c)
	return ImageTexture.create_from_image(image)


func _material_color(material_name: String) -> Color:
	if main == null or main.project == null:
		return Color(0.7, 0.7, 0.7)
	var def: Dictionary = main.project.materials.get(material_name, {})
	var texture_name := String(def.get("texture", ""))
	if texture_name != "" and main.project.textures.has(texture_name):
		var tex: Dictionary = main.project.textures[texture_name]
		return Color(String(tex.get("color_a", "#b0b0b0")))
	return Color(String(def.get("albedo", "#b0b0b0")))


func _update_asset_counts() -> void:
	if main == null or main.project == null:
		return
	var counts: Dictionary = main.project.asset_count()
	_asset_counts_label.text = "方块 %d · 建筑 %d · 区域 %d" % [
		int(counts["blocks"]), int(counts["buildings"]), int(counts["areas"])
	]


func _update_asset_detail(kind: String, id: String) -> void:
	if id == "":
		_asset_detail.text = "选择一个素材查看详情。"
		return
	var project = main.project
	match kind:
		"block":
			var def: Dictionary = project.blocks.get(id, {})
			_asset_detail.text = "方块 · %s\n材质 %s · 模型 %s\n碰撞 %s · 基础血量 %d" % [
				id, String(def.get("material", "")), String(def.get("model", "")),
				"开" if bool(def.get("collision", true)) else "关",
				int(def.get("max_health", 0)),
			]
		"building":
			var def: Dictionary = project.buildings.get(id, {})
			var size: Array = def.get("size", [1, 1, 1])
			_asset_detail.text = "建筑 · %s\n尺寸 %d×%d×%d · 血量 %d\n材质 %s · 模型 %s" % [
				id, int(size[0]), int(size[1]), int(size[2]), int(def.get("max_health", 0)),
				String(def.get("material", "")), String(def.get("model", "")),
			]
		"area":
			var def: Dictionary = project.areas.get(id, {})
			var size: Array = def.get("size", [1, 1, 1])
			_asset_detail.text = "区域 · %s\n类型 %s · 尺寸 %d×%d×%d" % [
				id, String(def.get("area_type", "")), int(size[0]), int(size[1]), int(size[2])
			]
		"material":
			var def: Dictionary = project.materials.get(id, {})
			_asset_detail.text = "材质 · %s\n颜色 %s · 粗糙度 %.2f · 金属度 %.2f\n贴图 %s" % [
				id, String(def.get("albedo", "")), float(def.get("roughness", 0)), float(def.get("metallic", 0)),
				String(def.get("texture", "（无）")),
			]
		"model":
			var def: Dictionary = project.models.get(id, {})
			_asset_detail.text = "模型 · %s\n类型 %s · 立方体占位\n尺寸 %s" % [
				id, String(def.get("mesh", "cube")), str(def.get("size", [1, 1, 1]))
			]
		"texture":
			var def: Dictionary = project.textures.get(id, {})
			_asset_detail.text = "贴图 · %s\n生成器 %s · %d×%d\nA %s / B %s" % [
				id, String(def.get("generator", "solid")),
				int(def.get("width", 128)), int(def.get("height", 128)),
				String(def.get("color_a", "")), String(def.get("color_b", "")),
			]


func _update_ground_material_label() -> void:
	var material_name := String(main.selected_material)
	_ground_material_label.text = "地面材质：%s（在左侧“材质”页切换）" % material_name


func _refresh_context() -> void:
	var layer_names := {"blocks": "方块层", "buildings": "建筑层", "areas": "区域层"}
	_context_label.text = ("地面编辑" if main.ground_mode else String(layer_names.get(main.current_layer, "编辑"))) + " · " + _tool_display_name(main.active_tool)
	for child in _tool_grid.get_children():
		# 该函数可能由工具按钮的 pressed 信号触发；不能在信号发射期间 free()
		# 发送者，否则 Godot 会报 “Attempted to free a locked object”。
		_tool_grid.remove_child(child)
		child.queue_free()
	_tool_buttons.clear()
	var tools := _tools_for_context()
	for item in tools:
		var id := String(item["id"])
		var button := Button.new()
		button.text = String(item["text"])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.button_pressed = id == main.active_tool
		button.pressed.connect(_on_tool_pressed.bind(id))
		button.custom_minimum_size.y = 28
		_tool_grid.add_child(button)
		_tool_buttons[id] = button
	_tool_hint.text = _tool_hint_text()
	_ground_material_label.visible = main.ground_mode
	_ground_mode_button.set_pressed_no_signal(main.ground_mode)
	for layer in _layer_buttons.keys():
		_layer_buttons[layer].set_pressed_no_signal(not main.ground_mode and layer == main.current_layer)


func _tools_for_context() -> Array:
	if main.ground_mode:
		return [
			{"id": "raise", "text": "抬高"},
			{"id": "lower", "text": "降低"},
			{"id": "smooth", "text": "平滑"},
			{"id": "ground_paint", "text": "刷材质"},
		]
	match main.current_layer:
		"buildings":
			return [
				{"id": "place", "text": "放置"},
				{"id": "erase", "text": "擦除"},
				{"id": "select", "text": "选择"},
			]
		"areas":
			return [
				{"id": "place", "text": "放置"},
				{"id": "erase", "text": "擦除"},
				{"id": "select", "text": "选择"},
			]
		_:
			return [
				{"id": "paint", "text": "画笔"},
				{"id": "erase", "text": "橡皮"},
				{"id": "pick", "text": "吸取"},
			]


func _tool_display_name(id: String) -> String:
	var names := {
		"paint": "画笔", "erase": "橡皮", "pick": "吸取",
		"place": "放置", "select": "选择",
		"raise": "抬高", "lower": "降低", "smooth": "平滑", "ground_paint": "刷材质",
	}
	return String(names.get(id, id))


func _tool_hint_text() -> String:
	if main.ground_mode:
		return "左键在地面上拖动笔刷。\n抬高/降低修改高度场，平滑让坡度更柔和，\n刷材质把当前材质涂到格子上。"
	match main.current_layer:
		"blocks":
			return "左键点击方块的面会在相邻格放置；\n点击地面会放在当前 Y 层。\n橡皮点击移除，吸取读取方块素材。"
		"buildings":
			return "左键放置当前建筑素材；重叠不阻止放置，\n重叠格会显示红色提示框。\n选择工具可点击建筑。"
		_:
			return "左键放置 Area3D 区域体积；区域之间可以重叠。\n选择工具点击区域进行旋转或删除。"
	return ""


func _update_selection_ui() -> void:
	var info: Dictionary = main.get_selection_info()
	if info.is_empty():
		_selection_label.text = "没有选中对象。使用建筑/区域层的选择工具点击对象。"
		_selection_delete_button.disabled = true
		_selection_rotate_button.disabled = true
		return
	_selection_label.text = String(info.get("text", ""))
	_selection_delete_button.disabled = false
	_selection_rotate_button.disabled = not bool(info.get("can_rotate", false))


func update_dirty(dirty: bool) -> void:
	_dirty_label.visible = dirty
	_update_dirty_ui()


func _update_dirty_ui() -> void:
	if main == null:
		return
	_dirty_label.visible = main.dirty
	var window := get_window()
	if window != null:
		var prefix := "● " if main.dirty else ""
		window.title = prefix + "Ruinfall 地图编辑器 — " + String(main.project.project_name)


func set_status(text: String, is_error: bool = false) -> void:
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", COLOR_DANGER if is_error else COLOR_MUTED)


func set_performance(stats: Dictionary) -> void:
	_performance_label.text = "FPS %d · 载入块 %d · 方块 %d · 建筑 %d/%d · 区域 %d · 三角面 %d" % [
		int(stats.get("fps", 0)),
		int(stats.get("loaded_chunks", 0)),
		int(stats.get("block_instances", 0)),
		int(stats.get("visible_buildings", 0)),
		int(stats.get("buildings", 0)),
		int(stats.get("areas", 0)),
		int(stats.get("ground_triangles", 0)),
	]


func set_rotation_value(angle: int) -> void:
	_rotation_option.select(_angle_to_index(angle))


func set_y_value(y: int) -> void:
	_y_spin.set_value_no_signal(y)


func _angle_to_index(angle: int) -> int:
	var values := [0, 90, 180, 270]
	var index := values.find(posmod(angle, 360))
	return index if index >= 0 else 0


func _update_render_distance_label(value: float) -> void:
	_render_distance_label.text = "渲染距离：%d 米" % int(value)


func _select_item_by_id(list: ItemList, id: String) -> void:
	for i in list.item_count:
		if String(list.get_item_metadata(i)) == id:
			list.select(i)
			return


func _selected_asset_id() -> String:
	var list: ItemList = _asset_lists.get(_active_tab_kind)
	if list == null:
		return ""
	var selected := list.get_selected_items()
	if selected.is_empty():
		return ""
	return String(list.get_item_metadata(selected[0]))


func _default_project_dir() -> String:
	var path := ProjectSettings.globalize_path("res://map_projects")
	DirAccess.make_dir_recursive_absolute(path)
	return path


# ---------------------------------------------------------------------------
# UI 事件
# ---------------------------------------------------------------------------

func _on_new_pressed() -> void:
	if main.dirty:
		_show_confirm("新建工程会丢弃当前未保存修改，继续吗？", "new_project")
	else:
		main.new_project()


func _on_open_menu(id: int) -> void:
	if id == 1:
		_open_folder_dialog.popup_centered_ratio(0.8)
	elif id == 2:
		_open_zip_dialog.popup_centered_ratio(0.8)


func _on_save_pressed() -> void:
	if main.project.source_path == "":
		_save_folder_dialog.popup_centered_ratio(0.8)
		return
	var result: Dictionary = main.save_project(main.project.source_path, main.project.source_kind == "zip")
	_handle_save_result(result)


func _on_save_as_menu(id: int) -> void:
	if id == 1:
		_save_folder_dialog.current_dir = _default_project_dir()
		_save_folder_dialog.popup_centered_ratio(0.8)
	elif id == 2:
		_save_zip_dialog.current_dir = _default_project_dir()
		_save_zip_dialog.current_file = _safe_file_name(main.project.project_name) + ".mapproj.zip"
		_save_zip_dialog.popup_centered_ratio(0.8)


func _on_open_folder_selected(path: String) -> void:
	_request_open(path)


func _on_open_zip_selected(path: String) -> void:
	_request_open(path)


func _request_open(path: String) -> void:
	if main.dirty:
		_pending_open_path = path
		_show_confirm("打开其他工程会丢弃当前未保存修改，继续吗？", "open_project")
		return
	_handle_open_result(main.open_project(path))


func _on_save_folder_selected(path: String) -> void:
	var result: Dictionary = main.save_project(path, false)
	if result.get("needs_force", false):
		_pending_save_path = path
		_pending_save_zip = false
		_show_confirm("目标文件夹非空且不是工程目录。仍要覆盖其中的同名工程结构吗？", "save_force")
		return
	_handle_save_result(result)


func _on_save_zip_selected(path: String) -> void:
	if not path.to_lower().ends_with(".zip"):
		path += ".zip"
	var result: Dictionary = main.save_project(path, true)
	_handle_save_result(result)


func _on_save_runtime_snapshot() -> void:
	var dialog := _file_dialog(FileDialog.FILE_MODE_SAVE_FILE, "保存游戏内存档快照")
	dialog.filters = PackedStringArray(["*.sav.json ; Ruinfall 游戏存档"])
	dialog.file_selected.connect(func(path: String) -> void:
		if not path.ends_with(".sav.json"):
			path += ".sav.json"
		var result: Dictionary = main.save_runtime_snapshot(path)
		if result.get("ok", false):
			set_status("已保存运行时快照：" + path)
		else:
			_show_error(String(result.get("error", "保存失败")))
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.8)


func _on_load_runtime_snapshot() -> void:
	var dialog := _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "读取游戏内存档快照")
	dialog.filters = PackedStringArray(["*.sav.json,*.json ; Ruinfall 游戏存档"])
	dialog.file_selected.connect(func(path: String) -> void:
		var result: Dictionary = main.inspect_runtime_snapshot(path)
		if result.get("ok", false):
			set_status("运行时快照读取成功：方块 %d · 建筑 %d（未修改工程）" % [int(result.get("blocks", 0)), int(result.get("buildings", 0))])
		else:
			_show_error(String(result.get("error", "读取失败")))
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered_ratio(0.8)


func _on_generate_pressed() -> void:
	_generator_seed.value = randi() % 999999
	_generator_dialog.popup_centered(Vector2i(480, 330))


func _on_generate_confirmed() -> void:
	_pending_generate = {
		"width": int(_generator_width.value),
		"depth": int(_generator_depth.value),
		"height": int(_generator_height.value),
		"seed": int(_generator_seed.value),
	}
	if main.dirty:
		_show_confirm("生成城市会替换当前场景（未保存修改将丢失），继续吗？", "generate")
		return
	_run_generate()


var _pending_generate: Dictionary = {}


func _run_generate() -> void:
	var args := _pending_generate
	_pending_generate = {}
	var result: Dictionary = main.generate_city(
		int(args.get("width", 24)),
		int(args.get("depth", 32)),
		int(args.get("seed", 0)),
		int(args.get("height", 16))
	)
	if result.get("ok", false):
		set_status("生成完成：%d 个建筑 · %d 个区域 · 种子 %d" % [
			int(result.get("buildings", 0)), int(result.get("areas", 0)), int(result.get("seed", 0))
		])
	else:
		_show_error(String(result.get("error", "生成失败")))


func _on_project_name_submitted(text: String) -> void:
	if _syncing:
		return
	main.set_project_name(text)
	_project_name_edit.release_focus()


func _on_apply_size_pressed() -> void:
	var new_size := Vector3i(int(_size_x.value), int(_size_y.value), int(_size_z.value))
	var result: Dictionary = main.apply_dimensions(new_size)
	if not result.get("ok", false):
		_show_error(String(result.get("error", "无法应用尺寸")))
		return
	var removed: Dictionary = result.get("removed", {})
	var removed_total := int(removed.get("blocks", 0)) + int(removed.get("buildings", 0)) + int(removed.get("areas", 0))
	if removed_total > 0:
		set_status("尺寸已应用；裁剪掉 %d 个方块、%d 个建筑、%d 个区域" % [
			int(removed.get("blocks", 0)), int(removed.get("buildings", 0)), int(removed.get("areas", 0))
		])
	else:
		set_status("场景尺寸已更新为 %s" % str(new_size))


func _on_import_height_pressed() -> void:
	_import_height_dialog.popup_centered_ratio(0.8)


func _on_export_height_pressed() -> void:
	_export_height_dialog.current_dir = _default_project_dir()
	_export_height_dialog.current_file = "heightmap.png"
	_export_height_dialog.popup_centered_ratio(0.8)


func _on_import_height_selected(path: String) -> void:
	var result: Dictionary = main.import_height_image(path, float(_height_range_spin.value))
	if result.get("ok", false):
		set_status("已从灰度图导入高度场：" + path)
	else:
		_show_error(String(result.get("error", "导入失败")))


func _on_export_height_selected(path: String) -> void:
	if not path.to_lower().ends_with(".png"):
		path += ".png"
	var result: Dictionary = main.export_height_image(path, float(_height_range_spin.value))
	if result.get("ok", false):
		set_status("高度场已导出为灰度图：" + path)
	else:
		_show_error(String(result.get("error", "导出失败")))


func _on_help_pressed() -> void:
	_help_dialog.popup_centered(Vector2i(760, 600))


func _on_undo_pressed() -> void:
	main.undo()
	sync_from_project()


func _on_redo_pressed() -> void:
	main.redo()
	sync_from_project()


func _on_layer_button(layer: String) -> void:
	if _syncing:
		return
	main.set_layer(layer)


func _on_ground_mode_toggled(value: bool) -> void:
	if _syncing:
		return
	main.set_ground_mode(value)


func _on_tab_changed(tab: int) -> void:
	if _asset_detail == null or _asset_lists.is_empty() or main == null:
		return
	_active_tab_kind = ASSET_KINDS[clampi(tab, 0, ASSET_KINDS.size() - 1)]
	var list: ItemList = _asset_lists[_active_tab_kind]
	var selected_id: String = main.get_active_asset(_active_tab_kind)
	_select_item_by_id(list, selected_id)
	_update_asset_detail(_active_tab_kind, selected_id)


func _on_search_changed(_text: String) -> void:
	refresh_assets()


func _on_asset_selected(index: int, kind: String) -> void:
	if _syncing:
		return
	var list: ItemList = _asset_lists[kind]
	var id := String(list.get_item_metadata(index))
	main.set_active_asset(kind, id)
	_update_asset_detail(kind, id)
	_update_ground_material_label()


func _on_asset_activated(index: int, kind: String) -> void:
	var list: ItemList = _asset_lists[kind]
	var id := String(list.get_item_metadata(index))
	_open_asset_editor(kind, id)


func _on_new_asset_pressed() -> void:
	_open_asset_editor(_active_tab_kind, "")


func _on_edit_asset_pressed() -> void:
	var id := _selected_asset_id()
	if id == "":
		set_status("请先选择一个素材", true)
		return
	_open_asset_editor(_active_tab_kind, id)


func _open_asset_editor(kind: String, id: String) -> void:
	_asset_editor.open_for(kind, id, main.project, _on_asset_saved)


func _on_asset_saved(kind: String, id: String, is_new: bool) -> void:
	main.set_active_asset(kind, id)
	main.on_assets_changed()
	refresh_assets()
	_active_tab_kind = kind
	_asset_tabs.current_tab = ASSET_KINDS.find(kind)
	_sync_context_only()
	set_status(("已创建" if is_new else "已更新") + "素材：" + id)


func _on_duplicate_asset_pressed() -> void:
	var id := _selected_asset_id()
	if id == "":
		set_status("请先选择一个素材", true)
		return
	var result: Dictionary = main.duplicate_asset(_active_tab_kind, id)
	if not result.get("ok", false):
		_show_error(String(result.get("error", "复制失败")))
		return
	refresh_assets()
	_open_asset_editor(_active_tab_kind, String(result["id"]))
	set_status("已复制为 " + String(result["id"]))


func _on_delete_asset_pressed() -> void:
	var id := _selected_asset_id()
	if id == "":
		set_status("请先选择一个素材", true)
		return
	var reason: String = main.asset_delete_block_reason(_active_tab_kind, id)
	if reason != "":
		_show_error(reason)
		return
	_pending_delete_kind = _active_tab_kind
	_pending_delete_id = id
	_show_confirm("确定删除%s「%s」吗？此操作不可撤销。" % [String(ASSET_TAB_NAMES[_active_tab_kind]), id], "delete_asset")


func _on_confirm_accepted() -> void:
	var action := _pending_action
	_pending_action = ""
	match action:
		"new_project":
			main.new_project()
		"save_force":
			var result: Dictionary = main.save_project(_pending_save_path, _pending_save_zip, true)
			_handle_save_result(result)
		"open_project":
			_handle_open_result(main.open_project(_pending_open_path))
		"delete_asset":
			var result: Dictionary = main.delete_asset(_pending_delete_kind, _pending_delete_id)
			if result.get("ok", false):
				set_status("已删除素材：" + _pending_delete_id)
				refresh_assets()
			else:
				_show_error(String(result.get("error", "删除失败")))
		"generate":
			_run_generate()
		"delete_object":
			main.delete_selected_object()


var _pending_action: String = ""


func _show_confirm(text: String, action: String) -> void:
	_pending_action = action
	_confirm_dialog.dialog_text = text
	_confirm_dialog.popup_centered(Vector2i(520, 180))


func _show_error(text: String) -> void:
	_error_dialog.dialog_text = text
	_error_dialog.popup_centered(Vector2i(620, 220))
	set_status(text, true)


func _handle_open_result(result: Dictionary) -> void:
	if not result.get("ok", false):
		_show_error(String(result.get("error", "打开失败")))
		return
	sync_from_project()
	refresh_assets()
	set_status("已打开工程：" + String(main.project.source_path))


func _handle_save_result(result: Dictionary) -> void:
	if result.get("ok", false):
		update_dirty(false)
		set_status("工程已保存：" + String(result.get("path", main.project.source_path)))
	else:
		_show_error(String(result.get("error", "保存失败")))


func _on_y_changed(value: float) -> void:
	if _syncing:
		return
	main.set_current_y(int(value))


func _on_rotation_changed(index: int) -> void:
	if _syncing:
		return
	var angles := [0, 90, 180, 270]
	main.set_building_rotation(int(angles[clampi(index, 0, 3)]))


func _on_brush_changed(value: float) -> void:
	if _syncing:
		return
	main.set_brush_size(int(value))


func _on_strength_changed(value: float) -> void:
	if _syncing:
		return
	main.set_sculpt_strength(value)


func _on_height_range_changed(value: float) -> void:
	if _syncing:
		return
	main.set_height_range(value)


func _on_ground_enabled_toggled(value: bool) -> void:
	if _syncing:
		return
	main.set_ground_enabled(value)


func _on_view_option_toggled(value: bool, option: String) -> void:
	if _syncing:
		return
	match option:
		"grid":
			main.set_grid_visible(value)
		"overlaps":
			main.set_show_overlaps(value)
		"labels":
			main.set_show_labels(value)


func _on_layer_visible_toggled(value: bool, layer: String) -> void:
	if _syncing:
		return
	main.set_layer_visible(layer, value)


func _on_tool_pressed(tool_id: String) -> void:
	main.set_tool(tool_id)


func _on_render_distance_changed(value: float) -> void:
	if _syncing:
		return
	main.set_render_distance(value)
	_update_render_distance_label(value)


func _on_delete_selected_pressed() -> void:
	_show_confirm("确定删除选中的对象吗？", "delete_object")


func _on_rotate_selected_pressed() -> void:
	main.rotate_selected_object()


func _sync_context_only() -> void:
	_refresh_context()
	_update_selection_ui()
	_update_dirty_ui()
	_undo_button.disabled = main.undo_stack.is_empty()
	_redo_button.disabled = main.redo_stack.is_empty()


func _safe_file_name(value: String) -> String:
	var result := ""
	for i in value.length():
		var c := value[i]
		if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" or c == "-":
			result += c
		elif c == " ":
			result += "_"
	if result == "":
		result = "map_project"
	return result


func request_new_project() -> void:
	_on_new_pressed()


func request_open_folder_dialog() -> void:
	_open_folder_dialog.popup_centered_ratio(0.8)


func request_save_folder_dialog() -> void:
	_save_folder_dialog.current_dir = _default_project_dir()
	_save_folder_dialog.popup_centered_ratio(0.8)


func refresh_selection_info() -> void:
	_update_selection_ui()


func is_mouse_over_ui(position: Vector2) -> bool:
	if _top_bar.get_global_rect().has_point(position):
		return true
	if _left_panel.get_global_rect().has_point(position):
		return true
	if _right_panel.get_global_rect().has_point(position):
		return true
	if _bottom_bar.get_global_rect().has_point(position):
		return true
	return false


func is_blocking_dialog_open() -> bool:
	for child in get_children():
		if child is Window and child.visible:
			return true
	return false
