extends CanvasLayer
# What a phone app is expected to do around the game: the Back button asks before
# leaving, and a PIN profile locks again after time away.

const PIN_PAD = preload("res://scripts/entry/pin_pad.gd")
const RELOCK_SECONDS := 180

var profile
var away_since := 0
var veil: ColorRect
var box: VBoxContainer
var locked := false

func _init() -> void:
	name = "AppShell"
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	get_tree().quit_on_go_back = false
	veil = ColorRect.new()
	veil.color = Color(0.03, 0.04, 0.07, 0.94)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.visible = false
	add_child(veil)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.add_child(centre)
	box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.custom_minimum_size = Vector2(460, 0)
	centre.add_child(box)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		away_since = int(Time.get_unix_time_from_system())
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		came_back(int(Time.get_unix_time_from_system()))

func came_back(now: int) -> void:
	if profile != null and profile.has_pin() and away_since > 0 and now - away_since >= RELOCK_SECONDS:
		lock()
	away_since = 0

func _open(words: String) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 26)
	box.add_child(label)
	veil.visible = true
	get_tree().paused = true

func _button(words: String, action: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 76)
	button.add_theme_font_size_override("font_size", 26)
	button.pressed.connect(action)
	box.add_child(button)

func close() -> void:
	locked = false
	veil.visible = false
	get_tree().paused = false

func lock() -> void:
	locked = true
	_open("%s, введите PIN" % profile.name)
	var pad := PIN_PAD.new()
	box.add_child(pad)
	var label: Label = box.get_child(0)
	pad.entered.connect(func(pin: String):
		if profile.check(pin):
			close()
		else:
			var wait: int = profile.wait_seconds()
			label.text = "Подождите %d сек." % wait if wait > 0 else "Неверный PIN. Осталось попыток: %d" % profile.tries_left())

# Closes whatever is open first; only then asks about leaving.
func back() -> void:
	if locked:
		return
	if veil.visible:
		close()
		return
	var world := get_tree().get_first_node_in_group("village_world")
	if world == null:
		get_tree().quit()
		return
	if world.close_menus():
		return
	if world.expedition != null:
		_open("Вернуться в деревню?")
		_button("Остаться в походе", close)
		_button("В деревню", func():
			close()
			world.expedition.leave())
		return
	_open("Выйти из игры? Прогресс будет сохранён.")
	_button("Играть дальше", close)
	_button("Выйти", func():
		world.save_everything()
		get_tree().quit())
