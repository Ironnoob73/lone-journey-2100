@tool
class_name PaletteObject
extends Button

@export var texture: Texture2D = null:
	set(tex):
		if tex:
			texture = tex
		else:
			texture = GradientTexture2D.new()
		if texture_node:
			refresh()

var _scale: float = 0

@onready var texture_node: Sprite2D = $Texture


func _ready() -> void:
	refresh()


func _on_button_hovered() -> void:
	texture_node.top_level = true
	texture_node.position = global_position + Vector2(25, 25)
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(texture_node, "scale", Vector2(_scale * 1.5, _scale * 1.5), 0.1)


func _on_button_unhovered() -> void:
	texture_node.top_level = false
	texture_node.position = Vector2(25, 25)
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(texture_node, "scale", Vector2(_scale, _scale), 0.1)


func refresh() -> void:
	if texture:
		texture_node.texture = texture
	else:
		texture_node.texture = GradientTexture2D.new()
	var node_tex = texture_node.texture
	var tex_size = max(node_tex.get_size().x, node_tex.get_size().y)
	_scale = 40.0 / tex_size
	texture_node.scale = Vector2(_scale, _scale)
