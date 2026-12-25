class_name PaletteObject
extends Control

@onready var button: Button = $Button


func _on_button_hovered() -> void:
	button.top_level = true
	button.position = global_position
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "offset_transform_scale", Vector2(1.5, 1.5), 0.1)


func _on_button_unhovered() -> void:
	button.top_level = false
	button.position = Vector2.ZERO
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(button, "offset_transform_scale", Vector2.ONE, 0.1)
