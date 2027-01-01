extends RefCounted
# Technologies studied at a school; each one changes a real number in the game.

const ECONOMY = preload("res://scripts/economy.gd")
const TECHS := {
    "rotation": {"title": "Севооборот", "effect": "фермы +2 еды", "gold": 60, "points": 12},
    "saws": {"title": "Водяные пилы", "effect": "лесопилки +2 дерева", "gold": 60, "points": 12},
    "masonry": {"title": "Каменная кладка", "effect": "стены прочнее в 1,5 раза", "gold": 80, "points": 16},
    "drill": {"title": "Строевая подготовка", "effect": "урон солдат +25%", "gold": 120, "points": 20},
    "bows": {"title": "Длинные луки", "effect": "башни стреляют дальше", "gold": 90, "points": 16},
}
const BONUSES := {"rotation": ["farm", "food", 2], "saws": ["sawmill", "wood", 2]}

var done: Array = []
var current := ""
var progress := 0

func start(world: Node, id: String) -> String:
    if done.has(id):
        return "Уже изучено"
    if not current.is_empty():
        return "Сейчас изучается: " + str(TECHS[current]["title"])
    if not world.buildings.any(func(b): return is_instance_valid(b) and ECONOMY.kind_of(b) == "school"):
        return "Сначала постройте школу"
    var cost := {"gold": int(TECHS[id]["gold"])}
    var short: String = ECONOMY.shortfall(world._stock(), cost)
    if not short.is_empty():
        return "Не хватает: " + short
    world._pay(cost)
    world._update_hud()
    current = id
    progress = 0
    return "Изучаем: " + str(TECHS[id]["title"])

# Every school level gives one point a tick. Returns a technology just finished.
func tick(buildings: Array) -> String:
    if current.is_empty():
        return ""
    for building in buildings:
        if is_instance_valid(building) and ECONOMY.kind_of(building) == "school":
            progress += 2 * ECONOMY.level_of(building)
    if progress < int(TECHS[current]["points"]):
        return ""
    var finished := current
    done.append(current)
    current = ""
    progress = 0
    return finished

# Extra production from what has been learned.
func bonus(buildings: Array) -> Dictionary:
    var total := {}
    for id in BONUSES:
        if not done.has(id):
            continue
        var rule: Array = BONUSES[id]
        for building in buildings:
            if is_instance_valid(building) and ECONOMY.kind_of(building) == rule[0]:
                total[rule[1]] = int(total.get(rule[1], 0)) + int(rule[2])
    return total

func export_state() -> Dictionary:
    return {"done": done.duplicate(), "current": current, "progress": progress}

func import_state(state: Dictionary) -> void:
    done = state.get("done", []).filter(func(id): return TECHS.has(id))
    current = str(state.get("current", ""))
    if not TECHS.has(current):
        current = ""
    progress = maxi(0, int(state.get("progress", 0)))
