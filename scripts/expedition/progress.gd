extends RefCounted
# What the empire has researched, discovered and conquered. Saved on its own, so
# a broken save here never touches the village save.

const REGIONS = preload("res://scripts/expedition/regions.gd")
const SAVE_CODEC = preload("res://scripts/npc_save_codec.gd")
const SAVE_ID := "expedition"
const SAVE_ROLE := "progress"
const RESEARCH_COST := {"gold": 120, "food": 60}
const FIRST_REWARD := {"gold": 300, "stone": 150}
const REPEAT_REWARD := {"gold": 100, "stone": 50}
const DAMAGE_BONUS := 1.15 # "Obsidian tempering", unlocked by the Heart of the Volcano

var researched: Array = []
var discovered: Array = []
var artifacts: Array = []
var victories := 0
var altars: Array = []
var lore: Array = []
var chests: Array = []
var owed := {} # rewards not yet carried home
var position: Variant = null # [x, z] in global metres

func load_state() -> void:
	var state := SAVE_CODEC.load(SAVE_ID, SAVE_ROLE)
	researched = state.get("researched", []).filter(func(id): return id is String)
	discovered = state.get("discovered", []).filter(func(id): return id is String)
	artifacts = state.get("artifacts", []).filter(func(id): return id is String)
	victories = maxi(0, int(state.get("victories", 0)))
	altars = state.get("altars", []).filter(func(id): return id is String)
	lore = state.get("lore", []).filter(func(id): return id is String)
	chests = state.get("chests", []).filter(func(id): return id is String)
	owed = {}
	for resource in state.get("owed", {}):
		if resource in ["gold", "wood", "food", "stone"]:
			owed[resource] = maxi(0, int(state["owed"][resource]))
	var at: Variant = state.get("position")
	position = at if at is Array and at.size() == 2 else null

func save_state() -> bool:
	return SAVE_CODEC.save(SAVE_ID, SAVE_ROLE, {"researched": researched, "discovered": discovered,
		"artifacts": artifacts, "victories": victories, "altars": altars, "lore": lore, "chests": chests, "owed": owed, "position": position})

func discover(index: int) -> bool:
	if index == REGIONS.HOME or discovered.has(REGIONS.LIST[index]["id"]):
		return false
	discovered.append(REGIONS.LIST[index]["id"])
	save_state()
	return true

func damage_scale() -> float:
	return DAMAGE_BONUS if artifacts.has("ashen") else 1.0

func claim_victory(id: String) -> Dictionary:
	var first := not artifacts.has(id)
	if first:
		artifacts.append(id)
	victories += 1
	var reward: Dictionary = (FIRST_REWARD if first else REPEAT_REWARD).duplicate()
	for resource in reward:
		owed[resource] = int(owed.get(resource, 0)) + int(reward[resource])
	save_state()
	return {"first": first, "resources": reward}
