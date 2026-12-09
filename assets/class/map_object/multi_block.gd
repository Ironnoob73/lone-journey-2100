@tool
class_name MultiBlock
extends StaticBody3D

@export var size: Vector3i = Vector3(1, 1, 1):
	set(value):
		set_size(value)
		size = value

@export_tool_button("Refresh") var refresh_button: Callable = refresh


var collision: CollisionShape3D


func _ready() -> void:
	refresh()
	set_collision_layer_value(Layer3DName.BUILDING, true)
	set_collision_layer_value(Layer3DName.EDITOR_MULTI_BLOCK, true)


func refresh() -> void:
	set_size(size)


func add_shape() -> void:
	if get_children().is_empty() or collision == null:
		collision = CollisionShape3D.new()
		add_child(collision)


func set_size(value: Vector3i) -> void:
	add_shape()
	var col_shape: BoxShape3D
	if collision.shape is BoxShape3D:
		col_shape = collision.shape
	else:
		col_shape = BoxShape3D.new()
		collision.shape = col_shape
	col_shape.size = value
	collision.position = Vector3(
			0.0 if value.x % 2 != 0 else 0.5,
			0.0 if value.y % 2 != 0 else 0.5,
			0.0 if value.z % 2 != 0 else 0.5
		)
	
	for mesh: MeshInstance3D in collision.get_children():
		mesh.call_deferred("queue_free")
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = value
	mesh_instance.set_layer_mask_value(Layer3DName.BUILDING, true)
	mesh_instance.set_layer_mask_value(Layer3DName.EDITOR_MULTI_BLOCK, true)
	mesh_instance.mesh = box_mesh
	collision.add_child(mesh_instance)
		
		
