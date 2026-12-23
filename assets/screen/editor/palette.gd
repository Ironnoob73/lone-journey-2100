class_name PalettePanel
extends VBoxContainer

@export_enum("none", "multi_block", "single_block", "building", "deco", "event", "area", "ground") var layer: String = "none"
@export_enum("none", "hammer", "pickaxe", "brush", "select", "pick") var mode: String = "none"
@export var limit_y_level: bool = false
@export var current_y_level: int = 0

@onready var multi_block_layer_button: Button = $LayerBar/MultiBlockLayer
@onready var single_block_layer_button: Button = $LayerBar/SingleBlockLayer
@onready var building_layer_button: Button = $LayerBar/BuildingLayer
@onready var deco_layer_button: Button = $LayerBar/DecoLayer
@onready var event_layer_button: Button = $LayerBar/EventLayer
@onready var area_layer_button: Button = $LayerBar/AreaLayer
@onready var ground_layer_button: Button = $LayerBar/GroundLayer

@onready var always_use_cursor: Button = $ToolBar/AlwaysUseCursor
@onready var use_other_layer_collision: Button = $ToolBar/UseOtherLayerCollision

@onready var hammer_button: Button = $ToolBar/Hammer
@onready var pickaxe_button: Button = $ToolBar/Pickaxe
@onready var brush_button: Button = $ToolBar/Brush
@onready var select_button: Button = $ToolBar/Select
@onready var pick_button: Button = $ToolBar/Pick

@onready var current_y_edit: NumberInput = $PaletteMenu/CurrentY

var layer_button_group: ButtonGroup
var mode_button_group: ButtonGroup

signal layer_switch(layer_n: String)
signal mode_switch(mode_n: String)
signal do_limit_y(toggle: bool)
signal limited_y_level(value: int)


func _ready() -> void:
	layer_button_group = multi_block_layer_button.button_group
	for button in layer_button_group.get_buttons():
		button.pressed.connect(switch_layer)
	
	mode_button_group = hammer_button.button_group
	for button in mode_button_group.get_buttons():
		button.pressed.connect(switch_mode)

	current_y_edit.refresh()


func _on_limit_y_toggled(toggled_on: bool) -> void:
	limit_y_level = toggled_on
	do_limit_y.emit(limit_y_level)


func _on_current_y_value_changed(value: float) -> void:
	current_y_level = round(value)
	limited_y_level.emit(current_y_level)


func switch_layer() -> void:
	match layer_button_group.get_pressed_button():
		multi_block_layer_button:
			layer = "multi_block"
		single_block_layer_button:
			layer = "single_block"
		building_layer_button:
			layer = "building"
		deco_layer_button:
			layer = "deco"
		event_layer_button:
			layer = "event"
		area_layer_button:
			layer = "area"
		ground_layer_button:
			layer = "ground"
		_:
			layer = "none"
	layer_switch.emit(layer)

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
