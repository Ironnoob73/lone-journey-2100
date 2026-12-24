@abstract
class_name AbstractInputScreen
extends ColorRect

@export var line_edit: LineEdit
@export var animation: AnimationPlayer
@export var button_apply: Button

var _current_cursor_pos: int = 0


func _ready() -> void:
	line_edit.text_submitted.connect(
			func(_text: String)->void:
				reset_cursor_pos()
				button_apply.grab_focus())


func on_exit() -> void:
	Global.interface.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	animation.play_backwards("show")
	animation.animation_finished.connect(
				func(_name: StringName)->void:
					self.queue_free())
					

func move_cursor(direction: bool) -> void:
	_current_cursor_pos = clamp(_current_cursor_pos + (1 if direction else -1), 0, line_edit.text.length())
	refresh_cursor_pos()


func refresh_cursor_pos() -> void:
	line_edit.caret_column = line_edit.text.length() - _current_cursor_pos


func reset_cursor_pos() -> void:
	_current_cursor_pos = 0
	refresh_cursor_pos()


func append_character(char_in: String) -> String:
	if _current_cursor_pos == 0:
		return line_edit.text + char_in
	else:
		return str(
				line_edit.text.left(line_edit.text.length() - _current_cursor_pos),
				char_in,
				line_edit.text.right(_current_cursor_pos)
			)
	

func backspace() -> void:
	if _current_cursor_pos == 0:
		line_edit.text = line_edit.text.left(line_edit.text.length() - 1)
	elif line_edit.text.length() - _current_cursor_pos != 0:
		line_edit.text = str(
				line_edit.text.left(line_edit.text.length() - _current_cursor_pos - 1),
				line_edit.text.right(_current_cursor_pos)
			)
	refresh_cursor_pos()


func clear() -> void:
	line_edit.text = ""
	refresh_cursor_pos()
