extends VBoxContainer
# A number pad of our own, so a PIN never goes through the phone's keyboard.

signal entered(pin: String)

const SIZE := Vector2(104, 72)

var pin := ""
var dots: Label
var keys := {}

func _init() -> void:
	add_theme_constant_override("separation", 8)
	alignment = BoxContainer.ALIGNMENT_CENTER
	dots = Label.new()
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dots.add_theme_font_size_override("font_size", 34)
	add_child(dots)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(grid)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "⌫", "0", "OK"]:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = SIZE
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 28)
		button.pressed.connect(press.bind(key))
		grid.add_child(button)
		keys[key] = button
	_show()

func press(key: String) -> void:
	if key == "⌫":
		pin = pin.left(-1)
	elif key == "OK":
		if pin.length() >= 4:
			var done := pin
			clear()
			entered.emit(done)
		return
	elif pin.length() < 6:
		pin += key
	_show()

func clear() -> void:
	pin = ""
	_show()

func _show() -> void:
	dots.text = "●".repeat(pin.length()) + "○".repeat(maxi(0, 4 - pin.length()))
	keys["OK"].disabled = pin.length() < 4
