extends RefCounted
class_name NpcConversation

var rng := RandomNumberGenerator.new()
var recent_topics: Dictionary = {}

const TOPICS := {
    "work_garden": {
        "topic": "урожае",
        "openers": ["Почва сегодня мягче, чем вчера. Надеюсь, дождь не испортит грядки.", "На дальних грядках появились новые ростки. Ты уже видел?", "Если закончить до вечера, успеем проверить старые семена."],
        "replies": ["Я заметил это по дороге. Надо будет проверить вместе.", "Хорошая новость. В деревне сейчас каждый запас важен.", "Согласен. Только бы погода не переменилась."]
    },
    "work_woodyard": {
        "topic": "дровах",
        "openers": ["В лесу сегодня необычно тихо. Даже птиц почти не слышно.", "Нужно беречь сухие брёвна, сырых осталось слишком много.", "Я нашёл удобное место для новых поленьев."],
        "replies": ["Тогда после работы покажешь мне это место.", "Верно. Зимой такая ошибка дорого обходится.", "Я как раз хотел обсудить, как лучше сложить запас."]
    },
    "work_schoolyard": {
        "topic": "занятиях",
        "openers": ["Сегодня у детей столько вопросов, что я не успеваю отвечать.", "Я придумал новую игру, чтобы учиться считать было веселее.", "Ты помнишь, кто первым заметил следы у старой дороги?"],
        "replies": ["Любопытство — хорошая вещь. Главное, чтобы они были осторожны.", "Покажешь потом? Может, и взрослым пригодится.", "Кажется, это был кто-то из дозора."]
    },
    "work_watchtower": {
        "topic": "дозоре",
        "openers": ["С башни видна тропа за холмом. Сегодня там кто-то проходил.", "На востоке небо темнеет. Стоит предупредить остальных.", "Дозор спокойный, но я бы не терял бдительность."],
        "replies": ["Я проверю восточную тропу после смены.", "Хорошо, передам тем, кто у ворот.", "Спокойствие не повод отвлекаться."]
    },
    "work_training_yard": {
        "topic": "тренировке",
        "openers": ["Сегодняшняя тренировка показала, где у нас слабое место.", "Сила помогает не всегда. Важнее вовремя заметить движение.", "Надо чаще тренироваться парами, а не поодиночке."],
        "replies": ["Согласен. В настоящем деле важна слаженность.", "Я тоже это заметил. Завтра попробуем иначе.", "Хорошая мысль. Я поговорю с командиром."]
    },
    "meal_hall": {
        "topic": "еде",
        "openers": ["Сегодня в зале пахнет свежим хлебом. Давно такого не было.", "Как думаешь, запасов хватит до следующего сбора?", "За общим столом новости всегда расходятся быстрее."],
        "replies": ["Надеюсь. Надо только не забыть помочь кладовщику.", "Если каждый внесёт свою часть, справимся.", "Здесь хотя бы можно спокойно поговорить."]
    },
    "village_square": {
        "topic": "деревне",
        "openers": ["Ты заметил, как изменился двор возле колодца?", "Давно мы не собирались все вместе на площади.", "Слышал, путник рассказывал о дороге за рекой."],
        "replies": ["Да, деревня понемногу становится уютнее.", "Может, вечером устроим общий сбор?", "Интересно, что там происходит. Надо расспросить его."]
    },
    "default": {
        "topic": "повседневных делах",
        "openers": ["Как у тебя сегодня идут дела?", "Кажется, сегодня в деревне всё немного иначе.", "Я хотел спросить, что ты думаешь о последних событиях."],
        "replies": ["По-разному. Но день ещё не закончился.", "Я тоже это заметил. Посмотрим, что будет дальше.", "Хорошо, что можно иногда обсудить это с кем-то."]
    }
}

const EVENT_LINES := {
    "neighbor_needs_help": ["Соседям сейчас нужна помощь. Не стоит делать вид, что мы этого не заметили.", "Может, после разговора зайдём к соседям?"],
    "weather_bad": ["Погода портится. Лучше закончить дела и укрыться.", "Надеюсь, крыши выдержат этот ветер."],
    "family_separated": ["Семья давно не собиралась вместе. Это меня тревожит.", "Надо помочь им встретиться до вечера."],
    "supplies_low": ["Припасы заканчиваются быстрее, чем хотелось бы.", "Пожалуй, придётся экономнее расходовать запасы."]
}

func _init(seed_value: int = 0) -> void:
    if seed_value == 0:
        rng.randomize()
    else:
        rng.seed = seed_value

func create_exchange(a: Node, b: Node, context: Dictionary) -> Dictionary:
    if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
        return {}
    var brain_a: Variant = a.get("brain")
    var brain_b: Variant = b.get("brain")
    if brain_a == null or brain_b == null:
        return {}
    var poi := str(a.get("current_poi_id"))
    if poi.is_empty() or poi != str(b.get("current_poi_id")):
        poi = str(context.get("poi_id", "default"))
    var data: Dictionary = TOPICS.get(poi, TOPICS["default"])
    var event := str(context.get("event", "daily_routine"))
    var relationship := float(brain_a.get_relationship(str(b.get("npc_id"))))
    var opener: String
    var reply: String
    if rng.randf() < 0.24 and EVENT_LINES.has(event):
        var event_lines: Array = EVENT_LINES[event]
        opener = str(event_lines[rng.randi_range(0, event_lines.size() - 1)])
        reply = str(data["replies"][rng.randi_range(0, data["replies"].size() - 1)])
    else:
        var openers: Array = data["openers"]
        var replies: Array = data["replies"]
        opener = str(openers[rng.randi_range(0, openers.size() - 1)])
        reply = str(replies[rng.randi_range(0, replies.size() - 1)])
    var sociability := (float(brain_a.personality.get("sociability", 0.5)) + float(brain_b.personality.get("sociability", 0.5))) * 0.5
    if relationship < -0.35 and float(brain_a.stress) > 0.45:
        reply = "Не уверен, что сейчас подходящее время для разговора."
    elif sociability < 0.32 and rng.randf() < 0.55:
        reply = "Пожалуй, мне пора возвращаться к своим делам."
    elif relationship > 0.45 and rng.randf() < 0.35:
        reply = "Хорошо, что мы можем обсудить это без спешки."
    return {
        "speaker_line": opener,
        "listener_line": reply,
        "topic": str(data["topic"]),
        "tense": relationship < -0.35 and float(brain_a.stress) > 0.45
    }
