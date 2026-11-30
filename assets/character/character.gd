class_name CharacterMesh
extends Node3D

@export var walk: float = 0
@export var vertical_movement: float = 0

@onready var head_mesh: HeadMesh = $Head/HeadMesh
@onready var face: MeshInstance3D = $Head/HeadMesh/Face
@onready var animation_tree: AnimationTree = $AnimationTree

func _process(_delta: float) -> void:
	animation_tree["parameters/walk_add/add_amount"] = walk
	animation_tree["parameters/vertical_movement/blend_position"] = vertical_movement
	

func set_head_cube_ratio(value: float) -> void:
	head_mesh.cube_ratio = value
	on_head_mesh_changed()


func set_head_bevel_width(value: float) -> void:
	head_mesh.bevel_width = value
	on_head_mesh_changed()


func on_head_mesh_changed() -> void:
	face.position.z = head_mesh.get_actual_radius() + 0.01
