extends RefCounted
## 工程读写：支持目录与 ZIP 单文件。
##
## 文件内容全部是 UTF-8 文本（JSON/Markdown），所以未压缩时可直接阅读、diff 与
## 版本管理。压缩包内部保持同样的相对路径结构。

const META_FILE := "project.map.json"
const KNOWN_DIRECTORIES := ["assets", "resource", "scenes"]


static func read_project(path: String) -> Dictionary:
	var absolute := _absolute(path)
	if absolute == "":
		return {"ok": false, "error": "路径为空"}
	if DirAccess.dir_exists_absolute(absolute):
		return _read_folder(absolute)
	if FileAccess.file_exists(absolute):
		return _read_zip(absolute)
	return {"ok": false, "error": "路径不存在：" + absolute}


static func write_project(path: String, files: Dictionary, as_zip: bool, force: bool = false) -> Dictionary:
	var absolute := _absolute(path)
	if absolute == "":
		return {"ok": false, "error": "路径为空"}
	if as_zip:
		return _write_zip(absolute, files)
	return _write_folder(absolute, files, force)


static func is_project_folder(path: String) -> bool:
	var absolute := _absolute(path)
	return DirAccess.dir_exists_absolute(absolute) and FileAccess.file_exists(absolute.path_join(META_FILE))


static func make_dir_for_file(path: String) -> Error:
	var directory := path.get_base_dir()
	if directory == "":
		return OK
	return DirAccess.make_dir_recursive_absolute(directory)


static func _absolute(path: String) -> String:
	var value := path.strip_edges()
	if value == "":
		return ""
	value = value.replace("\\", "/")
	if value.begins_with("res://") or value.begins_with("user://"):
		return ProjectSettings.globalize_path(value).replace("\\", "/")
	if not value.is_absolute_path():
		return ProjectSettings.globalize_path("res://" + value.trim_prefix("/")).replace("\\", "/")
	return value.simplify_path()


static func _read_folder(path: String) -> Dictionary:
	if not FileAccess.file_exists(path.path_join(META_FILE)):
		return {"ok": false, "error": "所选文件夹不是地图工程（缺少 " + META_FILE + "）"}
	var files := {}
	var root := DirAccess.open(path)
	if root == null:
		return {"ok": false, "error": "无法打开文件夹：" + path}
	_read_dir_recursive(path, "", files)
	if not files.has(META_FILE):
		return {"ok": false, "error": "工程元文件读取失败"}
	return {"ok": true, "kind": "folder", "files": files, "root": path}


static func _read_dir_recursive(root: String, relative: String, files: Dictionary) -> void:
	var current_path := root if relative == "" else root.path_join(relative)
	var dir := DirAccess.open(current_path)
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name == "":
			break
		if name.begins_with("."):
			continue
		var rel := name if relative == "" else relative.path_join(name)
		if dir.current_is_dir():
			if name == "__MACOSX":
				continue
			_read_dir_recursive(root, rel, files)
		else:
			if not _is_text_project_file(name):
				continue
			var file := FileAccess.open(root.path_join(rel), FileAccess.READ)
			if file == null:
				continue
			files[rel.replace("\\", "/")] = file.get_as_text()
			file.close()
	dir.list_dir_end()


static func _is_text_project_file(name: String) -> bool:
	return name.ends_with(".json") or name.ends_with(".md") or name.ends_with(".txt")


static func _read_zip(path: String) -> Dictionary:
	var reader := ZIPReader.new()
	var error := reader.open(path)
	if error != OK:
		return {"ok": false, "error": "无法打开 ZIP：%s（错误 %d）" % [path, error]}
	var files := {}
	for entry in reader.get_files():
		var entry_path := String(entry).replace("\\", "/")
		if entry_path.ends_with("/"):
			continue
		if not _is_text_project_file(entry_path.get_file()):
			continue
		var bytes := reader.read_file(entry_path)
		files[entry_path] = bytes.get_string_from_utf8()
	reader.close()
	if not files.has(META_FILE):
		files = _strip_common_root(files)
	if not files.has(META_FILE):
		return {"ok": false, "error": "ZIP 内没有工程元文件：" + META_FILE}
	return {"ok": true, "kind": "zip", "files": files, "root": path}


static func _strip_common_root(files: Dictionary) -> Dictionary:
	if files.is_empty():
		return files
	var common := ""
	var first := true
	for key in files.keys():
		var path := String(key)
		var slash := path.find("/")
		if slash < 0:
			return files
		var prefix := path.substr(0, slash)
		if first:
			common = prefix
			first = false
		elif prefix != common:
			return files
	if common == "":
		return files
	var stripped := {}
	for key in files.keys():
		var path := String(key)
		stripped[path.substr(common.length() + 1)] = files[key]
	return stripped


static func _write_zip(path: String, files: Dictionary) -> Dictionary:
	var base_dir := path.get_base_dir()
	if base_dir != "":
		var dir_error := DirAccess.make_dir_recursive_absolute(base_dir)
		if dir_error != OK:
			return {"ok": false, "error": "无法创建目录：" + base_dir}
	var temp_path := path + ".tmp"
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(temp_path)
	var packer := ZIPPacker.new()
	var error := packer.open(temp_path)
	if error != OK:
		return {"ok": false, "error": "无法创建压缩包（错误 %d）" % error}
	var keys: Array = files.keys()
	keys.sort()
	for key in keys:
		var relative := String(key).replace("\\", "/").trim_prefix("/")
		if relative == "":
			continue
		var start_error := packer.start_file(relative)
		if start_error != OK:
			packer.close()
			DirAccess.remove_absolute(temp_path)
			return {"ok": false, "error": "写入压缩包条目失败：" + relative}
		var bytes := String(files[key]).to_utf8_buffer()
		packer.write_file(bytes)
		packer.close_file()
	packer.close()
	if FileAccess.file_exists(path) and not DirAccess.remove_absolute(path):
		DirAccess.remove_absolute(temp_path)
		return {"ok": false, "error": "无法覆盖已有压缩包：" + path}
	var rename_error := DirAccess.rename_absolute(temp_path, path)
	if rename_error != OK:
		return {"ok": false, "error": "无法保存压缩包（错误 %d）" % rename_error}
	# 读回校验，防止生成半截包。
	var verify := _read_zip(path)
	if not verify.get("ok", false):
		return verify
	return {"ok": true, "kind": "zip", "path": path}


static func _write_folder(path: String, files: Dictionary, force: bool) -> Dictionary:
	var existed := DirAccess.dir_exists_absolute(path)
	if existed:
		if not DirAccess.dir_exists_absolute(path):
			return {"ok": false, "error": "目标路径不是文件夹：" + path}
		var has_meta := FileAccess.file_exists(path.path_join(META_FILE))
		var has_files := not _directory_is_empty(path)
		if has_files and not has_meta and not force:
			return {"ok": false, "error": "目标文件夹非空且不是地图工程目录。请换一个空文件夹，或确认覆盖。", "needs_force": true}
		if has_meta:
			for directory_name in KNOWN_DIRECTORIES:
				_remove_dir_recursive(path.path_join(directory_name))
			if FileAccess.file_exists(path.path_join(META_FILE)):
				DirAccess.remove_absolute(path.path_join(META_FILE))
	else:
		var dir_error := DirAccess.make_dir_recursive_absolute(path)
		if dir_error != OK:
			return {"ok": false, "error": "无法创建工程文件夹（错误 %d）：%s" % [dir_error, path]}
	var keys: Array = files.keys()
	keys.sort()
	for key in keys:
		var relative := String(key).replace("\\", "/").trim_prefix("/")
		if relative == "":
			continue
		var target := path.path_join(relative)
		var dir_error := DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if dir_error != OK:
			return {"ok": false, "error": "无法创建目录：" + target.get_base_dir()}
		var file := FileAccess.open(target, FileAccess.WRITE)
		if file == null:
			return {"ok": false, "error": "无法写入文件：" + target}
		file.store_string(String(files[key]))
		file.close()
	if not FileAccess.file_exists(path.path_join(META_FILE)):
		return {"ok": false, "error": "工程写入后缺少元文件"}
	return {"ok": true, "kind": "folder", "path": path}


static func _directory_is_empty(path: String) -> bool:
	var dir := DirAccess.open(path)
	if dir == null:
		return true
	dir.list_dir_begin()
	var has_entries := false
	while true:
		var name := dir.get_next()
		if name == "":
			break
		if name.begins_with("."):
			continue
		has_entries = true
		break
	dir.list_dir_end()
	return not has_entries


static func _remove_dir_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name == "":
			break
		if name == "." or name == "..":
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			_remove_dir_recursive(child)
		else:
			DirAccess.remove_absolute(child)
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
