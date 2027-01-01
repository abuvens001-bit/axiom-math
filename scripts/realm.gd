extends RefCounted
# The wider world: a 5x5 map of regions, three rival states and passing events.

const SIZE := 5
const HOME := 12
const PLAYER := 0
const NAMES := ["Ваша деревня", "Княжество Вельм", "Орден Камня", "Степной союз"]
const COLOURS := [Color(0.2, 0.5, 1.0), Color(0.75, 0.2, 0.2), Color(0.55, 0.55, 0.6), Color(0.85, 0.65, 0.15)]
const NEUTRAL_COLOUR := Color(0.25, 0.4, 0.22)
const EVENT_TICKS := 18

var owners: Array = [] # region -> state, -1 free
var states: Array = [] # index 0 is rival 1
var ticks := 0
var rng := RandomNumberGenerator.new()
var news := ""

func setup(world_seed: int) -> void:
    rng.seed = world_seed * 7919 + 13
    owners.resize(SIZE * SIZE)
    owners.fill(-1)
    owners[HOME] = PLAYER
    var corners := [0, 4, 20, 24]
    var skipped := rng.randi_range(0, 3)
    var next := 1
    for i in range(4):
        if i != skipped:
            owners[corners[i]] = next
            next += 1
    states = []
    for i in range(3):
        states.append({"relation": rng.randi_range(-20, 20), "power": rng.randi_range(4, 8), "trade": false, "ally": false, "war": false})

func state(id: int) -> Dictionary:
    return states[id - 1]

func regions(id: int) -> int:
    return owners.count(id)

func neighbours(region: int) -> Array:
    var result: Array = []
    var x := region % SIZE
    var y := region / SIZE
    for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
        var nx: int = x + step.x
        var ny: int = y + step.y
        if nx >= 0 and nx < SIZE and ny >= 0 and ny < SIZE:
            result.append(ny * SIZE + nx)
    return result

func borders(id: int, region: int) -> bool:
    return neighbours(region).any(func(n): return owners[n] == id)

func gift(world: Node, id: int) -> String:
    if world.gold < 50:
        return "Не хватает золота (нужно 50)"
    world.gold -= 50
    var other := state(id)
    other["relation"] = mini(100, int(other["relation"]) + 15)
    return "%s принимает дар" % NAMES[id]

func propose_trade(id: int) -> String:
    var other := state(id)
    if other["war"] or int(other["relation"]) < 10:
        return "%s отказывается торговать" % NAMES[id]
    other["trade"] = true
    return "Торговый договор заключён: +4 золота"

func propose_alliance(id: int) -> String:
    var other := state(id)
    if other["war"] or int(other["relation"]) < 50:
        return "Для союза нужны отношения от 50"
    other["ally"] = true
    return "%s теперь союзник" % NAMES[id]

func declare_war(id: int) -> String:
    var other := state(id)
    other["war"] = true
    other["trade"] = false
    other["ally"] = false
    other["relation"] = -100
    return "Война: %s" % NAMES[id]

func make_peace(world: Node, id: int) -> String:
    if not state(id)["war"]:
        return "Вы не воюете"
    if world.gold < 100:
        return "Мир стоит 100 золота"
    world.gold -= 100
    state(id)["war"] = false
    state(id)["relation"] = -30
    return "Заключён мир: %s" % NAMES[id]

# Sends the army to take a region next to your land.
func conquer(army: Node, region: int) -> String:
    var owner: int = owners[region]
    if owner == PLAYER or not borders(PLAYER, region):
        return "Можно идти только на соседнюю землю"
    if owner > 0 and not state(owner)["war"]:
        return "Сначала объявите войну"
    var troops: Array = army.soldiers()
    if troops.size() < 4:
        return "Нужно хотя бы 4 солдата"
    var defence := 3 if owner < 0 else maxi(4, int(state(owner)["power"]))
    var attack := troops.size() + troops.filter(func(f): return f.kind == "cavalry").size()
    var won := attack > defence
    var losses := mini(troops.size(), maxi(1, defence / (3 if won else 1)))
    for i in range(losses):
        army.fallen(troops[i])
    if not won:
        return "Поход отбит, потери: %d" % losses
    owners[region] = PLAYER
    if owner > 0:
        state(owner)["power"] = maxi(2, int(state(owner)["power"]) - 3)
    return "Земля захвачена, потери: %d" % losses

func income() -> Dictionary:
    var lands := regions(PLAYER) - 1
    var gold := lands * 3
    for other in states:
        if other["trade"]:
            gold += 4
    return {"gold": gold, "food": lands * 2}

# Rival states grow, quarrel, expand and react to you. Returns true on a raid.
func tick(world: Node) -> bool:
    ticks += 1
    news = ""
    var raid := false
    for id in range(1, 4):
        var other := state(id)
        if (ticks + id * 2) % 6 != 0:
            continue
        if regions(id) == 0:
            continue
        other["power"] = mini(30, int(other["power"]) + 1)
        if other["war"]:
            if rng.randf() < 0.5:
                raid = true
                news = "%s посылает отряд" % NAMES[id]
        else:
            var drift := 2 if other["trade"] else rng.randi_range(-4, 2)
            other["relation"] = clampi(int(other["relation"]) + drift, -100, 100)
            if int(other["relation"]) < -50 and rng.randf() < 0.35:
                news = declare_war(id)
        var targets: Array = []
        for region in range(owners.size()):
            if region != HOME and owners[region] != id and borders(id, region):
                var held: int = owners[region]
                if held < 0 or (held > 0 and held != id and int(other["power"]) > int(state(held)["power"]) + 4) or (held == PLAYER and other["war"]):
                    targets.append(region)
        if not targets.is_empty() and rng.randf() < 0.4:
            var region: int = targets[rng.randi_range(0, targets.size() - 1)]
            if owners[region] == PLAYER:
                news = "%s отнимает вашу землю" % NAMES[id]
            owners[region] = id
    return raid

# Harvests, fires and caravans, each with a real consequence.
func event(world: Node, forced: int = -1) -> String:
    var choice := forced if forced >= 0 else rng.randi_range(0, 3)
    match choice:
        0:
            world.food = maxi(0, world.food - 40)
            return "Неурожай: пропало 40 еды"
        1:
            world.food += 50
            return "Богатый урожай: +50 еды"
        2:
            var burnable: Array = world.buildings.filter(func(b): return is_instance_valid(b) and b.has_meta("player_built") and int(b.get_meta("level", 1)) > 1)
            var lost := mini(world.wood, 40)
            if burnable.is_empty():
                world.wood -= lost
                return "Пожар на складе: сгорело %d дерева" % lost
            var hit: Node = burnable[rng.randi_range(0, burnable.size() - 1)]
            hit.set_meta("level", int(hit.get_meta("level")) - 1)
            var pennant := hit.get_node_or_null("Pennant%d" % (int(hit.get_meta("level")) - 1))
            if pennant != null:
                pennant.queue_free()
            return "Пожар: постройка потеряла уровень"
        _:
            world.gold += 40
            return "Прошёл торговый караван: +40 золота"

func export_state() -> Dictionary:
    return {"owners": owners.duplicate(), "states": states.duplicate(true), "ticks": ticks, "rng": str(rng.state)}

func import_state(saved: Dictionary) -> void:
    var map: Array = saved.get("owners", [])
    var others: Array = saved.get("states", [])
    if map.size() != SIZE * SIZE or others.size() != 3:
        return
    owners = map.map(func(value): return clampi(int(value), -1, 3))
    states = []
    for entry in others:
        states.append({"relation": int(entry.get("relation", 0)), "power": int(entry.get("power", 5)),
            "trade": bool(entry.get("trade", false)), "ally": bool(entry.get("ally", false)), "war": bool(entry.get("war", false))})
    ticks = int(saved.get("ticks", 0))
    rng.state = int(str(saved.get("rng", rng.state)))
