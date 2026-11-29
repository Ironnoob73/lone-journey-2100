extends RefCounted
## 把工程中的 JSON 素材定义转换为 Godot 运行时资源。
## 材质、贴图、模型只在需要时创建并缓存；方块与建筑共享这些资源。

var project: RefCounted

var _materials: Dictionary = {}
var _ground_materials: Dictionary = {}
var _textures: Dictionary = {}
var _meshes: Dictionary = {}
var _material_defs: Dictionary = {}
var _model_defs: Dictionary = {}
var _texture_defs: Dictionary = {}


func _init(p_project: RefCounted = null) -> void:
	if p_project != null:
		bind_project(p_project)


func bind_project(p_project: RefCounted) -> void:
	project = p_project
	clear_cache()


func clear_cache() -> void:
	_materials.clear()
	_ground_materials.clear()
	_textures.clear()
	_meshes.clear()
	# 注意：不能 clear(_material_defs)，它可能和 project.materials 是同一个字典。
	_material_defs = {}
	_model_defs = {}
	_texture_defs = {}
	if project != null:
		_material_defs = project.materials
		_model_defs = project.models
		_texture_defs = project.textures


func refresh_definitions() -> void:
	_material_defs = project.materials if project != null else {}
	_model_defs = project.models if project != null else {}
	_texture_defs = project.textures if project != null else {}
	_materials.clear()
	_ground_materials.clear()
	_textures.clear()


func get_block_definition(block_name: String) -> Dictionary:
	if project == null:
		return {}
	return project.blocks.get(block_name, {})


func get_building_definition(building_name: String) -> Dictionary:
	if project == null:
		return {}
	return project.buildings.get(building_name, {})


func get_area_definition(area_name: String) -> Dictionary:
	if project == null:
		return {}
	return project.areas.get(area_name, {})


func get_block_color(block_name: String) -> Color:
	var block := get_block_definition(block_name)
	var material_name := String(block.get("material", ""))
	return get_material_albedo(material_name)


func get_building_color(building_name: String) -> Color:
	var building := get_building_definition(building_name)
	var material_name := String(building.get("material", ""))
	return get_material_albedo(material_name)


func get_material_albedo(material_name: String) -> Color:
	if project == null or not project.materials.has(material_name):
		return Color(0.72, 0.72, 0.72)
	var def: Dictionary = project.materials[material_name]
	return Color(String(def.get("albedo", "#b0b0b0")))


func get_material(material_name: String) -> StandardMaterial3D:
	if _materials.has(material_name):
		return _materials[material_name]
	var material := _build_material(material_name, false)
	_materials[material_name] = material
	return material


func get_ground_material(material_name: String) -> StandardMaterial3D:
	if _ground_materials.has(material_name):
		return _ground_materials[material_name]
	var material := _build_material(material_name, true)
	_ground_materials[material_name] = material
	return material


func _build_material(material_name: String, is_ground: bool) -> StandardMaterial3D:
	var def: Dictionary = _material_defs.get(material_name, {})
	var material := StandardMaterial3D.new()
	material.resource_name = material_name
	var albedo := Color(String(def.get("albedo", "#b0b0b0")))
	material.albedo_color = albedo
	material.roughness = clampf(float(def.get("roughness", 0.9)), 0.0, 1.0)
	material.metallic = clampf(float(def.get("metallic", 0.0)), 0.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var texture_name := String(def.get("texture", ""))
	if texture_name != "":
		var texture := get_texture(texture_name)
		if texture != null:
			material.albedo_texture = texture
	if is_ground:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = maxf(0.75, material.roughness)
	if material_name == "mat_water":
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 0.82
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func get_texture(texture_name: String) -> Texture2D:
	if _textures.has(texture_name):
		return _textures[texture_name]
	var texture := build_texture(texture_name)
	_textures[texture_name] = texture
	return texture


func build_texture(texture_name: String) -> Texture2D:
	var def: Dictionary = _texture_defs.get(texture_name, {})
	if def.is_empty():
		return null
	var generator := String(def.get("generator", "solid"))
	var color_a := Color(String(def.get("color_a", "#ffffff")))
	var color_b := Color(String(def.get("color_b", color_a)))
	var width := maxi(2, int(def.get("width", 128)))
	var height := maxi(2, int(def.get("height", 128)))
	match generator:
		"gradient":
			var gradient_texture := GradientTexture2D.new()
			gradient_texture.width = width
			gradient_texture.height = height
			var gradient := Gradient.new()
			gradient.offsets = PackedFloat32Array([0.0, 1.0])
			gradient.colors = PackedColorArray([color_a, color_b])
			gradient_texture.gradient = gradient
			gradient_texture.fill = int(def.get("fill", 1))
			gradient_texture.fill_from = Vector2(0.0, 0.5)
			gradient_texture.fill_to = Vector2(1.0, 0.5)
			return gradient_texture
		"noise":
			var noise_texture := NoiseTexture2D.new()
			noise_texture.width = width
			noise_texture.height = height
			noise_texture.seamless = true
			noise_texture.generate_mipmaps = true
			var noise := FastNoiseLite.new()
			noise.seed = int(def.get("seed", 0))
			noise.frequency = float(def.get("frequency", 0.1))
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			noise.fractal_octaves = 3
			noise_texture.noise = noise
			var ramp := Gradient.new()
			ramp.offsets = PackedFloat32Array([0.0, 1.0])
			ramp.colors = PackedColorArray([color_a, color_b])
			noise_texture.color_ramp = ramp
			return noise_texture
		_:
			var solid := GradientTexture2D.new()
			solid.width = 4
			solid.height = 4
			var gradient := Gradient.new()
			gradient.offsets = PackedFloat32Array([0.0, 1.0])
			gradient.colors = PackedColorArray([color_a, color_a])
			solid.gradient = gradient
			return solid


func get_model_definition(model_name: String) -> Dictionary:
	return _model_defs.get(model_name, {})


func get_model_mesh(model_name: String) -> BoxMesh:
	if _meshes.has(model_name):
		return _meshes[model_name]
	var def: Dictionary = _model_defs.get(model_name, {})
	var model_size := Vector3(1.0, 1.0, 1.0)
	if def.has("size"):
		var raw: Array = def["size"]
		if raw.size() >= 3:
			model_size = Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	var mesh := BoxMesh.new()
	mesh.size = model_size
	mesh.resource_name = model_name
	_meshes[model_name] = mesh
	return mesh


func get_model_offset(model_name: String) -> Vector3:
	var def: Dictionary = _model_defs.get(model_name, {})
	if def.has("offset"):
		var raw: Array = def["offset"]
		if raw.size() >= 3:
			return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return Vector3.ZERO


func make_box_mesh(box_size: Vector3, key: String = "") -> BoxMesh:
	var cache_key := key if key != "" else "box_%s" % box_size
	if _meshes.has(cache_key):
		return _meshes[cache_key]
	var mesh := BoxMesh.new()
	mesh.size = box_size
	_meshes[cache_key] = mesh
	return mesh


func make_unshaded_material(color: Color, key: String) -> StandardMaterial3D:
	var cache_key := "unshaded_" + key
	if _materials.has(cache_key):
		return _materials[cache_key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[cache_key] = material
	return material


func make_overlay_material(color: Color, key: String) -> StandardMaterial3D:
	var cache_key := "overlay_" + key
	if _materials.has(cache_key):
		return _materials[cache_key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = false
	_materials[cache_key] = material
	return material
