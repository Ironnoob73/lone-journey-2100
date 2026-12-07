class_name HudScreen
extends VBoxContainer

@onready var top: HBoxContainer = $Top

signal pause


func _on_pause_pressed() -> void:
	pause.emit()


func hide_anim() -> void:
	var tween: Tween = get_tree().create_tween()
	tween.tween_property(top, "offset_transform_position_ratio:y", -1.5, (1.5 + top.offset_transform_position_ratio.y) * 0.1)
	tween.tween_callback(hide)


func show_anim() -> void:
	var tween: Tween = get_tree().create_tween()
	tween.tween_callback(show)
	tween.tween_property(top, "offset_transform_position_ratio:y", 0, abs(top.offset_transform_position_ratio.y) * 0.1)
	
