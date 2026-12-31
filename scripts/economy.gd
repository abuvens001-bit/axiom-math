extends RefCounted
# What can be built, what it costs and what the village earns every tick.

const TICK_SECONDS := 10.0
const NAMES := {"gold": "золота", "wood": "дерева", "food": "еды", "stone": "камня"}
const KINDS := {
    "house": {"title": "Дом", "building": "Timber House", "model": "cottage", "cost": {"wood": 60}, "yield": {"gold": 1}},
    "farm": {"title": "Ферма", "building": "Wheat Farm", "cost": {"wood": 40}, "yield": {"food": 6}},
    "sawmill": {"title": "Лесопилка", "building": "Sawmill", "cost": {"wood": 30, "stone": 20}, "yield": {"wood": 5}},
    "quarry": {"title": "Каменоломня", "building": "Quarry Camp", "cost": {"wood": 60}, "yield": {"stone": 4}},
    "market": {"title": "Рынок", "building": "Market Hall", "cost": {"wood": 80, "stone": 40}, "yield": {"gold": 8}},
    "barracks": {"title": "Казармы", "building": "Barracks", "cost": {"wood": 100, "stone": 60, "gold": 80}, "yield": {}},
    "fort": {"title": "Крепость", "building": "Timber Fort", "cost": {"wood": 150, "stone": 200, "gold": 150}, "yield": {}},
}

# The starting village works too; other buildings are recognised by their kind.
static func kind_of(building: Node) -> String:
    if building.has_meta("kind"):
        return str(building.get_meta("kind"))
    var title := str(building.get("building_name"))
    if title.contains("Farm"):
        return "farm"
    if title.contains("Market"):
        return "market"
    return "house" if not str(building.get("model_id")).is_empty() else ""

static func missing(stock: Dictionary, kind: String) -> String:
    var parts: Array[String] = []
    for resource in KINDS[kind]["cost"]:
        var short: int = int(KINDS[kind]["cost"][resource]) - int(stock[resource])
        if short > 0:
            parts.append("%d %s" % [short, NAMES[resource]])
    return ", ".join(parts)

static func price(kind: String) -> String:
    var parts: Array[String] = []
    for resource in KINDS[kind]["cost"]:
        parts.append("%d %s" % [KINDS[kind]["cost"][resource], NAMES[resource]])
    return ", ".join(parts)

# Net change for one tick: production minus what the residents eat.
static func income(buildings: Array, residents: int) -> Dictionary:
    var total := {"gold": 0, "wood": 0, "food": -int(ceil(residents / 2.0)), "stone": 0}
    for building in buildings:
        if not is_instance_valid(building):
            continue
        var kind := kind_of(building)
        if KINDS.has(kind):
            for resource in KINDS[kind]["yield"]:
                total[resource] += int(KINDS[kind]["yield"][resource])
    return total
