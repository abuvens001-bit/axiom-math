extends RefCounted
# The army, research and world panels.

const FIGHTER = preload("res://scripts/fighter.gd")

var world: Node3D
var panels := {}
var status := {}
var chosen_state := 1

func setup(owner_world: Node3D, layer: CanvasLayer) -> void:
    world = owner_world
    var x := 830
    for entry in [["army", "Армия"], ["science", "Наука"], ["world", "Мир"], ["cardinal", "CARDINAL"]]:
        var button := Button.new()
        button.name = entry[0] + "_button"
        button.text = entry[1]
        button.position = Vector2(x, 82)
        button.custom_minimum_size = Vector2(105, 46)
        button.pressed.connect(toggle.bind(entry[0]))
        layer.add_child(button)
        x += 110
        var panel := PanelContainer.new()
        panel.name = entry[0] + "_panel"
        panel.position = Vector2(820, 136)
        panel.custom_minimum_size = Vector2(440, 0)
        panel.visible = false
        var backing := StyleBoxFlat.new()
        backing.bg_color = Color(0.08, 0.09, 0.11, 0.97) # the chat box lies underneath
        backing.set_content_margin_all(8.0)
        panel.add_theme_stylebox_override("panel", backing)
        var column := VBoxContainer.new()
        column.name = "Column"
        panel.add_child(column)
        layer.add_child(panel)
        panels[entry[0]] = panel

func toggle(which: String) -> void:
    var show: bool = not panels[which].visible
    for panel in panels.values():
        panel.visible = false
    panels[which].visible = show
    if show:
        refresh(which)

func _clear(which: String) -> VBoxContainer:
    var column: VBoxContainer = panels[which].get_node("Column")
    for child in column.get_children():
        column.remove_child(child)
        child.queue_free()
    return column

func _label(column: Node, text: String) -> void:
    var label := Label.new()
    label.text = text
    column.add_child(label)

func _row(column: Node, choices: Array) -> void:
    var row := HBoxContainer.new()
    column.add_child(row)
    for choice in choices:
        var button := Button.new()
        button.text = choice[0]
        button.custom_minimum_size = Vector2(0, 44)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(choice[1])
        row.add_child(button)

func _say(which: String, text: String) -> void:
    world.hint_label.text = text
    world._update_hud()
    if panels[which].visible:
        refresh(which)

func refresh(which: String) -> void:
    var column := _clear(which)
    if which == "army":
        _army(column)
    elif which == "cardinal":
        _cardinal(column)
    elif which == "science":
        _science(column)
    else:
        _map(column)

func _army(column: VBoxContainer) -> void:
    var army = world.military
    var counts := {}
    for soldier in army.soldiers():
        counts[soldier.kind] = int(counts.get(soldier.kind, 0)) + 1
    _label(column, "Солдат: %d, в обучении: %d" % [army.soldiers().size(), army.queue.size()])
    for kind in FIGHTER.TYPES:
        var cost: Dictionary = FIGHTER.TYPES[kind]["cost"]
        var price: Array = []
        for resource in cost:
            price.append("%d %s" % [cost[resource], world.ECONOMY.NAMES[resource]])
        _row(column, [["%s (%d): %s" % [FIGHTER.TYPES[kind]["title"], int(counts.get(kind, 0)), ", ".join(price)], func(): _say("army", army.recruit(kind))]])
    var squads := []
    for entry in [["all", "Все"], ["infantry", "Пехота"], ["archer", "Лучники"], ["cavalry", "Конница"]]:
        var id: String = entry[0]
        squads.append([("• " if army.squad == id else "") + entry[1], _choose_squad.bind(id)])
    _row(column, squads)
    _row(column, [["Идти", _aim.bind("move")], ["Охранять", _aim.bind("guard")], ["Патруль", _aim.bind("patrol")]])
    _row(column, [["Строй: " + army.FORMATION_NAMES[army.formation], _next_formation]])

func _march() -> void:
    panels["world"].visible = false
    world.start_expedition()

func _choose_squad(id: String) -> void:
    world.military.squad = id
    refresh("army")

func _next_formation() -> void:
    var army = world.military
    army.formation = army.FORMATIONS[(army.FORMATIONS.find(army.formation) + 1) % army.FORMATIONS.size()]
    refresh("army")

func _choose_state(id: int) -> void:
    chosen_state = id
    refresh("world")

func _aim(order: String) -> void:
    world.military.pending_order = order
    panels["army"].visible = false
    world.hint_label.text = "Коснитесь земли: куда отправить отряд"

func _science(column: VBoxContainer) -> void:
    var research = world.research
    for id in research.TECHS:
        var tech: Dictionary = research.TECHS[id]
        var mark := "изучено" if research.done.has(id) else ("%d/%d" % [research.progress, tech["points"]] if research.current == id else "%d золота" % tech["gold"])
        _row(column, [["%s, %s: %s" % [tech["title"], tech["effect"], mark], func(): _say("science", research.start(world, id))]])

func _cardinal(column: VBoxContainer) -> void:
    for line in world.cardinal.report():
        _label(column, line)
        column.get_child(column.get_child_count() - 1).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _map(column: VBoxContainer) -> void:
    var studied: bool = world.expedition_progress.researched.has("ashen")
    _label(column, "Большой мир 100×100 км. Открыто регионов: %d из 7" % world.expedition_progress.discovered.size())
    _row(column, [["Пепельные земли: " + ("изучены" if studied else "изучить (120 золота, 60 еды)"), func(): _say("world", world.research_region())]])
    _row(column, [["Отправиться в поход", _march]])
    var realm = world.realm
    var grid := GridContainer.new()
    grid.name = "Map"
    grid.columns = realm.SIZE
    column.add_child(grid)
    for region in range(realm.owners.size()):
        var owner: int = realm.owners[region]
        var cell := Button.new()
        cell.custom_minimum_size = Vector2(82, 42)
        cell.text = "Дом" if region == realm.HOME else ("" if owner < 0 else ["Вы", "Вельм", "Орден", "Степь"][owner])
        var style := StyleBoxFlat.new()
        style.bg_color = realm.NEUTRAL_COLOUR if owner < 0 else realm.COLOURS[owner]
        cell.add_theme_stylebox_override("normal", style)
        cell.pressed.connect(func(): _say("world", realm.conquer(world.military, region)))
        grid.add_child(cell)
    var tabs := []
    for id in range(1, 4):
        tabs.append([("• " if chosen_state == id else "") + ["", "Вельм", "Орден", "Степь"][id], _choose_state.bind(id)])
    _row(column, tabs)
    var other: Dictionary = realm.state(chosen_state)
    var standing := "война" if other["war"] else ("союз" if other["ally"] else ("торговля" if other["trade"] else "мир"))
    _label(column, "%s: отношения %d, сила %d, %s" % [realm.NAMES[chosen_state], other["relation"], other["power"], standing])
    _row(column, [["Дар (50)", func(): _say("world", realm.gift(world, chosen_state))], ["Торговля", func(): _say("world", realm.propose_trade(chosen_state))], ["Союз", func(): _say("world", realm.propose_alliance(chosen_state))]])
    _row(column, [["Война", func(): _say("world", realm.declare_war(chosen_state))], ["Мир (100)", func(): _say("world", realm.make_peace(world, chosen_state))]])
