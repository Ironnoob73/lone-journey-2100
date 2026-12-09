class_name DesktopController
extends PlayerController

@onready var window_base: Panel = $OutBorder/WindowBase
@onready var title_string: Label = $OutBorder/WindowBase/Border/VBox/TitleBar/TitleString

@onready var title_drag_bar: Control = $OutBorder/WindowBase/VBox/TitleDragBar
@onready var resizer_base: HBoxContainer = $ResizerH
@onready var resizer_left_up: Control = $ResizerH/ResizerVL/ResizerLU
@onready var resizer_left: Control = $ResizerH/ResizerVL/ResizerL
@onready var resizer_left_down: Control = $ResizerH/ResizerVL/ResizerLD
@onready var resizer_middle_down: Control = $ResizerH/ResizerM
@onready var resizer_right_up: Control = $ResizerH/ResizerVR/ResizerRU
@onready var resizer_right: Control = $ResizerH/ResizerVR/ResizerR
@onready var resizer_right_down: Control = $ResizerH/ResizerVR/ResizerRD
@onready var resizer_top_base: HBoxContainer = $OutBorder/WindowBase/VBox/ResizerTop
@onready var resizer_top_left: Control = $OutBorder/WindowBase/VBox/ResizerTop/ResizerTL
@onready var resizer_top_middle: Control = $OutBorder/WindowBase/VBox/ResizerTop/ResizerTM
@onready var resizer_top_right: Control = $OutBorder/WindowBase/VBox/ResizerTop/ResizerTR
@onready var out_border: MarginContainer = $OutBorder

@onready var maxinum_button: Button = $OutBorder/WindowBase/Border/VBox/TitleBar/MaxinumButton

@onready var desktop_viewport_container: TextureRect = $OutBorder/WindowBase/Border/VBox/Viewport

@onready var viewport_overlay: TextureRect = $OutBorder/WindowBase/Border/VBox/Viewport/Overlay
@onready var viewport_over_viewport: SubViewport = $OutBorder/WindowBase/Border/VBox/Viewport/Overlay/Viewport
@onready var viewport_over_cam: Camera3D = $OutBorder/WindowBase/Border/VBox/Viewport/Overlay/Viewport/Camera

var is_focus: bool
var is_dragging: Control
var start_drag_position: Vector2i
var mouse_start_drag_position: Vector2i

var window_size_before: Vector2i
var window_pos_before: Vector2i


func _ready() -> void:
	viewport_container = desktop_viewport_container
	
	get_window().borderless = true
	get_window().min_size = Vector2i(160, 90)
	
	resizer_left.add_to_group("resizer_left")
	resizer_right.add_to_group("resizer_right")
	resizer_middle_down.add_to_group("resizer_down")
	resizer_top_middle.add_to_group("resizer_up")
	
	resizer_left_up.add_to_group("resizer_left")
	resizer_left_up.add_to_group("resizer_up")
	resizer_left_down.add_to_group("resizer_left")
	resizer_left_down.add_to_group("resizer_down")
	resizer_right_up.add_to_group("resizer_right")
	resizer_right_up.add_to_group("resizer_up")
	resizer_right_down.add_to_group("resizer_right")
	resizer_right_down.add_to_group("resizer_down")
	resizer_top_left.add_to_group("resizer_left")
	resizer_top_left.add_to_group("resizer_up")
	resizer_top_right.add_to_group("resizer_right")
	resizer_top_right.add_to_group("resizer_up")
	

func _process(_delta: float) -> void:
	if is_dragging != null:
		if is_dragging == title_drag_bar:
			get_window().position = start_drag_position + (DisplayServer.mouse_get_position() - mouse_start_drag_position)
		if is_dragging.is_in_group("resizer_left"):
			get_window().size.x = window_size_before.x - (DisplayServer.mouse_get_position().x - mouse_start_drag_position.x)
			if get_window().size.x > get_window().min_size.x:
				get_window().position.x = start_drag_position.x + (DisplayServer.mouse_get_position().x - mouse_start_drag_position.x)
		if is_dragging.is_in_group("resizer_right"):
			get_window().size.x = window_size_before.x + (DisplayServer.mouse_get_position().x - mouse_start_drag_position.x)
		if is_dragging.is_in_group("resizer_up"):
			get_window().size.y = window_size_before.y - (DisplayServer.mouse_get_position().y - mouse_start_drag_position.y)
			if get_window().size.y > get_window().min_size.y:
				get_window().position.y = start_drag_position.y + (DisplayServer.mouse_get_position().y - mouse_start_drag_position.y)
		if is_dragging.is_in_group("resizer_down"):
			get_window().size.y = window_size_before.y + (DisplayServer.mouse_get_position().y - mouse_start_drag_position.y)
	
	#if viewport_overlay.visible:
	#	viewport_over_viewport.size = viewport_overlay.size
	
	
func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if viewport_overlay.visible:
		viewport_over_viewport.size = viewport_overlay.size
		if Global.editor_interface:
			viewport_over_cam.global_rotation = Global.editor_interface.viewport.camera.global_rotation
			viewport_over_cam.global_position = Global.editor_interface.viewport.camera.global_position
	

func _on_title_bar_drag_input(event: InputEvent) -> void:
	drag_process(event, title_drag_bar)

func _on_left_up_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_left_up)
	
func _on_left_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_left)
	
func _on_left_down_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_left_down)

func _on_middle_down_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_middle_down)
	
func _on_right_up_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_right_up)
	
func _on_right_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_right)
	
func _on_right_down_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_right_down)
	
func _on_top_left_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_top_left)
	
func _on_top_middle_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_top_middle)
	
func _on_top_right_resizer_drag_input(event: InputEvent) -> void:
	drag_process(event, resizer_top_right)


func _on_sub_viewport_gui_input(event: InputEvent) -> void:
	if viewport and event is InputEventMouse:
		viewport.use_mouse_input = true
		viewport.push_input(event)


func _on_close_button_pressed() -> void:
	get_tree().quit()

func _on_minium_button_pressed() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)

func _on_maxinum_button_pressed() -> void:
	swithc_window_maximized()


func drag_process(event: InputEvent, node: Control) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index == 1: 
			if event.is_pressed():
				if node == title_drag_bar and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED:
					swithc_window_maximized()
					get_window().position += Vector2i(get_global_mouse_position()) - Vector2i(int(get_window().size.x / 2.0), 15)
				is_dragging = node
				start_drag_position = get_window().position
				window_size_before = get_window().size
				mouse_start_drag_position = DisplayServer.mouse_get_position()
			else:
				is_dragging = null


func swithc_window_maximized() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		maxinum_button.theme_type_variation = "MaxiumButtonAlt"
		window_size_before = get_window().size
		window_pos_before = get_window().position
		resizer_base.hide()
		resizer_top_base.hide()
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		out_border.add_theme_constant_override("margin_bottom", 0)
		out_border.add_theme_constant_override("margin_left", 0)
		out_border.add_theme_constant_override("margin_right", 0)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MAXIMIZED:
		maxinum_button.theme_type_variation = "MaxiumButton"
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		out_border.add_theme_constant_override("margin_bottom", 5)
		out_border.add_theme_constant_override("margin_left", 5)
		out_border.add_theme_constant_override("margin_right", 5)
		get_window().size = window_size_before
		get_window().position = window_pos_before
		resizer_base.show()
		resizer_top_base.show()


func switch_overlay_viewport(switch: bool) -> void:
	if switch:
		viewport_overlay.show()
	else:
		viewport_overlay.hide()
