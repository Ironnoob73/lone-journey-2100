class_name Layer3DName
extends Node

enum Name{
	NULL,
	MAIN,
	BUILDING,
	PLAYER,
	EVENT,
	
	EDITOR_ELEMENT,
	EDITOR_Y_LIMIT,
	
	EDITOR_MULTI_BLOCK,
	EDITOR_SINGLE_BLOCK,
	EDITOR_BUILDING,
	EDITOR_DECO,
	EDITOR_EVENT,
	EDITOR_AREA,
	EDITOR_GROUND,
}

const GAME_SCOPE: Array[Name] = [Name.MAIN, Name.BUILDING, Name.PLAYER, Name.EVENT]
const EDITOR_SCOPE: Array[Name] = [Name.EDITOR_MULTI_BLOCK, Name.EDITOR_SINGLE_BLOCK, Name.EDITOR_BUILDING, Name.EDITOR_DECO, Name.EDITOR_EVENT, Name.EDITOR_AREA, Name.EDITOR_GROUND]

static func match_editor_layer(layer: PalettePanel.MapLayer) -> Name:
	match layer:
		PalettePanel.MapLayer.MULTI_BLOCK:
			return Name.EDITOR_MULTI_BLOCK
		PalettePanel.MapLayer.SINGLE_BLOCK:
			return Name.EDITOR_SINGLE_BLOCK
		PalettePanel.MapLayer.BUILDING:
			return Name.EDITOR_BUILDING
		PalettePanel.MapLayer.DECO:
			return Name.EDITOR_DECO
		PalettePanel.MapLayer.EVENT:
			return Name.EDITOR_EVENT
		PalettePanel.MapLayer.AREA:
			return Name.EDITOR_AREA
		PalettePanel.MapLayer.GROUND:
			return Name.EDITOR_GROUND
	return Name.NULL
