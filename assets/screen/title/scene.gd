class_name TitleScreen
extends TextureRect

@onready var label: Label = $List/InfoLabel

signal play
signal editor

func _process(_delta: float) -> void:
	label.text = str("Screen Size: ", DisplayServer.screen_get_size(), "\nDPI: ", DisplayServer.screen_get_dpi())


func _on_play_pressed() -> void:
	play.emit()


func _on_editor_pressed() -> void:
	editor.emit()
