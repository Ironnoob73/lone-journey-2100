class_name NumberInputScreen
extends ColorRect

@export var is_float: bool = true
@export var value: float = 0

@onready var number_edit: LineEdit = $Pannel/NumberEdit
@onready var to_left: Button = $Pannel/ButtonRow0/ToLeft
@onready var to_right: Button = $Pannel/ButtonRow0/ToRight
@onready var button_0: Button = $"Pannel/ButtonRow4/0"
@onready var button_1: Button = $"Pannel/ButtonRow3/1"
@onready var button_2: Button = $"Pannel/ButtonRow3/2"
@onready var button_3: Button = $"Pannel/ButtonRow3/3"
@onready var button_4: Button = $"Pannel/ButtonRow2/4"
@onready var button_5: Button = $"Pannel/ButtonRow2/5"
@onready var button_6: Button = $"Pannel/ButtonRow2/6"
@onready var button_7: Button = $"Pannel/ButtonRow1/7"
@onready var button_8: Button = $"Pannel/ButtonRow1/8"
@onready var button_9: Button = $"Pannel/ButtonRow1/9"
@onready var button_back_space: Button = $Pannel/ButtonRow4/BackSp
@onready var button_point: Button = $Pannel/ButtonRow4/Point
@onready var button_plus_minus: Button = $Pannel/ButtonRow0/PlusMinus
@onready var button_clear: Button = $Pannel/ConfirmButtonRow/Clear
@onready var anim: AnimationPlayer = $Anim

signal confirm_value(val: float)


func _ready() -> void:
	button_0.pressed.connect(on_numpad_press.bind("0"))
	button_1.pressed.connect(on_numpad_press.bind("1"))
	button_2.pressed.connect(on_numpad_press.bind("2"))
	button_3.pressed.connect(on_numpad_press.bind("3"))
	button_4.pressed.connect(on_numpad_press.bind("4"))
	button_5.pressed.connect(on_numpad_press.bind("5"))
	button_6.pressed.connect(on_numpad_press.bind("6"))
	button_7.pressed.connect(on_numpad_press.bind("7"))
	button_8.pressed.connect(on_numpad_press.bind("8"))
	button_9.pressed.connect(on_numpad_press.bind("9"))
	button_back_space.pressed.connect(on_numpad_press.bind("back"))
	button_point.pressed.connect(on_numpad_press.bind("."))
	button_plus_minus.pressed.connect(on_numpad_press.bind("-"))
	button_clear.pressed.connect(on_numpad_press.bind("clear"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event
		if not key.pressed:
			return
		var action: String = OS.get_keycode_string(key.get_key_label_with_modifiers())
		match action:
			"0", "1", "2", "3", "4", "5", "6", "7", "8", "9":
				on_numpad_press(action)
			"Kp 0", "Kp 1", "Kp 2", "Kp 3", "Kp 4", "Kp 5", "Kp 6", "Kp 7", "Kp 8", "Kp 9":
				on_numpad_press(action.trim_prefix("Kp "))
			"Backspace":
				on_numpad_press("back")
			"Period", "Kp Period":
				on_numpad_press(".")
			"Enter", "Kp Enter":
				_on_apply_pressed()
			_:
				print(action)


func _on_apply_pressed() -> void:
	if number_edit.text.is_valid_float() and is_float:
		value = number_edit.text.to_float()
	elif number_edit.text.is_valid_int() and not is_float:
		value = number_edit.text.to_int()
	else:
		number_edit.text = str(number_edit.text.to_float()) if is_float else str(int(round(number_edit.text.to_float())))
		anim.play("invalid_number")
		return
	confirm_value.emit(value)
	_on_exit()


func _on_exit() -> void:
	Global.interface.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anim.play_backwards("show")
	anim.animation_finished.connect(func()->void:queue_free())


func refresh() -> void:
	number_edit.text = ("%f" if is_float else "%d") % value


func on_numpad_press(val: String) -> void:
	match val:
		"0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".":
			if number_edit.text == "0":
				number_edit.text = str(val)
			elif number_edit.text == "-0":
				number_edit.text = str("-", val)
			else:
				number_edit.text += str(val)
		"back":
			number_edit.text = number_edit.text.left(number_edit.text.length() - 1)
			if number_edit.text.is_empty() or number_edit.text == "-":
				number_edit.text = "0"
		"-":
			if number_edit.text.begins_with("-"):
				number_edit.text = number_edit.text.trim_prefix("-")
			else:
				number_edit.text = str("-", number_edit.text)
		"clear":
			number_edit.text = "0"
			
