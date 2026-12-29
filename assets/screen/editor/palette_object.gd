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

@export var filter: TextureFilter = TextureFilter.TEXTURE_FILTER_PARENT_NODE:
	set(fil):
		filter = fil


var _scale: float = 0

@onready var texture_node: Sprite2D = $Texture


func _ready() -> void:
	refresh()
	var outline: ShaderMaterial = texture_node.material
	outline = outline.duplicate(true)


func _on_button_hovered() -> void:
	texture_node.top_level = true
	texture_node.position = global_position + Vector2(25, 25)
	var outline: ShaderMaterial = texture_node.material
	outline.set_shader_parameter("outline_width", 0.05)
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(texture_node, "scale", Vector2(_scale * 1.5, _scale * 1.5), 0.1)


func _on_button_unhovered() -> void:
	texture_node.top_level = false
	texture_node.position = Vector2(25, 25)
	var outline: ShaderMaterial = texture_node.material
	if not button_pressed:
		outline.set_shader_parameter("outline_width", 0)
	else:
		outline.set_shader_parameter("outline_width", 0.1)
	var tween: Tween = get_tree().create_tween().set_ease(Tween.EASE_OUT)
	tween.tween_property(texture_node, "scale", Vector2(_scale, _scale), 0.1)


func _on_button_toggled(toggled_on: bool) -> void:
	var outline: ShaderMaterial = texture_node.material
	if toggled_on:
		outline.set_shader_parameter("outline_mode", 1)
	else:
		outline.set_shader_parameter("outline_mode", 0)
		if not (is_hovered() or has_focus()):
			_on_button_unhovered()


func refresh() -> void:
	if texture:
		texture_node.texture = texture
	else:
		texture_node.texture = GradientTexture2D.new()
	var node_tex = texture_node.texture
	var tex_size = max(node_tex.get_size().x, node_tex.get_size().y)
	_scale = 40.0 / tex_size
	texture_node.scale = Vector2(_scale, _scale)
	texture_node.texture_filter = filter
	
	var outline: ShaderMaterial = texture_node.material
	if button_pressed:
		outline.set_shader_parameter("outline_mode", 1)
		outline.set_shader_parameter("outline_width", 0.1)
