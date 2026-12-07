class_name PalettePanel
extends VBoxContainer

@export_enum("none", "hammer", "pickaxe", "brush", "select", "pick") var mode: String

@onready var hammer_button: Button = $ToolBar/Hammer
@onready var pickaxe_button: Button = $ToolBar/Pickaxe
@onready var brush_button: Button = $ToolBar/Brush
@onready var select_button: Button = $ToolBar/Select
@onready var pick_button: Button = $PaletteMenu/Pick

var mode_button_group: ButtonGroup

signal mode_switch(mode_n: String)

func _ready() -> void:
	mode_button_group = hammer_button.button_group
	for button in mode_button_group.get_buttons():
		button.pressed.connect(switch_mode)

func switch_mode() -> void:
	match mode_button_group.get_pressed_button():
		hammer_button:
			mode = "hammer"
		pickaxe_button:
			mode = "pickaxe"
		brush_button:
			mode = "brush"
		select_button:
			mode = "select"
		pick_button:
			mode = "pick"
		_:
			mode = "none"
	mode_switch.emit(mode)
