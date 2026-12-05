class_name TitleScreen
extends TextureRect

@onready var label: Label = $List/InfoLabel

signal play

func _process(_delta: float) -> void:
	label.text = str("Screen Size: ", DisplayServer.screen_get_size(), "\nDPI: ", DisplayServer.screen_get_dpi())


func _on_play_pressed() -> void:
	play.emit()
