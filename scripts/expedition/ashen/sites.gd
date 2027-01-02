extends Node3D
# The places of the Ashen Lands and the road to the Ash Lord: read the memory
# stones, take the three altars from their guards, then face him.

const PROPS = preload("res://scripts/expedition/ashen/props.gd")
const USE_TIME := 2.0
const CHEST_GOLD := 80
const ORE_STONE := 25
const LORE := {
	"lore_village": "Камень памяти I: «Здесь жили кузнецы. Они добывали огонь из горы, пока гора не ответила».",
	"lore_tower": "Камень памяти II: «Их старейшина спустился в жерло и вернулся Владыкой. Пепел стал его войском».",
	"lore_bones": "Камень памяти III: «Три алтаря держат его сон. Зажги их, и он выйдет на бой смертным».",
}
const ALTARS := ["altar_west", "altar_east", "altar_north"]
# Offsets from the arena, in metres (-z is north, towards the volcano).
const PLACES := [
	{"id": "altar_west", "kind": "altar", "at": Vector2(-210, 70), "title": "Западный алтарь"},
	{"id": "altar_east", "kind": "altar", "at": Vector2(220, 40), "title": "Восточный алтарь"},
	{"id": "altar_north", "kind": "altar", "at": Vector2(20, -230), "title": "Северный алтарь"},
	{"id": "lore_village", "kind": "lore", "at": Vector2(-120, 190), "title": "Камень у сожжённой деревни"},
	{"id": "lore_tower", "kind": "lore", "at": Vector2(160, 190), "title": "Камень у дозорной башни"},
	{"id": "lore_bones", "kind": "lore", "at": Vector2(-150, -110), "title": "Камень среди костей"},
	{"id": "village", "kind": "village", "at": Vector2(-140, 215), "title": "Сожжённая деревня"},
	{"id": "tower", "kind": "tower", "at": Vector2(185, 180), "title": "Дозорная башня"},
	{"id": "gate", "kind": "gate", "at": Vector2(0, 62), "title": "Древние ворота"},
	{"id": "city", "kind": "city", "at": Vector2(78, 205), "title": "Руины старого города"},
	{"id": "graveyard", "kind": "bones", "at": Vector2(-175, -125), "title": "Кладбище зверей"},
	{"id": "chest_village", "kind": "chest", "at": Vector2(-150, 232), "title": "Тайник кузнецов"},
	{"id": "chest_tower", "kind": "chest", "at": Vector2(198, 192), "title": "Сундук дозорных"},
	{"id": "chest_bones", "kind": "chest", "at": Vector2(-195, -140), "title": "Добыча охотника"},
	{"id": "ore_south", "kind": "ore", "at": Vector2(75, 230), "title": "Обсидиановая жила"},
	{"id": "ore_west", "kind": "ore", "at": Vector2(-260, -20), "title": "Обсидиановая жила"},
	{"id": "ore_east", "kind": "ore", "at": Vector2(170, -150), "title": "Обсидиановая жила"},
]

var arena := Vector2.ZERO
var list: Array = [] # PLACES with global positions and their scene nodes
var using := ""
var held := 0.0
var mined: Array = [] # veins emptied on this expedition

static func flat_spots(arena_at: Vector2) -> Array:
	var room := {"altar": 17.0, "village": 17.0, "city": 19.0, "gate": 10.0}
	return PLACES.map(func(p): return [arena_at + (p["at"] as Vector2), float(room.get(p["kind"], 7.0))])

func setup(arena_at: Vector2, progress) -> void:
	arena = arena_at
	for place in PLACES:
		var node := Node3D.new()
		add_child(node)
		var entry: Dictionary = place.duplicate()
		entry["global"] = arena_at + (place["at"] as Vector2)
		entry["node"] = node
		match str(place["kind"]):
			"altar":
				entry["flames"] = PROPS.altar(node)
				var camp := Node3D.new()
				node.add_child(camp)
				PROPS.war_camp(camp)
				entry["camp"] = camp
			"lore":
				PROPS.lore_stone(node)
			"village":
				for i in range(4):
					var at := Vector3(cos(i * TAU / 4.0 + 0.5) * 11.0, 0, sin(i * TAU / 4.0 + 0.5) * 11.0)
					PROPS.house(node, at, -i * TAU / 4.0 - 2.1)
			"gate":
				PROPS.gate(node)
			"city":
				PROPS.city(node)
			"tower":
				PROPS.watchtower(node)
			"bones":
				for i in range(4):
					PROPS.bones(node, Vector3(cos(i * 1.7) * 7.0, 0, sin(i * 1.7) * 7.0), i * 1.3)
			"chest":
				entry["lid"] = PROPS.chest(node)
			"ore":
				entry["crystals"] = PROPS.obsidian(node)
		# Join what never moves; lit flames, camps, lids and crystals stay whole.
		for part in ["flames", "camp", "crystals", "lid"]:
			if entry.has(part):
				PROPS.merge(entry[part])
		PROPS.merge(node, [entry.get("flames"), entry.get("camp"), entry.get("crystals"), entry.get("lid")])
		list.append(entry)
	refresh(progress)

func refresh(progress) -> void:
	for entry in list:
		if entry["kind"] == "altar":
			var lit: bool = progress.altars.has(entry["id"])
			entry["flames"].visible = lit
			entry["camp"].visible = not lit
		elif entry["kind"] == "chest":
			entry["lid"].rotation.x = 1.9 if progress.chests.has(entry["id"]) else 0.0
		elif entry["kind"] == "ore":
			entry["crystals"].visible = not mined.has(entry["id"])

func get_entry(id: String) -> Dictionary:
	for entry in list:
		if entry["id"] == id:
			return entry
	return {}

# Can the hero still do something here?
func open(entry: Dictionary, progress) -> bool:
	match str(entry["kind"]):
		"altar": return not progress.altars.has(entry["id"])
		"lore": return not progress.lore.has(entry["id"])
		"chest": return not progress.chests.has(entry["id"])
		"ore": return not mined.has(entry["id"])
	return false

# Holding still next to a place uses it. Returns what happened, if anything.
func use(delta: float, hero: Vector2, guarded: bool, progress) -> Dictionary:
	for entry in list:
		var reach := 6.5 if entry["kind"] == "altar" else 3.5
		if not open(entry, progress) or hero.distance_to(entry["global"]) > reach:
			continue
		if entry["kind"] == "altar" and guarded:
			return {"blocked": "Сначала одолейте стражу алтаря"}
		if using != entry["id"]:
			using = entry["id"]
			held = 0.0
		held += delta
		if held < USE_TIME and entry["kind"] != "lore":
			return {"progress": held / USE_TIME, "title": entry["title"]}
		using = ""
		var result := {"done": entry["kind"], "id": entry["id"], "title": entry["title"]}
		match str(entry["kind"]):
			"altar": progress.altars.append(entry["id"])
			"lore":
				progress.lore.append(entry["id"])
				result["text"] = LORE[entry["id"]]
			"chest":
				progress.chests.append(entry["id"])
				progress.owed["gold"] = int(progress.owed.get("gold", 0)) + CHEST_GOLD
				result["text"] = "+%d золота для деревни" % CHEST_GOLD
			"ore":
				mined.append(entry["id"])
				progress.owed["stone"] = int(progress.owed.get("stone", 0)) + ORE_STONE
				result["text"] = "Обсидиан добыт: +%d камня" % ORE_STONE
		progress.save_state()
		refresh(progress)
		return result
	using = ""
	return {}

static func altars_lit(progress) -> int:
	return ALTARS.filter(func(id): return progress.altars.has(id)).size()

# The next thing to do and where it is.
func quest(progress) -> Dictionary:
	if progress.artifacts.has("ashen"):
		return {"text": "Регион покорён. Повторный вызов: войдите в арену.", "target": arena}
	for id in ALTARS:
		if not progress.altars.has(id):
			return {"text": "Зажгите алтари: %d из 3" % altars_lit(progress), "target": get_entry(id)["global"]}
	return {"text": "Алтари горят. Сразитесь с Пепельным Владыкой.", "target": arena}

func place(origin: Vector2i, height: Callable) -> void:
	for entry in list:
		var at: Vector2 = entry["global"]
		var local := at - Vector2(origin)
		entry["node"].position = Vector3(local.x, height.call(at.x, at.y), local.y)
		entry["node"].visible = local.length() < 420.0

# Circles the hero cannot walk through: walls of the built places.
func obstacles() -> Array:
	var found: Array = []
	var add := func(entry: Dictionary, offset: Vector2, radius: float): found.append({"at": (entry["global"] as Vector2) + offset, "radius": radius})
	for entry in list:
		match str(entry["kind"]):
			"village":
				for i in range(4):
					add.call(entry, Vector2.from_angle(i * TAU / 4.0 + 0.5) * 11.0, 3.6)
			"city":
				for offset in [Vector2(-10, -6), Vector2(9, -9), Vector2(12, 7)]:
					add.call(entry, offset, 3.8)
			"tower":
				add.call(entry, Vector2.ZERO, 3.4)
			"gate":
				for side in [-1.0, 1.0]:
					add.call(entry, Vector2(side * 5.6, 0), 1.7)
					add.call(entry, Vector2(side * 7.8, 2), 0.8)
					add.call(entry, Vector2(side * 7.8, -2), 0.8)
	return found
