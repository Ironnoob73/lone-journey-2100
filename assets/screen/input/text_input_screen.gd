class_name TextInputScreen
extends AbstractInputScreen

signal confirm_text(text_out: String)

enum Require {
	NONE,
	NO_EMPTY,
	FILE_NAME,
	NODE_NAME,
	ASCII
}

@export var text_hold: String = ""
@export var required: Require

@export var character_buttons: Array[Button] = []

var char_dict: Dictionary = {
	"`": "~", "1": "!", "2": "@", "3": "#", "4": "$", "5": "%",
	"6": "^", "7": "&", "8": "*", "9": "(", "0": ")", "-": "_", "=": "+",
	"[": "{", "]": "}", "\\": "|", ";": ":", "\'": "\"",
	",": "<", ".": ">", "/": "?"
}
var control_dict: Dictionary = {
	"a": "\u2200", #"z": "\u21B6", "y": "\u21B7",
	"x": "\u2700", "c": "\u274F", "v": "\u2BB7"
}
var _cursor_select_pos: int = -1

@onready var button_quote: Button = $Pannel/ButtonRow0/Quote
@onready var button_1: Button = $"Pannel/ButtonRow0/1"
@onready var button_2: Button = $"Pannel/ButtonRow0/2"
@onready var button_3: Button = $"Pannel/ButtonRow0/3"
@onready var button_4: Button = $"Pannel/ButtonRow0/4"
@onready var button_5: Button = $"Pannel/ButtonRow0/5"
@onready var button_6: Button = $"Pannel/ButtonRow0/6"
@onready var button_7: Button = $"Pannel/ButtonRow0/7"
@onready var button_8: Button = $"Pannel/ButtonRow0/8"
@onready var button_9: Button = $"Pannel/ButtonRow0/9"
@onready var button_0: Button = $"Pannel/ButtonRow0/0"
@onready var button_minus: Button = $Pannel/ButtonRow0/Minus
@onready var button_equal: Button = $Pannel/ButtonRow0/Equal
@onready var button_q: Button = $Pannel/ButtonRow1/Q
@onready var button_w: Button = $Pannel/ButtonRow1/W
@onready var button_e: Button = $Pannel/ButtonRow1/E
@onready var button_r: Button = $Pannel/ButtonRow1/R
@onready var button_t: Button = $Pannel/ButtonRow1/T
@onready var button_y: Button = $Pannel/ButtonRow1/Y
@onready var button_u: Button = $Pannel/ButtonRow1/U
@onready var button_i: Button = $Pannel/ButtonRow1/I
@onready var button_o: Button = $Pannel/ButtonRow1/O
@onready var button_p: Button = $Pannel/ButtonRow1/P
@onready var button_bracket_left: Button = $Pannel/ButtonRow1/BracketLeft
@onready var button_bracket_right: Button = $Pannel/ButtonRow1/BracketRight
@onready var button_back_slash: Button = $Pannel/ButtonRow1/BackSlash
@onready var button_a: Button = $Pannel/ButtonRow2/A
@onready var button_s: Button = $Pannel/ButtonRow2/S
@onready var button_d: Button = $Pannel/ButtonRow2/D
@onready var button_f: Button = $Pannel/ButtonRow2/F
@onready var button_g: Button = $Pannel/ButtonRow2/G
@onready var button_h: Button = $Pannel/ButtonRow2/H
@onready var button_j: Button = $Pannel/ButtonRow2/J
@onready var button_k: Button = $Pannel/ButtonRow2/K
@onready var button_l: Button = $Pannel/ButtonRow2/L
@onready var button_semicolon: Button = $Pannel/ButtonRow2/Semicolon
@onready var button_apostrophe: Button = $Pannel/ButtonRow2/Apostrophe
@onready var button_z: Button = $Pannel/ButtonRow3/Z
@onready var button_x: Button = $Pannel/ButtonRow3/X
@onready var button_c: Button = $Pannel/ButtonRow3/C
@onready var button_v: Button = $Pannel/ButtonRow3/V
@onready var button_b: Button = $Pannel/ButtonRow3/B
@onready var button_n: Button = $Pannel/ButtonRow3/N
@onready var button_m: Button = $Pannel/ButtonRow3/M
@onready var button_comma: Button = $Pannel/ButtonRow3/Comma
@onready var button_period: Button = $Pannel/ButtonRow3/Period
@onready var button_slash: Button = $Pannel/ButtonRow3/Slash
@onready var button_space: Button = $Pannel/ButtonRow4/Space

@onready var button_back_space: Button = $Pannel/ButtonRow0/Backspace
@onready var button_caps_lock: Button = $Pannel/ButtonRow2/CapsLock
@onready var button_shift_l: Button = $Pannel/ButtonRow3/ShiftL
@onready var button_shift_r: Button = $Pannel/ButtonRow3/ShiftR
@onready var button_control: Button = $Pannel/ButtonRow4/Control
@onready var button_to_left: Button = $Pannel/ButtonRow4/ToLeft
@onready var button_to_right: Button = $Pannel/ButtonRow4/ToRight
@onready var button_clear: Button = $Pannel/ButtonRow4/Clear
@onready var button_cancel: Button = $Pannel/ButtonRow4/Cancel


func _ready() -> void:
	line_edit = $Pannel/TextEdit
	animation = $Anim
	button_apply = $Pannel/ButtonRow4/Apply
	super._ready()
	
	character_buttons = [
			button_quote,
			button_1, button_2, button_3, button_4, button_5,
			button_6, button_7, button_8, button_9, button_0,
			button_minus, button_equal,
			button_q, button_w, button_e, button_r, button_t,
			button_y, button_u, button_i, button_o, button_p,
			button_bracket_left, button_bracket_right, button_back_slash,
			button_a, button_s, button_d, button_f, button_g,
			button_h, button_j, button_k, button_l,
			button_semicolon, button_apostrophe,
			button_z, button_x, button_c, button_v, button_b,
			button_n, button_m, button_comma, button_period, button_slash,
		]
	rebind_buttons()
	button_space.pressed.connect(on_char_button_pressed.bind(" "))
	button_back_space.pressed.connect(backspace)
	button_to_left.pressed.connect(move_cursor.bind(true))
	button_to_right.pressed.connect(move_cursor.bind(false))
	button_clear.pressed.connect(clear)
	

func _input(event: InputEvent) -> void:
	if line_edit.has_focus():
		return
	if event is InputEventKey:
		var key: InputEventKey = event
		if key.is_action("ui_up") or key.is_action("ui_down")\
				or key.is_action("ui_left") or key.is_action("ui_right"):
			return
		if not key.pressed:
			return
		var action: String = ""
		if KeyTranslator.get_key_from_event(event) != "":
			action = KeyTranslator.get_key_from_event(event)
		else:
			action = OS.get_keycode_string(key.get_key_label_with_modifiers())
		match action:
			"`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=",\
			"q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]", "\\",\
			"a", "s", "d", "f", "g", "h", "j", "k", "l", ";", "\'",\
			"z", "x", "c", "v", "b", "n", "m", ",", ".", "/", \
			"~", "!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "_", "+",\
			"Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "{", "}", "|",\
			"A", "S", "D", "F", "G", "H", "J", "K", "L", ":", "\"",\
			"Z", "X", "C", "V", "B", "N", "M", "<", ">", "?", " ":
				on_char_button_pressed(action)
			"Kp 0", "Kp 1", "Kp 2", "Kp 3", "Kp 4", "Kp 5", "Kp 6", "Kp 7", "Kp 8", "Kp 9":
				on_char_button_pressed(action.trim_prefix("Kp "))
			"Backspace":
				backspace()
			"Enter", "Kp Enter":
				_on_apply_pressed()
				
	
func _on_caps_lock_toggled(toggled_on: bool) -> void:
	button_shift_l.set_pressed_no_signal(false)
	button_shift_r.set_pressed_no_signal(false)
	button_control.set_pressed_no_signal(false)
	for button in character_buttons:
		if control_dict.find_key(button.text):
			button.text = control_dict.find_key(button.text)
		button.text = button.text.to_upper() if toggled_on else button.text.to_lower()
		if char_dict.find_key(button.text):
			button.text = char_dict.find_key(button.text)
	rebind_buttons()

	
func _on_shift_toggled(toggled_on: bool) -> void:
	button_shift_l.set_pressed_no_signal(toggled_on)
	button_shift_r.set_pressed_no_signal(toggled_on)
	button_caps_lock.set_pressed_no_signal(false)
	button_control.set_pressed_no_signal(false)
	for button in character_buttons:
		if control_dict.find_key(button.text):
			button.text = control_dict.find_key(button.text)
		button.text = button.text.to_upper() if toggled_on else button.text.to_lower()
		if toggled_on:
			if char_dict.has(button.text):
				button.text = char_dict.get(button.text)
		elif char_dict.find_key(button.text):
			button.text = char_dict.find_key(button.text)
	rebind_buttons()


func _on_control_toggled(toggled_on: bool) -> void:
	button_shift_l.set_pressed_no_signal(false)
	button_shift_r.set_pressed_no_signal(false)
	button_caps_lock.set_pressed_no_signal(false)
	for button in character_buttons:
		button.text = button.text.to_lower()
		if char_dict.find_key(button.text):
			button.text = char_dict.find_key(button.text)
	rebind_buttons()
	for button in character_buttons:
		if toggled_on:
			if control_dict.has(button.text):
				button.text = control_dict.get(button.text)
		elif control_dict.find_key(button.text):
			button.text = control_dict.find_key(button.text)


func _on_apply_pressed() -> void:
	reset_cursor_pos()
	match required:
		Require.NO_EMPTY:
			if line_edit.text == "":
				init_text()
				animation.play("invalid_text")
				return
		Require.FILE_NAME:
			if line_edit.text == "":
				init_text()
				animation.play("invalid_text")
				return
			if not line_edit.text.is_valid_filename():
				line_edit.text = line_edit.text.validate_filename()
				animation.play("invalid_text")
				return
		Require.NODE_NAME:
			if line_edit.text == "":
				init_text()
				animation.play("invalid_text")
				return
			for character: String in [".", ":", "@", "/", "\"", "%"]:
				if line_edit.text.contains(character):
					line_edit.text = line_edit.text.validate_node_name()
					animation.play("invalid_text")
					return
		Require.ASCII:
			if not line_edit.text.is_valid_ascii_identifier():
				animation.play("invalid_text")
				return
	confirm_text.emit(line_edit.text)
	on_exit()


func move_cursor(direction: bool) -> void:
	if button_shift_l.button_pressed and _cursor_select_pos == -1:
		_cursor_select_pos = line_edit.caret_column
	elif not button_shift_l.button_pressed:
		_cursor_select_pos = -1
	super.move_cursor(direction)
	if not _cursor_select_pos == -1:
		if _cursor_select_pos == line_edit.caret_column:
			line_edit.deselect()
		elif _cursor_select_pos > line_edit.caret_column:
			line_edit.select(line_edit.caret_column, _cursor_select_pos)
		else:
			line_edit.select(_cursor_select_pos, line_edit.caret_column)
	else:
		line_edit.deselect()


func backspace() -> void:
	if line_edit.get_selected_text():
		del_selected()
	else:
		super.backspace()


func init_text() -> void:
	line_edit.text = text_hold


func rebind_buttons() -> void:
	for button in character_buttons:
		ExtendedMath.signal_disconnect_all(button.pressed)
		button.pressed.connect(on_char_button_pressed.bind(button.text))


func on_char_button_pressed(val: String) -> void:
	if button_control.button_pressed:
		match val:
			"a":
				line_edit.select_all()
			"c":
				DisplayServer.clipboard_set(line_edit.get_selected_text())
			"v":
				line_edit.text = append_character(DisplayServer.clipboard_get())
		refresh_cursor_pos()
		return
		
	match val:
		"`", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=",\
		"q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "[", "]", "\\",\
		"a", "s", "d", "f", "g", "h", "j", "k", "l", ";", "\'",\
		"z", "x", "c", "v", "b", "n", "m", ",", ".", "/", \
		"~", "!", "@", "#", "$", "%", "^", "&", "*", "(", ")", "_", "+",\
		"Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "{", "}", "|",\
		"A", "S", "D", "F", "G", "H", "J", "K", "L", ":", "\"",\
		"Z", "X", "C", "V", "B", "N", "M", "<", ">", "?", " ":
			if line_edit.get_selected_text():
				del_selected()
			line_edit.text = append_character(val)
	refresh_cursor_pos()


func del_selected() -> void:
	if line_edit.caret_column == line_edit.get_selection_from_column():
		_current_cursor_pos -= line_edit.get_selected_text().length()
	line_edit.text = str(
			line_edit.text.left(line_edit.get_selection_from_column()),
			line_edit.text.right(line_edit.text.length() - line_edit.get_selection_to_column())
		)
	_cursor_select_pos = -1
	line_edit.deselect()
	if line_edit.text == "":
		_current_cursor_pos = 0
	refresh_cursor_pos()
