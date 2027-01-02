extends RefCounted
# What sets the seven bosses apart: colour, strength, attacks, helpers.

const LIST := {
	"ashen": {"colour": Color(1.0, 0.36, 0.05), "health": 1.0, "minions": ["hound", "hound"], "pattern": "",
		"phases": ["Пламя клинка", "Пробуждение пепла", "Небесный огонь"]},
	"frost": {"colour": Color(0.45, 0.82, 1.0), "health": 1.05, "minions": ["hound", "hound"], "pattern": "ring",
		"phases": ["Ледяной клинок", "Кольцо мороза", "Вечная зима"]},
	"forest": {"colour": Color(0.3, 1.0, 0.35), "health": 1.1, "minions": ["brute"], "pattern": "line",
		"phases": ["Удар посоха", "Живые корни", "Гнев леса"]},
	"sky": {"colour": Color(0.4, 0.75, 1.0), "health": 1.15, "minions": ["wisp", "wisp"], "pattern": "cross",
		"phases": ["Дыхание бури", "Крест молний", "Небесный шторм"]},
	"swamp": {"colour": Color(0.6, 1.0, 0.15), "health": 1.1, "minions": ["hound", "wisp"], "pattern": "pools",
		"phases": ["Коса топи", "Ядовитые лужи", "Гнилой прилив"]},
	"crystal": {"colour": Color(0.75, 0.35, 1.0), "health": 1.2, "minions": ["brute"], "pattern": "star",
		"phases": ["Каменный кулак", "Разлом кристаллов", "Звездопад"]},
	"dark": {"colour": Color(0.65, 0.2, 1.0), "health": 1.25, "minions": ["wisp", "hound"], "pattern": "spiral",
		"phases": ["Клинок бездны", "Чёрная спираль", "Падение тьмы"]},
}

# The places a boss's own attack strikes.
static func pattern(kind: String, here: Vector2, hero: Vector2, turn: int) -> Array:
	var points: Array = []
	var toward := (hero - here).normalized() if hero.distance_to(here) > 0.1 else Vector2.DOWN
	match kind:
		"ring": # around the boss, with gaps to slip through
			for i in range(8):
				points.append(here + Vector2.from_angle(i * TAU / 8.0 + turn * 0.4) * 9.0)
		"line": # roots running at the hero
			for i in range(1, 6):
				points.append(here + toward * i * 4.5)
		"cross":
			for i in range(4):
				for k in [6.0, 11.0]:
					points.append(here + Vector2.from_angle(i * PI / 2.0 + turn * 0.5) * k)
		"pools": # around the hero
			for i in range(4):
				points.append(hero + Vector2.from_angle(i * TAU / 4.0 + turn) * 5.5)
		"star":
			for i in range(5):
				for k in [7.0, 12.5]:
					points.append(here + Vector2.from_angle(i * TAU / 5.0 + turn * 0.3) * k)
		"spiral":
			for i in range(9):
				points.append(here + Vector2.from_angle(i * 0.75 + turn) * (4.0 + i * 1.4))
	return points
