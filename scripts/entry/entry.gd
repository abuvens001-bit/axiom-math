extends Control
# The first screen: make a profile once, then open the game with a tap or a PIN.

const PROFILE = preload("res://scripts/entry/profile.gd")
const PIN_PAD = preload("res://scripts/entry/pin_pad.gd")
const SHELL = preload("res://scripts/entry/app_shell.gd")
const GAME := "res://main.tscn"

var profile = PROFILE.new()
var column: VBoxContainer
var note: Label
var name_field: LineEdit
var pad
var first_pin := ""
var starting := false
var centre: CenterContainer

func _ready() -> void:
	# A still screen needs drawing only when something changes.
	OS.low_processor_usage_mode = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The streaming server has no one to tap through a menu.
	if OS.get_environment("SPECTATOR") == "1":
		_start.call_deferred()
		return
	var back := ColorRect.new()
	back.color = Color(0.05, 0.07, 0.11)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	centre = CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size = Vector2(520, 0)
	centre.add_child(column)
	profile.load_profile()
	if profile.exists():
		show_welcome()
	else:
		show_create()

# The phone keyboard covers the lower half: keep the form above it.
func _process(_delta: float) -> void:
	if centre == null or not OS.has_feature("mobile"):
		return
	var height := float(DisplayServer.virtual_keyboard_get_height())
	var window := float(DisplayServer.window_get_size().y)
	centre.offset_bottom = -height * size.y / window if window > 0.0 else 0.0

# Back on the first screen leaves the app, as a phone user expects.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not starting:
		get_tree().quit()

func _clear(title: String, subtitle: String = "") -> void:
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	pad = null
	name_field = null
	_text(title, 40, Color(0.95, 0.8, 0.45))
	if not subtitle.is_empty():
		_text(subtitle, 20, Color(0.8, 0.84, 0.9))
	note = _text("", 18, Color(1.0, 0.55, 0.45))

func _text(words: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	column.add_child(label)
	return label

func _button(words: String, action: Callable, quiet: bool = false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 56 if quiet else 80)
	button.add_theme_font_size_override("font_size", 18 if quiet else 28)
	button.flat = quiet
	button.pressed.connect(action)
	column.add_child(button)
	return button

# --- a new player ------------------------------------------------------------------

func show_create() -> void:
	_clear("NEXORA EMPIRES", "Как вас называть? Профиль хранится только на этом телефоне.")
	name_field = LineEdit.new()
	name_field.placeholder_text = "Имя правителя"
	name_field.max_length = 20
	name_field.custom_minimum_size = Vector2(0, 72)
	name_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_field.add_theme_font_size_override("font_size", 28)
	column.add_child(name_field)
	_button("Играть без PIN", func(): _create(""))
	_button("Защитить PIN-кодом", _choose_pin)

func _named() -> String:
	var typed := PROFILE.clean_name(name_field.text) if name_field != null else ""
	if typed.is_empty():
		note.text = "Сначала введите имя."
	return typed

var pending_name := ""

func _choose_pin() -> void:
	pending_name = _named()
	if pending_name.is_empty():
		return
	first_pin = ""
	_pin_screen("Придумайте PIN", "От 4 до 6 цифр, затем OK.", _first_entry)
	_button("Назад", show_create, true)

func _first_entry(pin: String) -> void:
	first_pin = pin
	_pin_screen("Повторите PIN", "Чтобы не ошибиться.", _second_entry)
	_button("Назад", show_create, true)

func _second_entry(pin: String) -> void:
	if pin != first_pin:
		_pin_screen("Придумайте PIN", "От 4 до 6 цифр, затем OK.", _first_entry)
		note.text = "PIN-коды не совпали. Начните заново."
		_button("Назад", show_create, true)
		return
	_create(pin)

func _create(pin: String) -> void:
	var chosen := pending_name if not pin.is_empty() else _named()
	if chosen.is_empty():
		return
	if not profile.create(chosen, pin):
		note.text = "Не удалось сохранить профиль. Проверьте свободное место."
		return
	_start()

func _pin_screen(title: String, subtitle: String, done: Callable) -> void:
	_clear(title, subtitle)
	pad = PIN_PAD.new()
	pad.entered.connect(done, CONNECT_DEFERRED)
	column.add_child(pad)

# --- a returning player -----------------------------------------------------------

func show_welcome() -> void:
	if profile.has_pin():
		_pin_screen("С возвращением, " + profile.name, "Введите PIN.", _unlock)
		_button("Забыли PIN?", show_reset, true)
	else:
		_clear("NEXORA EMPIRES", "С возвращением, " + profile.name)
		_button("Играть", _start)
		_button("Другой игрок", show_reset, true)

func _unlock(pin: String) -> void:
	if profile.check(pin):
		_start()
		return
	var wait: int = profile.wait_seconds()
	note.text = "Слишком много попыток. Подождите %d сек." % wait if wait > 0 else "Неверный PIN. Осталось попыток: %d." % profile.tries_left()

func show_reset() -> void:
	_clear("Начать заново?", "Профиль, деревня и все успехи на этом телефоне будут удалены. Вернуть их нельзя.")
	_button("Отмена", show_welcome)
	_button("Удалить всё", _confirm_reset, true)

func _confirm_reset() -> void:
	_clear("Точно удалить?", "Это последнее подтверждение.")
	_button("Нет, оставить", show_welcome)
	_button("Да, удалить навсегда", func():
		profile.erase_everything()
		show_create(), true)

# --- into the game ------------------------------------------------------------

func _start() -> void:
	if starting:
		return
	starting = true
	if column != null:
		_clear("NEXORA EMPIRES", "Загрузка мира…")
		await get_tree().process_frame
		await get_tree().process_frame
	OS.low_processor_usage_mode = false
	var shell := SHELL.new()
	shell.profile = profile
	get_tree().root.add_child(shell)
	get_tree().change_scene_to_file(GAME)
