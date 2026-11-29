extends RefCounted
## 游戏内存档（与工程文件完全分离）。
##
## 存档记录“运行时状态”：方块的当前血量、被破坏/新建的方块、建筑的当前血量、
## 地面高度与材质修改等。它不包含素材定义，读取时必须配合原始地图工程。
## 这样玩家破坏/建造后的地图可以独立存档，而不会污染编辑器工程。

const FORMAT := "ruinfall.game_save"
const FORMAT_VERSION := 1


static func capture(runtime: Node) -> Dictionary:
	return {
		"format": FORMAT,
		"version": FORMAT_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false, true),
		"project_name": String(runtime.project.project_name) if runtime.project != null else "",
		"project_format_version": 1,
		"scene_size": {
			"x": runtime.scene.size.x,
			"y": runtime.scene.size.y,
			"z": runtime.scene.size.z,
		},
		"blocks": runtime.capture_blocks(),
		"buildings": runtime.capture_buildings(),
		"areas": runtime.scene.to_dict()["layers"]["areas"]["objects"],
		"ground": runtime.scene.to_dict()["ground"],
	}


static func save_file(path: String, runtime: Node) -> Dictionary:
	var data := capture(runtime)
	var absolute := path.replace("\\", "/")
	if absolute.begins_with("res://") or absolute.begins_with("user://"):
		absolute = ProjectSettings.globalize_path(absolute)
	var directory := absolute.get_base_dir()
	if directory != "":
		DirAccess.make_dir_recursive_absolute(directory)
	var file := FileAccess.open(absolute, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "无法写入存档：" + absolute}
	file.store_string(JSON.stringify(data, "  ", false, true))
	file.close()
	return {"ok": true, "path": absolute, "data": data}


static func load_file(path: String) -> Dictionary:
	var absolute := path.replace("\\", "/")
	if absolute.begins_with("res://") or absolute.begins_with("user://"):
		absolute = ProjectSettings.globalize_path(absolute)
	if not FileAccess.file_exists(absolute):
		return {"ok": false, "error": "存档不存在：" + absolute}
	var file := FileAccess.open(absolute, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "无法读取存档：" + absolute}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "error": "存档不是有效 JSON"}
	var data: Dictionary = parsed
	if String(data.get("format", "")) != FORMAT:
		return {"ok": false, "error": "不是 Ruinfall 游戏存档"}
	if int(data.get("version", 0)) > FORMAT_VERSION:
		return {"ok": false, "error": "存档版本高于当前运行时"}
	return {"ok": true, "path": absolute, "data": data}


static func apply(runtime: Node, data: Dictionary) -> Dictionary:
	if String(data.get("format", "")) != FORMAT:
		return {"ok": false, "error": "存档格式不匹配"}
	return runtime.restore_save_data(data)
