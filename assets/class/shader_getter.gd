class_name ShaderGetter
extends Node

const OUTLINE_DDD = preload("res://resources/shader/outline_ddd.tres")


static func get_outline_3d() -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = OUTLINE_DDD
	return material
