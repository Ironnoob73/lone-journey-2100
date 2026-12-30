class_name EditorOperate
extends Node

@export var layer: PalettePanel.MapLayer = PalettePanel.MapLayer.NONE
@export var obj: Node3D = null
@export var pos: Vector3i = Vector3i.ZERO
@export var action: PalettePanel.ToolMode = PalettePanel.ToolMode.NONE

@export var material: StandardMaterial3D = null

## 笔刷作用的面索引（与 MultiBlock.Face / SingleBlock.Face 一致）；-1 表示未指定。
@export var face: int = -1
## 笔刷在大型方块某个面上作用的小块索引 (i, j)。
@export var tile: Vector2i = Vector2i.ZERO
