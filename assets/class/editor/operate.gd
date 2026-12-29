class_name EditorOperate
extends Node

@export var layer: PalettePanel.MapLayer = PalettePanel.MapLayer.NONE
@export var obj: Node3D = null
@export var pos: Vector3i = Vector3i.ZERO
@export var action: PalettePanel.ToolMode = PalettePanel.ToolMode.NONE

@export var material: StandardMaterial3D = null
