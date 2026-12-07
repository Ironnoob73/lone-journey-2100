class_name LoadingScreen
extends ColorRect

@onready var loading_circle: Sprite2D = $Center/Control/LoadingCircle
@onready var progress_text: Label = $Center/Label

var loading_resource_path: String = ""
var load_progress: Array = [0]

signal load_done(scene: PackedScene)

func _process(_delta: float) -> void:
	if loading_resource_path == "":
		return
		
	var load_status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(loading_resource_path, load_progress)
	match load_status:
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, ResourceLoader.THREAD_LOAD_FAILED:
			set_process(false)
			if load_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				progress_text.text = "THREAD_LOAD_INVALID_RESOURCE"
			elif load_status == ResourceLoader.THREAD_LOAD_FAILED:
				progress_text.text = "THREAD_LOAD_FAILED"
			return
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			progress_text.text = str(load_progress[0] * 100) + "%"
		ResourceLoader.THREAD_LOAD_LOADED:
			var loaded_resource: PackedScene = ResourceLoader.load_threaded_get(loading_resource_path)
			progress_text.text = "100%"
			loading_resource_path = ""
			load_done.emit(loaded_resource)
		
