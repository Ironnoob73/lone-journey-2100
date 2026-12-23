class_name SceneDataResource
extends Resource

@export var scene_name: String = "Unnamed Scene"
@export var major_loader_version: int = 0
@export var minor_loader_version: float = 0.0

@export var multi_block_layer_data: Array[MultiBlockDataResource] = []


static func new_scene() -> SceneDataResource:
	var scene: SceneDataResource = SceneDataResource.new()
	scene.scene_name = str("New Scene ", Time.get_datetime_string_from_system())
	return scene
