class_name EditorMainInterface
extends VBoxContainer

@onready var palette_panel: Panel = $Main/PalettePanel
@onready var palette_expand_button: Button = $Main/PalettePanel/Expand
@onready var inspector_panel: Panel = $Main/InspectorPanel
@onready var inspector_expand_button: Button = $Main/InspectorPanel/Expand

var _palette_expanded: bool = true
var _inspector_expanded: bool = false

func _on_palette_expand_pressed() -> void:
	var tween: Tween = get_tree().create_tween()
	if _palette_expanded:
		tween.tween_property(palette_panel, "offset_transform_position_ratio:x", -1.0, (1 + palette_panel.offset_transform_position_ratio.x) * 0.1)
		palette_expand_button.text = "▶"
		_palette_expanded = false
	else:
		tween.tween_property(palette_panel, "offset_transform_position_ratio:x", 0.0, abs(palette_panel.offset_transform_position_ratio.x) * 0.1)
		palette_expand_button.text = "◀"
		_palette_expanded = true
		
		
func _on_inspector_expand_pressed() -> void:
	var tween: Tween = get_tree().create_tween()
	if _inspector_expanded:
		tween.tween_property(inspector_panel, "offset_transform_position_ratio:x", 1.0, (1 - inspector_panel.offset_transform_position_ratio.x) * 0.1)
		inspector_expand_button.text = "◀"
		_inspector_expanded = false
	else:
		tween.tween_property(inspector_panel, "offset_transform_position_ratio:x", 0.0, inspector_panel.offset_transform_position_ratio.x * 0.1)
		inspector_expand_button.text = "▶"
		_inspector_expanded = true
