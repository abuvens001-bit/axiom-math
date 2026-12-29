extends RefCounted
class_name EconomyService

static func production_for(building_name: String) -> Dictionary:
    var name := building_name.to_lower()
    if name.contains("farm") or name.contains("orchard") or name.contains("coop") or name.contains("pig") or name.contains("dairy") or name.contains("fisher") or name.contains("fishing") or name.contains("herbal"):
        return {"food": 2, "gold": 0, "wood": 0, "stone": 0}
    if name.contains("lumber") or name.contains("woodcut") or name.contains("sawmill") or name.contains("forester") or name.contains("charcoal"):
        return {"food": 0, "gold": 0, "wood": 2, "stone": 0}
    if name.contains("quarry") or name.contains("mine") or name.contains("mason") or name.contains("granite") or name.contains("slate"):
        return {"food": 0, "gold": 0, "wood": 0, "stone": 2}
    if name.contains("market") or name.contains("merchant") or name.contains("brewery") or name.contains("inn") or name.contains("wharf"):
        return {"food": 0, "gold": 2, "wood": 0, "stone": 0}
    return {"food": 0, "gold": 1, "wood": 0, "stone": 0}

static func calculate_income(buildings: Array) -> Dictionary:
    var total := {"gold": 0, "wood": 0, "food": 0, "stone": 0}
    for building in buildings:
        if not is_instance_valid(building):
            continue
        var yield_data: Dictionary = production_for(str(building.building_name))
        for resource in total.keys():
            total[resource] += int(yield_data.get(resource, 0))
    return total
