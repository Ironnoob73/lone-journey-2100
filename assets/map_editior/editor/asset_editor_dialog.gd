extends ConfirmationDialog
## 通用素材编辑窗。方块、建筑、区域、材质、模型、贴图使用同一个对话框，
## 但字段不同；保存时按类型写回工程字典。

var project: RefCounted
var kind: String = "block"
var asset_id: String = ""
var is_new: bool = true
var on_saved: Callable

var _form_host: VBoxContainer
var _grid: GridContainer
var _error_label: Label
var _fields: Dictionary = {}
var _dialog_title: String = "编辑素材"


func _ready() -> void:
	title = "编辑素材"
	ok_button_text = "保存"
	cancel_button_text = "取消"
	min_size = Vector2i(620, 560)
	confirmed.connect(_on_confirmed)
	_build_shell()


func _build_shell() -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	var hint := Label.new()
	hint.text = "素材以可读 JSON 保存。名称会作为其他素材/场景的引用键，创建后不修改。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color("#9aa7b8"))
	hint.add_theme_font_size_override("font_size", 12)
	root.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_form_host = VBoxContainer.new()
	_form_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_form_host.add_theme_constant_override("separation", 10)
	scroll.add_child(_form_host)
	_error_label = Label.new()
	_error_label.add_theme_color_override("font_color", Color("#ff7d72"))
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.visible = false
	root.add_child(_error_label)


func open_for(p_kind: String, id: String, p_project: RefCounted, p_on_saved: Callable) -> void:
	kind = p_kind
	asset_id = id
	is_new = id == ""
	project = p_project
	on_saved = p_on_saved
	_rebuild_form()
	popup_centered(Vector2i(640, 620))


func _rebuild_form() -> void:
	for child in _form_host.get_children():
		child.free()
	_fields.clear()
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 8)
	_form_host.add_child(_grid)
	match kind:
		"block":
			_build_block_form()
		"building":
			_build_building_form()
		"area":
			_build_area_form()
		"material":
			_build_material_form()
		"model":
			_build_model_form()
		"texture":
			_build_texture_form()
	_rebuild_title()
	_error_label.visible = false


func _rebuild_title() -> void:
	var names := {
		"block": "方块",
		"building": "建筑",
		"area": "区域",
		"material": "材质",
		"model": "模型",
		"texture": "贴图",
	}
	title = ("新建 " if is_new else "编辑 ") + String(names.get(kind, "素材"))
	if not is_new:
		title += " · " + asset_id


func _build_common_id(prefix: String) -> void:
	var id_edit := LineEdit.new()
	id_edit.text = asset_id
	id_edit.placeholder_text = prefix + "_name"
	id_edit.editable = is_new
	id_edit.tooltip_text = "小写字母开头，可包含小写字母、数字、下划线"
	_add_row("素材名称 *", id_edit)
	_fields["name"] = id_edit


func _build_block_form() -> void:
	_build_common_id("block")
	var data: Dictionary = project.blocks.get(asset_id, {}) if not is_new else {}
	var display := _line_edit(String(data.get("display_name", "")))
	_add_row("显示名称", display)
	_fields["display_name"] = display
	var material := _option(_material_names(), String(data.get("material", "mat_concrete")))
	_add_row("材质 *", material)
	_fields["material"] = material
	var model := _option(_model_names(), String(data.get("model", "cube_full")))
	_add_row("模型 *", model)
	_fields["model"] = model
	var collision := CheckBox.new()
	collision.button_pressed = bool(data.get("collision", true))
	_add_row("启用碰撞体", collision)
	_fields["collision"] = collision
	var health := _spin(1, 100000, int(data.get("max_health", 100)))
	_add_row("基础血量", health)
	_fields["max_health"] = health
	var description := _line_edit(String(data.get("description", "")))
	_add_row("备注", description)
	_fields["description"] = description


func _build_building_form() -> void:
	_build_common_id("building")
	var data: Dictionary = project.buildings.get(asset_id, {}) if not is_new else {}
	var display := _line_edit(String(data.get("display_name", "")))
	_add_row("显示名称", display)
	_fields["display_name"] = display
	var size: Array = data.get("size", [2, 2, 2])
	var size_box := HBoxContainer.new()
	var sx := _spin(1, 64, int(size[0]) if size.size() > 0 else 2)
	var sy := _spin(1, 64, int(size[1]) if size.size() > 1 else 2)
	var sz := _spin(1, 64, int(size[2]) if size.size() > 2 else 2)
	for spin in [sx, sy, sz]:
		spin.custom_minimum_size.x = 68
		size_box.add_child(spin)
	_fields["size"] = [sx, sy, sz]
	_add_row("尺寸 X/Y/Z *", size_box)
	var material := _option(_material_names(), String(data.get("material", "mat_concrete")))
	_add_row("材质 *", material)
	_fields["material"] = material
	var model := _option(_model_names(), String(data.get("model", "cube_full")))
	_add_row("模型 *", model)
	_fields["model"] = model
	var collision := CheckBox.new()
	collision.button_pressed = bool(data.get("collision", true))
	_add_row("启用碰撞体", collision)
	_fields["collision"] = collision
	var health := _spin(1, 100000, int(data.get("max_health", 200)))
	_add_row("基础血量", health)
	_fields["max_health"] = health
	var poi := _line_edit(String(data.get("poi", "")))
	poi.placeholder_text = "hospital / fire / police / school / city_hall（可空）"
	_add_row("地标类型", poi)
	_fields["poi"] = poi
	var description := _line_edit(String(data.get("description", "")))
	_add_row("备注", description)
	_fields["description"] = description


func _build_area_form() -> void:
	_build_common_id("area")
	var data: Dictionary = project.areas.get(asset_id, {}) if not is_new else {}
	var display := _line_edit(String(data.get("display_name", "")))
	_add_row("显示名称", display)
	_fields["display_name"] = display
	var size: Array = data.get("size", [4, 4, 4])
	var size_box := HBoxContainer.new()
	var sx := _spin(1, 128, int(size[0]) if size.size() > 0 else 4)
	var sy := _spin(1, 128, int(size[1]) if size.size() > 1 else 4)
	var sz := _spin(1, 128, int(size[2]) if size.size() > 2 else 4)
	for spin in [sx, sy, sz]:
		spin.custom_minimum_size.x = 68
		size_box.add_child(spin)
	_fields["size"] = [sx, sy, sz]
	_add_row("尺寸 X/Y/Z *", size_box)
	var color := ColorPickerButton.new()
	color.color = Color(String(data.get("color", "#7aa2ff")))
	color.custom_minimum_size = Vector2(110, 30)
	_add_row("颜色", color)
	_fields["color"] = color
	var area_type := _option(["district", "water", "trigger", "generic"], String(data.get("area_type", "generic")))
	_add_row("区域类型", area_type)
	_fields["area_type"] = area_type
	var layer := _spin(0, 4294967295, int(data.get("collision_layer", 0)))
	_add_row("Area3D 层", layer)
	_fields["collision_layer"] = layer
	var mask := _spin(0, 4294967295, int(data.get("collision_mask", 0)))
	_add_row("Area3D 掩码", mask)
	_fields["collision_mask"] = mask
	var monitorable := CheckBox.new()
	monitorable.button_pressed = bool(data.get("monitorable", true))
	_add_row("可被监测", monitorable)
	_fields["monitorable"] = monitorable
	var description := _line_edit(String(data.get("description", "")))
	_add_row("备注", description)
	_fields["description"] = description


func _build_material_form() -> void:
	_build_common_id("mat")
	var data: Dictionary = project.materials.get(asset_id, {}) if not is_new else {}
	var albedo := ColorPickerButton.new()
	albedo.color = Color(String(data.get("albedo", "#ffffff")))
	albedo.custom_minimum_size = Vector2(110, 30)
	_add_row("颜色", albedo)
	_fields["albedo"] = albedo
	var roughness := _spin_float(0.0, 1.0, 0.01, float(data.get("roughness", 0.9)))
	_add_row("粗糙度", roughness)
	_fields["roughness"] = roughness
	var metallic := _spin_float(0.0, 1.0, 0.01, float(data.get("metallic", 0.0)))
	_add_row("金属度", metallic)
	_fields["metallic"] = metallic
	var texture := _option([""] + _texture_names(), String(data.get("texture", "")))
	_add_row("贴图", texture)
	_fields["texture"] = texture


func _build_model_form() -> void:
	_build_common_id("model")
	var data: Dictionary = project.models.get(asset_id, {}) if not is_new else {}
	var mesh_type := _option(["cube"], String(data.get("mesh", "cube")))
	_add_row("模型类型", mesh_type)
	_fields["mesh"] = mesh_type
	var size: Array = data.get("size", [1.0, 1.0, 1.0])
	var size_box := HBoxContainer.new()
	var sx := _spin_float(0.05, 16.0, 0.05, float(size[0]) if size.size() > 0 else 1.0)
	var sy := _spin_float(0.05, 16.0, 0.05, float(size[1]) if size.size() > 1 else 1.0)
	var sz := _spin_float(0.05, 16.0, 0.05, float(size[2]) if size.size() > 2 else 1.0)
	for spin in [sx, sy, sz]:
		spin.custom_minimum_size.x = 80
		size_box.add_child(spin)
	_fields["size"] = [sx, sy, sz]
	_add_row("模型尺寸 X/Y/Z", size_box)
	var offset: Array = data.get("offset", [0.0, 0.0, 0.0])
	var offset_box := HBoxContainer.new()
	var ox := _spin_float(-8.0, 8.0, 0.05, float(offset[0]) if offset.size() > 0 else 0.0)
	var oy := _spin_float(-8.0, 8.0, 0.05, float(offset[1]) if offset.size() > 1 else 0.0)
	var oz := _spin_float(-8.0, 8.0, 0.05, float(offset[2]) if offset.size() > 2 else 0.0)
	for spin in [ox, oy, oz]:
		spin.custom_minimum_size.x = 80
		offset_box.add_child(spin)
	_fields["offset"] = [ox, oy, oz]
	_add_row("偏移 X/Y/Z", offset_box)
	var description := _line_edit(String(data.get("description", "")))
	_add_row("备注", description)
	_fields["description"] = description
	var hint := Label.new()
	hint.text = "目前模型统一使用立方体占位；可调整尺寸做出半砖、柱子等体积。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#9aa7b8"))
	_form_host.add_child(hint)


func _build_texture_form() -> void:
	_build_common_id("tex")
	var data: Dictionary = project.textures.get(asset_id, {}) if not is_new else {}
	var generator := _option(["solid", "gradient", "noise"], String(data.get("generator", "solid")))
	_add_row("生成器", generator)
	_fields["generator"] = generator
	var color_a := ColorPickerButton.new()
	color_a.color = Color(String(data.get("color_a", "#ffffff")))
	color_a.custom_minimum_size = Vector2(110, 30)
	_add_row("颜色 A", color_a)
	_fields["color_a"] = color_a
	var color_b := ColorPickerButton.new()
	color_b.color = Color(String(data.get("color_b", String(data.get("color_a", "#ffffff")))))
	color_b.custom_minimum_size = Vector2(110, 30)
	_add_row("颜色 B", color_b)
	_fields["color_b"] = color_b
	var width := _spin(2, 2048, int(data.get("width", 128)))
	_add_row("宽度", width)
	_fields["width"] = width
	var height := _spin(2, 2048, int(data.get("height", 128)))
	_add_row("高度", height)
	_fields["height"] = height
	var fill := _option(["0 · 线性", "1 · 径向", "2 · 方形"], "0 · 线性")
	fill.select(int(data.get("fill", 1)))
	_add_row("渐变填充", fill)
	_fields["fill"] = fill
	var frequency := _spin_float(0.001, 2.0, 0.001, float(data.get("frequency", 0.1)))
	_add_row("噪声频率", frequency)
	_fields["frequency"] = frequency
	var noise_seed := _spin(0, 100000000, int(data.get("seed", 0)))
	_add_row("噪声种子", noise_seed)
	_fields["seed"] = noise_seed
	var description := _line_edit(String(data.get("description", "")))
	_add_row("备注", description)
	_fields["description"] = description
	var hint := Label.new()
	hint.text = "纯色 / GradientTexture2D / NoiseTexture2D 均为占位贴图定义，工程中只保存参数。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#9aa7b8"))
	_form_host.add_child(hint)


func _on_confirmed() -> void:
	var error := _validate()
	if error != "":
		_error_label.text = error
		_error_label.visible = true
		call_deferred("popup_centered", Vector2i(640, 620))
		return
	var new_id := _save_asset()
	if new_id == "":
		return
	if on_saved.is_valid():
		on_saved.call(kind, new_id, is_new)
	hide()


func _validate() -> String:
	var name_control: LineEdit = _fields.get("name")
	if name_control == null:
		return "缺少素材名称"
	var new_name := name_control.text.strip_edges()
	if new_name == "":
		return "素材名称不能为空"
	if is_new and not _valid_identifier(new_name):
		return "素材名称必须以小写字母开头，只能包含小写字母、数字、下划线"
	if is_new and _asset_dictionary_for_kind().has(new_name):
		return "该名称已存在"
	if kind in ["block", "building"]:
		if _material_names().is_empty() or _model_names().is_empty():
			return "至少需要一个材质和一个模型素材"
	return ""


func _save_asset() -> String:
	var target_dict := _asset_dictionary_for_kind()
	var new_id := String((_fields["name"] as LineEdit).text.strip_edges())
	if not is_new:
		new_id = asset_id
	var data: Dictionary = {}
	match kind:
		"block":
			data = {
				"name": new_id,
				"display_name": _text("display_name"),
				"material": _selected("material"),
				"model": _selected("model"),
				"collision": (_fields["collision"] as CheckBox).button_pressed,
				"max_health": int((_fields["max_health"] as SpinBox).value),
				"description": _text("description"),
			}
		"building":
			data = {
				"name": new_id,
				"display_name": _text("display_name"),
				"size": _size_from_fields(),
				"material": _selected("material"),
				"model": _selected("model"),
				"collision": (_fields["collision"] as CheckBox).button_pressed,
				"max_health": int((_fields["max_health"] as SpinBox).value),
				"poi": _text("poi"),
				"description": _text("description"),
				"script": "",
			}
		"area":
			data = {
				"name": new_id,
				"display_name": _text("display_name"),
				"size": _size_from_fields(),
				"color": (_fields["color"] as ColorPickerButton).color.to_html(false),
				"area_type": _selected("area_type"),
				"collision_layer": int((_fields["collision_layer"] as SpinBox).value),
				"collision_mask": int((_fields["collision_mask"] as SpinBox).value),
				"monitorable": (_fields["monitorable"] as CheckBox).button_pressed,
				"description": _text("description"),
			}
		"material":
			data = {
				"name": new_id,
				"albedo": (_fields["albedo"] as ColorPickerButton).color.to_html(false),
				"roughness": (_fields["roughness"] as SpinBox).value,
				"metallic": (_fields["metallic"] as SpinBox).value,
				"texture": _selected("texture"),
			}
		"model":
			data = {
				"name": new_id,
				"mesh": _selected("mesh"),
				"size": _float_size_from_fields("size"),
				"offset": _float_size_from_fields("offset"),
				"source": "",
				"description": _text("description"),
			}
		"texture":
			data = {
				"name": new_id,
				"generator": _selected("generator"),
				"color_a": (_fields["color_a"] as ColorPickerButton).color.to_html(false),
				"color_b": (_fields["color_b"] as ColorPickerButton).color.to_html(false),
				"width": int((_fields["width"] as SpinBox).value),
				"height": int((_fields["height"] as SpinBox).value),
				"fill": (_fields["fill"] as OptionButton).selected,
				"frequency": (_fields["frequency"] as SpinBox).value,
				"seed": int((_fields["seed"] as SpinBox).value),
				"description": _text("description"),
			}
	target_dict[new_id] = data
	return new_id


func _asset_dictionary_for_kind() -> Dictionary:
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


func _valid_identifier(value: String) -> bool:
	if value.length() == 0 or value.length() > 64:
		return false
	var first := value[0]
	if first < "a" or first > "z":
		return false
	for i in value.length():
		var c := value[i]
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_":
			continue
		return false
	return true


func _material_names() -> Array:
	var keys: Array = project.materials.keys()
	keys.sort()
	return keys


func _model_names() -> Array:
	var keys: Array = project.models.keys()
	keys.sort()
	return keys


func _texture_names() -> Array:
	var keys: Array = project.textures.keys()
	keys.sort()
	return keys


func _text(key: String) -> String:
	var control = _fields.get(key)
	if control is LineEdit:
		return control.text.strip_edges()
	return ""


func _selected(key: String) -> String:
	var control = _fields.get(key)
	if control is OptionButton:
		if control.selected < 0:
			return ""
		return control.get_item_text(control.selected).strip_edges()
	return ""


func _size_from_fields() -> Array:
	var boxes: Array = _fields.get("size", [])
	var result: Array = []
	for box in boxes:
		result.append(int((box as SpinBox).value))
	return result


func _float_size_from_fields(key: String) -> Array:
	var boxes: Array = _fields.get(key, [])
	var result: Array = []
	for box in boxes:
		result.append(snappedf(float((box as SpinBox).value), 0.001))
	return result


func _add_row(label_text: String, control: Control) -> void:
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 150
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("#c7d2df"))
	_grid.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_child(control)


func _line_edit(value: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	return edit


func _spin(minimum: int, maximum: int, value: int) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 1
	spin.value = value
	spin.allow_greater = false
	spin.allow_lesser = false
	return spin


func _spin_float(minimum: float, maximum: float, step: float, value: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.value = value
	return spin


func _option(items: Array, selected_value: String) -> OptionButton:
	var option := OptionButton.new()
	for item in items:
		option.add_item(String(item))
	var index := 0
	for i in items.size():
		if String(items[i]) == selected_value:
			index = i
			break
	if not items.is_empty():
		option.select(index)
	return option



