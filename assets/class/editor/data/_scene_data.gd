class_name SceneDataResource
extends Resource

## 场景文件（JSON）的格式标识与版本。
const FORMAT_NAME: String = "ruinfall.scene"
const FORMAT_VERSION: int = 1
const JSON_INDENT: String = "\t"

@export var scene_name: String = "Unnamed Scene"
@export var major_loader_version: int = 0
@export var minor_loader_version: float = 0.0

@export var multi_block_layer_data: Array[MultiBlockDataResource] = []
@export var single_block_layer_data: Array[SingleBlockDataResource] = []


static func new_scene() -> SceneDataResource:
	var scene: SceneDataResource = SceneDataResource.new()
	scene.scene_name = str("New Scene ", Time.get_datetime_string_from_system())
	return scene


## 场景 -> 可直接交给 JSON.stringify 的字典。
func to_dict() -> Dictionary:
	var blocks: Array = []
	for block: MultiBlockDataResource in multi_block_layer_data:
		if block != null:
			blocks.append(block.to_dict())
	var single_blocks: Array = []
	for block: SingleBlockDataResource in single_block_layer_data:
		if block != null:
			single_blocks.append(block.to_dict())
	return {
		"format": FORMAT_NAME,
		"format_version": FORMAT_VERSION,
		"scene_name": scene_name,
		"major_loader_version": major_loader_version,
		"minor_loader_version": minor_loader_version,
		"multi_block_layer_data": blocks,
		"single_block_layer_data": single_blocks,
	}


## 字典 -> 场景数据。格式不兼容或根节点无效时返回 null。
static func from_dict(source: Variant) -> SceneDataResource:
	if not source is Dictionary:
		push_error("SceneDataResource: 场景 JSON 的根节点必须是对象。")
		return null
	var source_dict: Dictionary = source
	var format: Variant = source_dict.get("format", FORMAT_NAME)
	if not format is String or format != FORMAT_NAME:
		push_error("SceneDataResource: 不是有效的场景文件（format=%s）。" % str(format))
		return null
	var version_value: Variant = source_dict.get("format_version", FORMAT_VERSION)
	if not ObjectDataResource._is_number(version_value):
		push_error("SceneDataResource: 场景文件缺少有效的 format_version。")
		return null
	var version := int(version_value)
	if version < 1 or version > FORMAT_VERSION:
		push_error("SceneDataResource: 不支持的场景文件版本 %d（当前支持 %d）。" % [version, FORMAT_VERSION])
		return null

	var scene := SceneDataResource.new()
	var name_value: Variant = source_dict.get("scene_name")
	if name_value is String:
		scene.scene_name = name_value
	var major_value: Variant = source_dict.get("major_loader_version")
	if ObjectDataResource._is_number(major_value):
		scene.major_loader_version = int(major_value)
	var minor_value: Variant = source_dict.get("minor_loader_version")
	if ObjectDataResource._is_number(minor_value):
		scene.minor_loader_version = float(minor_value)
	var blocks_value: Variant = source_dict.get("multi_block_layer_data", [])
	if blocks_value is Array:
		for entry: Variant in blocks_value:
			if not entry is Dictionary:
				push_warning("SceneDataResource: 已跳过无法识别的大型方块记录。")
				continue
			scene.multi_block_layer_data.append(MultiBlockDataResource.from_dict(entry))
	elif blocks_value != null:
		push_warning("SceneDataResource: multi_block_layer_data 不是数组，已忽略。")
	var single_blocks_value: Variant = source_dict.get("single_block_layer_data", [])
	if single_blocks_value is Array:
		for entry: Variant in single_blocks_value:
			if not entry is Dictionary:
				push_warning("SceneDataResource: 已跳过无法识别的独立方块记录。")
				continue
			scene.single_block_layer_data.append(SingleBlockDataResource.from_dict(entry))
	elif single_blocks_value != null:
		push_warning("SceneDataResource: single_block_layer_data 不是数组，已忽略。")
	return scene


## 将整个场景导出为单个 JSON 文件。成功返回 OK。
func save_to_file(path: String) -> Error:
	if path.is_empty():
		return ERR_INVALID_PARAMETER
	var base_dir := path.get_base_dir()
	if not base_dir.is_empty() and not DirAccess.dir_exists_absolute(base_dir):
		var dir_error := DirAccess.make_dir_recursive_absolute(base_dir)
		if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
			push_error("SceneDataResource: 无法创建场景目录 %s（%s）。" % [base_dir, error_string(dir_error)])
			return dir_error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		var open_error := FileAccess.get_open_error()
		push_error("SceneDataResource: 无法写入场景文件 %s（%s）。" % [path, error_string(open_error)])
		return open_error
	file.store_string(JSON.stringify(to_dict(), JSON_INDENT, false, true))
	file.close()
	return OK


## 从 JSON 文件读取场景数据。文件不存在、JSON 无效或格式不兼容时返回 null。
static func load_from_file(path: String) -> SceneDataResource:
	if path.is_empty() or not FileAccess.file_exists(path):
		push_error("SceneDataResource: 场景文件不存在：%s" % path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("SceneDataResource: 无法读取场景文件 %s（%s）。" % [path, error_string(FileAccess.get_open_error())])
		return null
	var source_text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var parse_error := json.parse(source_text)
	if parse_error != OK:
		push_error("SceneDataResource: 场景 JSON 解析失败（第 %d 行：%s）。" % [json.get_error_line(), json.get_error_message()])
		return null
	return from_dict(json.data)
