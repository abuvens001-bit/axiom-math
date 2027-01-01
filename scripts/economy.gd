extends RefCounted
# What can be built, what it costs and what the village earns every tick.

const TICK_SECONDS := 10.0
# Population: the starting families, plus places in every house the player builds.
const STARTING_RESIDENTS := 5
const HOUSEHOLD := 2
const MAX_RESIDENTS := 30 # every resident is a full NPC, so phones set the limit
const FOOD_TO_SETTLE := 30
# Storage limit of each resource, raised by warehouses.
const BASE_CAPACITY := 500
const WAREHOUSE_CAPACITY := 300
const MAX_LEVEL := 3
# What a newcomer does at each kind of workplace.
const JOBS := {"farm": "tend_crops", "sawmill": "gather_and_cut_wood", "quarry": "quarry_stone", "market": "trade_goods"}
const NAMES := {"gold": "золота", "wood": "дерева", "food": "еды", "stone": "камня"}
const KINDS := {
    "house": {"title": "Дом", "building": "Timber House", "model": "cottage", "cost": {"wood": 60}, "yield": {"gold": 1}},
    "farm": {"title": "Ферма", "building": "Wheat Farm", "cost": {"wood": 40}, "yield": {"food": 6}},
    "sawmill": {"title": "Лесопилка", "building": "Sawmill", "cost": {"wood": 30, "stone": 20}, "yield": {"wood": 5}},
    "quarry": {"title": "Каменоломня", "building": "Quarry Camp", "cost": {"wood": 60}, "yield": {"stone": 4}},
    "market": {"title": "Рынок", "building": "Market Hall", "cost": {"wood": 80, "stone": 40}, "yield": {"gold": 8}},
    "warehouse": {"title": "Склад", "building": "Warehouse", "cost": {"wood": 70, "stone": 30}, "yield": {}},
    "watchtower": {"title": "Сторожевая башня", "building": "Watchtower", "cost": {"wood": 60, "stone": 50}, "yield": {}},
    "wall": {"title": "Стена", "building": "Stone Wall", "cost": {"stone": 20}, "yield": {}},
    "gate": {"title": "Ворота", "building": "Gatehouse", "cost": {"wood": 40, "stone": 20}, "yield": {}},
    "church": {"title": "Церковь", "building": "Church", "cost": {"wood": 80, "stone": 80, "gold": 40}, "yield": {}},
    "school": {"title": "Школа", "building": "School House", "cost": {"wood": 70, "stone": 40, "gold": 40}, "yield": {}},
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
    return shortfall(stock, KINDS[kind]["cost"])

static func shortfall(stock: Dictionary, cost: Dictionary) -> String:
    var parts: Array[String] = []
    for resource in cost:
        var short: int = int(cost[resource]) - int(stock[resource])
        if short > 0:
            parts.append("%d %s" % [short, NAMES[resource]])
    return ", ".join(parts)

static func price(kind: String) -> String:
    var parts: Array[String] = []
    for resource in KINDS[kind]["cost"]:
        parts.append("%d %s" % [KINDS[kind]["cost"][resource], NAMES[resource]])
    return ", ".join(parts)

# Net change for one tick: production minus what the residents eat.
static func income(buildings: Array, residents: int, bonus: Dictionary = {}) -> Dictionary:
    var total := {"gold": 0, "wood": 0, "food": -int(ceil(residents / 2.0)), "stone": 0}
    for building in buildings:
        if not is_instance_valid(building):
            continue
        var kind := kind_of(building)
        if KINDS.has(kind):
            for resource in KINDS[kind]["yield"]:
                total[resource] += int(KINDS[kind]["yield"][resource]) * level_of(building)
    for resource in bonus:
        total[resource] += int(bonus[resource])
    return total

static func level_of(building: Node) -> int:
    return clampi(int(building.get_meta("level", 1)), 1, MAX_LEVEL)

# Barracks and forts do nothing yet, so there is nothing to improve in them.
static func upgradable(kind: String) -> bool:
    return kind in ["house", "farm", "sawmill", "quarry", "market", "warehouse", "watchtower", "school"]

static func upgrade_cost(kind: String, level: int) -> Dictionary:
    var cost := {}
    for resource in KINDS[kind]["cost"]:
        cost[resource] = int(KINDS[kind]["cost"][resource]) * level
    return cost

static func capacity(buildings: Array) -> int:
    var total := BASE_CAPACITY
    for building in buildings:
        if is_instance_valid(building) and kind_of(building) == "warehouse":
            total += WAREHOUSE_CAPACITY * level_of(building)
    return total

# How many residents the village can house.
static func housing(buildings: Array) -> int:
    var total := STARTING_RESIDENTS
    for building in buildings:
        if is_instance_valid(building) and building.has_meta("player_built") and kind_of(building) == "house":
            total += HOUSEHOLD + level_of(building) - 1
    return mini(total, MAX_RESIDENTS)

# Production fills the store up to its limit; anything already above it stays.
static func stored(value: int, change: int, limit: int) -> int:
    if change > 0:
        return maxi(value, mini(value + change, limit))
    return maxi(0, value + change)
