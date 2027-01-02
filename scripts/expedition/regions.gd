extends RefCounted
# The map of the 100 x 100 km world: home lands in the middle, seven regions
# around them, each with a boss. Only the Ashen Lands have weather and creatures.

const HALF := 50000.0 # metres from the centre to each edge
const HOME_RADIUS := 450.0 # green country around the village, then the biomes
const HOME := -1
const LIST := [
	{"id": "ashen", "title": "Пепельные земли", "boss": "Пепельный Владыка", "reward": "Сердце Вулкана", "ready": true,
		"colour": Color(0.23, 0.2, 0.19), "high": Color(0.36, 0.25, 0.2), "height": 9.0, "ridge": 0.6},
	{"id": "frost", "title": "Вечная мерзлота", "boss": "Ледяной Король", "reward": "Кристалл Вечности", "ready": true,
		"colour": Color(0.6, 0.69, 0.82), "high": Color(0.8, 0.86, 0.95), "height": 14.0, "ridge": 0.3},
	{"id": "forest", "title": "Проклятый лес", "boss": "Древний Страж", "reward": "Семя Древней Жизни", "ready": true,
		"colour": Color(0.09, 0.16, 0.11), "high": Color(0.18, 0.28, 0.16), "height": 7.0, "ridge": 0.1},
	{"id": "sky", "title": "Небесные острова", "boss": "Небесный Дракон", "reward": "Небесное Ядро", "ready": true,
		"colour": Color(0.36, 0.52, 0.34), "high": Color(0.66, 0.7, 0.76), "height": 26.0, "ridge": 0.8},
	{"id": "swamp", "title": "Мёртвые болота", "boss": "Владыка Болот", "reward": "Сердце Болота", "ready": true,
		"colour": Color(0.17, 0.2, 0.11), "high": Color(0.28, 0.29, 0.18), "height": 2.0, "ridge": 0.0},
	{"id": "crystal", "title": "Кристальные глубины", "boss": "Кристальный Титан", "reward": "Ядро Титана", "ready": true,
		"colour": Color(0.1, 0.13, 0.3), "high": Color(0.22, 0.34, 0.6), "height": 18.0, "ridge": 0.9},
	{"id": "dark", "title": "Земли Вечной Тьмы", "boss": "Владыка Бездны", "reward": "Артефакт Бездны", "ready": true,
		"colour": Color(0.08, 0.07, 0.11), "high": Color(0.18, 0.12, 0.24), "height": 16.0, "ridge": 0.7},
]

static func sector() -> float:
	return TAU / LIST.size()

# The middle direction of a region; the first one lies to the north (-z).
static func direction(index: int) -> Vector2:
	return Vector2.from_angle(-PI / 2.0 + index * sector())

static func point(index: int, distance: float) -> Vector2:
	return direction(index) * distance

static func index_at(x: float, z: float) -> int:
	if Vector2(x, z).length() < HOME_RADIUS:
		return HOME
	var turn := wrapf(atan2(z, x) + PI / 2.0 + sector() / 2.0, 0.0, TAU)
	return int(turn / sector()) % LIST.size()

static func title(index: int) -> String:
	return "Родные земли" if index == HOME else str(LIST[index]["title"])
