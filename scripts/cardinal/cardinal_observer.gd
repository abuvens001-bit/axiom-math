extends RefCounted
# Reads the running world. It never changes anything.

const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const ECONOMY = preload("res://scripts/economy.gd")

static func capture(world: Node) -> Dictionary:
    if not is_instance_valid(world) or world.get("military") == null or world.get("realm") == null:
        return {"telemetry": "missing"}
    var army = world.military
    var soldiers: Array = army.soldiers()
    var hp := 0.0
    for soldier in soldiers:
        hp += soldier.health
    var towers := 0
    var walls := 0
    for building in world.buildings:
        if is_instance_valid(building):
            var kind: String = ECONOMY.kind_of(building)
            towers += 1 if kind == "watchtower" else 0
            walls += 1 if kind in ["wall", "gate"] else 0
    var wars: int = world.realm.states.filter(func(s): return s["war"]).size()
    return {
        "telemetry": "complete",
        "population": world.units.size(),
        "soldiers": soldiers.size(),
        "army_hp": hp,
        "army_dps": Policy.army_dps(soldiers),
        "towers": towers,
        "walls": walls,
        "defenders": soldiers.size() + towers * 2,
        "food": world.food,
        "gold": world.gold,
        "food_days": float(world.food) / maxf(1.0, ceil((world.units.size() + soldiers.size()) * 0.5)),
        "lands": world.realm.regions(0),
        "wars": wars,
        "under_attack": not army.attackers().is_empty(),
    }
