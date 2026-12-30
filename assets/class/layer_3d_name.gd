class_name Layer3DName
extends Node

const MAIN: int = 1
const BUILDING: int = 2
const PLAYER: int = 3
const EVENT: int = 4

const EDITOR_ELEMENT: int = 5
const EDITOR_Y_LIMIT: int = 6

const EDITOR_MULTI_BLOCK: int = 7
const EDITOR_SINGLE_BLOCK: int = 8
const EDITOR_BUILDING: int = 9
const EDITOR_DECO: int = 10
const EDITOR_EVENT: int = 11
const EDITOR_AREA: int = 12
const EDITOR_GROUND: int = 13

const GAME_SCOPE: Array[int] = [MAIN, BUILDING, PLAYER, EVENT]
const EDITOR_SCOPE: Array[int] = [EDITOR_MULTI_BLOCK, EDITOR_SINGLE_BLOCK, EDITOR_BUILDING, EDITOR_DECO, EDITOR_EVENT, EDITOR_AREA, EDITOR_GROUND]

static func match_editor_layer(layer: PalettePanel.MapLayer) -> int:
	match layer:
		PalettePanel.MapLayer.MULTI_BLOCK:
			return EDITOR_MULTI_BLOCK
		PalettePanel.MapLayer.SINGLE_BLOCK:
			return EDITOR_SINGLE_BLOCK
		PalettePanel.MapLayer.BUILDING:
			return EDITOR_BUILDING
		PalettePanel.MapLayer.DECO:
			return EDITOR_DECO
		PalettePanel.MapLayer.EVENT:
			return EDITOR_EVENT
		PalettePanel.MapLayer.AREA:
			return EDITOR_AREA
		PalettePanel.MapLayer.GROUND:
			return EDITOR_GROUND
	return 0
