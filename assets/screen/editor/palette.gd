class_name PalettePanel
extends VBoxContainer

signal layer_switch(layer: MapLayer)
signal mode_switch(mode_n: String)
signal do_limit_y(toggle: bool)
signal limited_y_level(value: int)

enum MapLayer{
	NONE,
	MULTI_BLOCK,
	SINGLE_BLOCK,
	BUILDING,
	DECO,
	EVENT,
	AREA,
	GROUND
}

enum ToolMode{
	NONE,
	HAMMER,
	PICKAXE,
	BRUSH,
	SELECT,
	PICK
}

const PALETTE_OBJECT: Resource = preload("res://assets/screen/editor/palette_object.tscn")
const PATTERN_OBJECT_GROUP: ButtonGroup = preload("res://assets/screen/editor/pattern_object_group.tres")

@export var layer: MapLayer = MapLayer.NONE
@export var mode: ToolMode = ToolMode.NONE
@export var limit_y_level: bool = false
@export var current_y_level: int = 0
@export var current_material: StandardMaterial3D = null

var layer_button_group: ButtonGroup
var mode_button_group: ButtonGroup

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

@onready var palette_main: HFlowContainer = $MainPalette/Scroll/Margin/HFlow


func _ready() -> void:
	layer_button_group = multi_block_layer_button.button_group
	for button in layer_button_group.get_buttons():
		button.pressed.connect(switch_layer)
	
	mode_button_group = hammer_button.button_group
	for button in mode_button_group.get_buttons():
		button.pressed.connect(switch_mode)

	current_y_edit.refresh()
	
	# Pattern Main: Materials list
	for o in palette_main.get_children():
		o.queue_free()
	var palette_eraser: PaletteObject = PALETTE_OBJECT.instantiate()
	palette_eraser.texture = preload("res://resources/images/ban.svg")
	palette_eraser.button_group = PATTERN_OBJECT_GROUP
	palette_eraser.set_pressed_no_signal(true)
	palette_eraser.name = "PaletteEraser"
	# 橡皮：不选择任何材质（null 表示还原为 Godot 默认 3D 材质 / 清除材质覆盖）。
	palette_eraser.pressed.connect(set_current_material.bind(null))
	palette_main.add_child(palette_eraser)
	for mat_name in DirAccess.get_files_at("res://resources/materials/"):
		var mat: StandardMaterial3D = load(str("res://resources/materials/", mat_name))
		if mat:
			var palette_object: PaletteObject = PALETTE_OBJECT.instantiate()
			if mat.albedo_texture:
				palette_object.texture = mat.albedo_texture
			elif mat.albedo_color:
				var color_tex: GradientTexture2D = GradientTexture2D.new()
				var color_gdt: Gradient = Gradient.new()
				color_gdt.set_color(0, mat.albedo_color)
				color_gdt.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
				color_gdt.set_color(1, mat.albedo_color)
				color_tex.gradient = color_gdt
				palette_object.texture = color_tex
			match mat.texture_filter:
				BaseMaterial3D.TEXTURE_FILTER_NEAREST:
					palette_object.filter = CanvasItem.TEXTURE_FILTER_NEAREST
				BaseMaterial3D.TEXTURE_FILTER_LINEAR:
					palette_object.filter = CanvasItem.TEXTURE_FILTER_LINEAR
			palette_object.button_group = PATTERN_OBJECT_GROUP
			palette_object.name = mat_name
			palette_object.pressed.connect(set_current_material.bind(mat))
			palette_main.add_child(palette_object)


func _on_limit_y_toggled(toggled_on: bool) -> void:
	limit_y_level = toggled_on
	do_limit_y.emit(limit_y_level)


func _on_current_y_value_changed(value: float) -> void:
	current_y_level = round(value)
	limited_y_level.emit(current_y_level)


func switch_layer() -> void:
	match layer_button_group.get_pressed_button():
		multi_block_layer_button:
			layer = MapLayer.MULTI_BLOCK
		single_block_layer_button:
			layer = MapLayer.SINGLE_BLOCK
		building_layer_button:
			layer = MapLayer.BUILDING
		deco_layer_button:
			layer = MapLayer.DECO
		event_layer_button:
			layer = MapLayer.EVENT
		area_layer_button:
			layer = MapLayer.AREA
		ground_layer_button:
			layer = MapLayer.GROUND
		_:
			layer = MapLayer.NONE
	layer_switch.emit(layer)

func switch_mode() -> void:
	match mode_button_group.get_pressed_button():
		hammer_button:
			mode = ToolMode.HAMMER
		pickaxe_button:
			mode = ToolMode.PICKAXE
		brush_button:
			mode = ToolMode.BRUSH
		select_button:
			mode = ToolMode.SELECT
		pick_button:
			mode = ToolMode.PICK
		_:
			mode = ToolMode.NONE
	mode_switch.emit(mode)


func set_current_material(mat: StandardMaterial3D) -> void:
	current_material = mat
