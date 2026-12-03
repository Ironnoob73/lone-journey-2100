extends TextureRect

@onready var label: Label = $List/InfoLabel

func _ready() -> void:
	pass # Replace with function body.


func _process(_delta: float) -> void:
	label.text = str("Screen Size: ", DisplayServer.screen_get_size(), "\nDPI: ", DisplayServer.screen_get_dpi())
