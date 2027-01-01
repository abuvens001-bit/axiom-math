extends RefCounted
# What CARDINAL can tell stories about, and how it invents new names and bosses.

# tier: the weakest village the story may happen to.
const ARCS := {
    "relief": {"title": "Караван помощи", "tier": "frail", "kind": "help", "appeal": 0.5},
    "refugees": {"title": "Беженцы у ворот", "tier": "frail", "kind": "people", "appeal": 0.5},
    "ruins": {"title": "Забытые руины", "tier": "frail", "kind": "discovery", "appeal": 0.65},
    "neighbours": {"title": "Новое поселение", "tier": "frail", "kind": "founding", "appeal": 0.6},
    "drought": {"title": "Засуха", "tier": "guarded", "kind": "hardship", "appeal": 0.4},
    "bandits": {"title": "Разбойничий стан", "tier": "guarded", "kind": "conflict", "appeal": 0.65},
    "darkness": {"title": "Пробуждение тьмы", "tier": "ready", "kind": "great", "appeal": 0.9},
}
const TIERS := ["frail", "guarded", "ready"]

const STARTS := ["Чёрн", "Пепел", "Мор", "Ост", "Ворон", "Гниль", "Туман", "Камен", "Волч", "Стыл"]
const ENDS := ["оград", "овище", "ый Брод", "ая Гряда", "оров", "ынь", "ый Лог", "ец"]
const BOSS_NAMES := ["Гхар", "Морвен", "Ульдрак", "Сивер", "Тарг", "Нокс", "Велор", "Крунт"]
const EPITHETS := ["Неспящий", "Пожиратель Жатвы", "из Глубины", "Расколотый", "Хранитель Пепла", "Безмолвный"]
const ORIGINS := ["спал под старым обелиском", "был запечатан первыми поселенцами", "поднялся из затопленной шахты", "пришёл вслед за долгой зимой"]
const FORMS := {
    "warden": {"title": "Страж", "scale": 2.4, "speed": 1.6, "horns": 2},
    "stalker": {"title": "Ловчий", "scale": 2.0, "speed": 2.6, "horns": 4},
    "colossus": {"title": "Колосс", "scale": 3.0, "speed": 1.2, "horns": 6},
}
# Each weakness names what hurts more once it has been discovered.
const WEAKNESSES := {
    "archer": "стрелы пробивают его кристалл",
    "cavalry": "удар конницы раскалывает его панцирь",
    "infantry": "пехота подрубает ему ноги",
}
const COLOURS := [Color(0.22, 0.12, 0.3), Color(0.3, 0.1, 0.08), Color(0.08, 0.2, 0.2), Color(0.16, 0.16, 0.18)]

static func pick(list: Array, rng: RandomNumberGenerator) -> Variant:
    return list[rng.randi_range(0, list.size() - 1)]

static func place_name(rng: RandomNumberGenerator) -> String:
    return str(pick(STARTS, rng)) + str(pick(ENDS, rng))

static func boss(rng: RandomNumberGenerator) -> Dictionary:
    var form := str(pick(FORMS.keys(), rng))
    var weakness := str(pick(WEAKNESSES.keys(), rng))
    var name := "%s %s" % [pick(BOSS_NAMES, rng), pick(EPITHETS, rng)]
    return {"name": name, "form": form, "weakness": weakness, "colour": rng.randi_range(0, COLOURS.size() - 1),
        "lore": "%s, древний %s, %s." % [name, str(FORMS[form]["title"]).to_lower(), pick(ORIGINS, rng)]}
