extends CanvasLayer

var hud_label: Label
var hint_label: Label
var boss_label: Label

var _resource_panel: PanelContainer
var _hint_panel: PanelContainer
var _bottom_panel: PanelContainer
var _mode_label: Label
var _build_button: Button
var _save_button: Button
var _load_button: Button
var _boss_button: Button
var _mode_button: Button
var _camera_button: Button
var _knight_controls: PanelContainer
var _camera_perspective := "third_person"
var _compact_layout := false

func setup(game_controller: Node) -> void:
    var root := Control.new()
    root.name = "UIRoot"
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)

    _create_resource_bar(root)
    _create_hint_panel(root)
    _create_action_dock(root, game_controller)

    if not get_viewport().size_changed.is_connected(_on_viewport_resized):
        get_viewport().size_changed.connect(_on_viewport_resized)
    _on_viewport_resized()

func _create_resource_bar(root: Control) -> void:
    _resource_panel = PanelContainer.new()
    _resource_panel.name = "EmpireResourceBar"
    _resource_panel.anchor_left = 0.0
    _resource_panel.anchor_top = 0.0
    _resource_panel.anchor_right = 1.0
    _resource_panel.anchor_bottom = 0.0
    _resource_panel.offset_left = 14.0
    _resource_panel.offset_top = 12.0
    _resource_panel.offset_right = -14.0
    _resource_panel.offset_bottom = 68.0
    _resource_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _resource_panel.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(_resource_panel)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    _resource_panel.add_child(row)

    _mode_label = Label.new()
    _mode_label.text = "EMPIRE"
    _mode_label.add_theme_color_override("font_color", Color(0.91, 0.76, 0.42))
    _mode_label.add_theme_font_size_override("font_size", 16)
    row.add_child(_mode_label)

    hud_label = Label.new()
    hud_label.name = "ResourceValues"
    hud_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    hud_label.add_theme_color_override("font_color", Color(0.94, 0.93, 0.86))
    hud_label.add_theme_font_size_override("font_size", 16)
    row.add_child(hud_label)

func _create_hint_panel(root: Control) -> void:
    _hint_panel = PanelContainer.new()
    _hint_panel.name = "ContextFeedback"
    _hint_panel.anchor_left = 0.08
    _hint_panel.anchor_top = 1.0
    _hint_panel.anchor_right = 0.92
    _hint_panel.anchor_bottom = 1.0
    _hint_panel.offset_top = -116.0
    _hint_panel.offset_bottom = -82.0
    _hint_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _hint_panel.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(_hint_panel)

    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", 2)
    _hint_panel.add_child(stack)

    hint_label = Label.new()
    hint_label.name = "ActionHint"
    hint_label.text = "NEXORA EMPIRES • Build, command and explore."
    hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint_label.add_theme_color_override("font_color", Color(0.94, 0.93, 0.86))
    hint_label.add_theme_font_size_override("font_size", 13)
    stack.add_child(hint_label)

    boss_label = Label.new()
    boss_label.name = "BossStatus"
    boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    boss_label.add_theme_color_override("font_color", Color(0.95, 0.70, 0.36))
    boss_label.add_theme_font_size_override("font_size", 13)
    boss_label.visible = false
    stack.add_child(boss_label)

func _create_action_dock(root: Control, game_controller: Node) -> void:
    _bottom_panel = PanelContainer.new()
    _bottom_panel.name = "EmpireActionDock"
    _bottom_panel.anchor_left = 0.0
    _bottom_panel.anchor_top = 1.0
    _bottom_panel.anchor_right = 1.0
    _bottom_panel.anchor_bottom = 1.0
    _bottom_panel.offset_left = 14.0
    _bottom_panel.offset_top = -76.0
    _bottom_panel.offset_right = -14.0
    _bottom_panel.offset_bottom = -12.0
    _bottom_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _bottom_panel.add_theme_stylebox_override("panel", _panel_style())
    root.add_child(_bottom_panel)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    _bottom_panel.add_child(row)

    _build_button = _make_action_button("Build random", Callable(game_controller, "_build_random"))
    _save_button = _make_action_button("Save game", Callable(game_controller, "_save_game"))
    _load_button = _make_action_button("Load game", Callable(game_controller, "_load_game"))
    _boss_button = _make_action_button("Boss region", Callable(game_controller, "_spawn_boss"))
    _mode_button = _make_action_button("Enter Knight", Callable(game_controller, "_toggle_control_mode"))
    _camera_button = _make_action_button("3rd person", Callable(game_controller, "_toggle_camera_perspective"))
    _camera_button.visible = false
    row.add_child(_build_button)
    row.add_child(_save_button)
    row.add_child(_load_button)
    row.add_child(_boss_button)
    row.add_child(_mode_button)
    row.add_child(_camera_button)

func _make_action_button(caption: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0.0, 48.0)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.focus_mode = Control.FOCUS_ALL
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.add_theme_font_size_override("font_size", 14)
    button.add_theme_color_override("font_color", Color(0.96, 0.94, 0.87))
    button.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.55))
    button.add_theme_stylebox_override("normal", _button_style(Color(0.12, 0.15, 0.17, 0.98)))
    button.add_theme_stylebox_override("hover", _button_style(Color(0.20, 0.18, 0.13, 0.99)))
    button.add_theme_stylebox_override("pressed", _button_style(Color(0.31, 0.24, 0.12, 1.0)))
    button.add_theme_stylebox_override("disabled", _button_style(Color(0.10, 0.11, 0.12, 0.9)))
    button.pressed.connect(action)
    return button

func set_knight_mode(active: bool, player_character: Node) -> void:
    if active and _knight_controls == null:
        _create_knight_controls(player_character)
    _mode_button.text = "Return to Empire" if active else "Enter Knight"
    _camera_button.visible = active
    if _knight_controls != null:
        _knight_controls.visible = active
    if active:
        update_camera_button(str(player_character.get("camera_perspective")))

func update_camera_button(perspective: String) -> void:
    _camera_perspective = perspective
    if _camera_button == null:
        return
    if _compact_layout:
        _camera_button.text = "1st person" if perspective == "first_person" else "3rd person"
    else:
        _camera_button.text = "Camera: First-person" if perspective == "first_person" else "Camera: Third-person"

func _create_knight_controls(player_character: Node) -> void:
    _knight_controls = PanelContainer.new()
    _knight_controls.name = "KnightTouchControls"
    _knight_controls.anchor_left = 0.02
    _knight_controls.anchor_top = 0.48
    _knight_controls.anchor_right = 0.27
    _knight_controls.anchor_bottom = 0.94
    _knight_controls.offset_left = 0.0
    _knight_controls.offset_top = 0.0
    _knight_controls.offset_right = 0.0
    _knight_controls.offset_bottom = 0.0
    _knight_controls.visible = false
    _knight_controls.mouse_filter = Control.MOUSE_FILTER_STOP
    _knight_controls.add_theme_stylebox_override("panel", _panel_style())
    get_node("UIRoot").add_child(_knight_controls)

    var column := VBoxContainer.new()
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 6)
    _knight_controls.add_child(column)
    var up_row := HBoxContainer.new()
    up_row.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_child(up_row)
    up_row.add_child(_make_direction_button("▲", player_character, Vector2(0, -1)))
    var middle_row := HBoxContainer.new()
    middle_row.alignment = BoxContainer.ALIGNMENT_CENTER
    middle_row.add_theme_constant_override("separation", 6)
    column.add_child(middle_row)
    middle_row.add_child(_make_direction_button("◀", player_character, Vector2(-1, 0)))
    middle_row.add_child(_make_direction_button("▼", player_character, Vector2(0, 1)))
    middle_row.add_child(_make_direction_button("▶", player_character, Vector2(1, 0)))

func _make_direction_button(caption: String, player_character: Node, direction: Vector2) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(52.0, 48.0)
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.add_theme_stylebox_override("normal", _button_style(Color(0.12, 0.15, 0.17, 0.98)))
    button.add_theme_stylebox_override("pressed", _button_style(Color(0.31, 0.24, 0.12, 1.0)))
    button.button_down.connect(Callable(player_character, "set_touch_direction").bind(direction, true))
    button.button_up.connect(Callable(player_character, "set_touch_direction").bind(direction, false))
    return button

func _panel_style() -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = Color(0.055, 0.072, 0.082, 0.94)
    style.border_color = Color(0.62, 0.49, 0.25, 0.88)
    style.set_border_width_all(1)
    style.set_corner_radius_all(10)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0
    style.content_margin_top = 6.0
    style.content_margin_bottom = 6.0
    return style

func _button_style(background: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background
    style.border_color = Color(0.53, 0.43, 0.25, 0.9)
    style.set_border_width_all(1)
    style.set_corner_radius_all(8)
    style.content_margin_left = 8.0
    style.content_margin_right = 8.0
    style.content_margin_top = 5.0
    style.content_margin_bottom = 5.0
    return style

func set_resources(gold: int, wood: int, food: int, stone: int, building_count: int) -> void:
    if hud_label == null:
        return
    if _compact_layout:
        hud_label.text = "G %d   W %d   F %d   S %d   B %d" % [gold, wood, food, stone, building_count]
    else:
        hud_label.text = "GOLD %d   WOOD %d   FOOD %d   STONE %d   BUILDINGS %d" % [gold, wood, food, stone, building_count]

func is_compact_layout() -> bool:
    return _compact_layout

func _on_viewport_resized() -> void:
    if not is_inside_tree():
        return
    var viewport_size := get_viewport().get_visible_rect().size
    _compact_layout = viewport_size.x < 900.0 or viewport_size.y > viewport_size.x
    if _compact_layout:
        _mode_label.add_theme_font_size_override("font_size", 14)
        hud_label.add_theme_font_size_override("font_size", 13)
        _build_button.text = "Build"
        _save_button.text = "Save"
        _load_button.text = "Load"
        _boss_button.text = "Boss"
        _mode_button.text = "Knight" if _mode_button.text == "Enter Knight" else "Empire"
        if _camera_button.visible:
            update_camera_button(_camera_perspective)
        hint_label.add_theme_font_size_override("font_size", 12)
    else:
        _mode_label.add_theme_font_size_override("font_size", 16)
        hud_label.add_theme_font_size_override("font_size", 16)
        _build_button.text = "Build random"
        _save_button.text = "Save game"
        _load_button.text = "Load game"
        _boss_button.text = "Boss region"
        _mode_button.text = "Return to Empire" if _camera_button.visible else "Enter Knight"
        if _camera_button.visible:
            update_camera_button(_camera_perspective)
        hint_label.add_theme_font_size_override("font_size", 13)
