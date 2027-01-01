extends RefCounted
class_name NpcConversation

# Offline, context-bounded conversation engine. Randomness changes phrasing and
# conversational direction; it never selects a topic unrelated to the world.
var rng := RandomNumberGenerator.new()
var pair_topic_history: Dictionary = {}

const TOPICS := {
    "work_garden": {"topic":"урожае", "openers":["Почва у дальних грядок стала мягче. Ты это заметил?","На рассаде появились новые листья. Надо проверить её вечером.","Если дождь не усилится, сегодня успеем закончить посадку."],"replies":["Да, но возле забора земля всё ещё сухая.","Я заметил. Только часть ростков выглядит слабее остальных.","Давай после смены посмотрим вместе."],"followups":["Может, попросим кого-нибудь принести воду?","Я могу проверить грядки после обеда.","Главное — не забыть сохранить семена на следующий сезон."]},
    "work_woodyard": {"topic":"запасе дров", "openers":["Сухих брёвен осталось меньше, чем я думал.","Вчерашние поленья уже можно переносить под навес.","У лесной тропы попадается много сырой древесины."],"replies":["Тогда надо отделить сухие от тех, что ещё не просохли.","Я помогу после того, как закончу свою часть.","Если сложить их плотнее, место ещё останется."],"followups":["Покажешь, где лучше устроить новый штабель?","Надо предупредить остальных, чтобы не тратили сухие дрова зря.","Договорились. Вернёмся к этому после работы."]},
    "work_schoolyard": {"topic":"занятиях", "openers":["Сегодня дети опять спорили, почему тени меняются в течение дня.","Я придумал задачу, которую можно решить прямо во дворе.","Один ученик заметил следы возле старой дороги."],"replies":["Хороший вопрос. На него не всегда сразу найдёшь ответ.","Попробуй дать им решить её вместе.","Следы? Надо спросить дозорных, не видели ли они кого-нибудь."],"followups":["Завтра можно устроить небольшое наблюдение.","Так они лучше запомнят, если сами всё проверят.","Я узнаю у дозора и потом расскажу."]},
    "work_watchtower": {"topic":"дозоре", "openers":["С башни сегодня хорошо видна дорога за холмом.","На востоке собираются тучи. Стоит предупредить деревню.","У ворот пока спокойно, но тропа выглядит непривычно пустой."],"replies":["Я проверю нижнюю тропу, когда сменюсь.","Согласен. Лучше подготовиться заранее.","Может, это просто погода, но проверка не помешает."],"followups":["Давай передадим наблюдения следующей смене.","Я сообщу командиру, если что-то изменится.","После смены расскажу, что удалось выяснить."]},
    "work_training_yard": {"topic":"тренировке", "openers":["Сегодня я понял, что слишком рано открываю левую сторону.","Одной силы мало — важно замечать движение напарника.","На следующей тренировке стоит поменять пары."],"replies":["Я тоже это заметил. Попробуй сначала держать дистанцию.","Верно. Слаженность важнее скорости.","Так каждый сможет увидеть разные ошибки."],"followups":["Давай проверим это на следующем занятии.","Я попрошу командира посмотреть со стороны.","Хорошо. Потом сравним, что получилось."]},
    "meal_hall": {"topic":"запасах и еде", "openers":["Сегодня хлеб получился лучше, чем вчера.","Как думаешь, припасов хватит до следующего сбора?","За общим столом всегда узнаёшь последние новости."],"replies":["Похоже, повар наконец нашёл нужную меру.","Если расходовать разумно, должно хватить.","Я слышал кое-что интересное от соседей."],"followups":["Можно завтра помочь с доставкой зерна.","Надо проверить кладовую, прежде чем делать выводы.","Расскажешь подробнее после ужина?"]},
    "village_square": {"topic":"жизни деревни", "openers":["Ты заметил, что возле колодца стало оживлённее?","Давно мы не собирались всей деревней.","Путник говорил, что дорога за рекой стала труднее."],"replies":["Да, люди стали чаще выходить на площадь.","Может, устроим общий сбор вечером?","Надо узнать, безопасно ли теперь идти той дорогой."],"followups":["Я могу помочь подготовить место.","Давай сначала спросим остальных, кто сможет прийти.","Если узнаешь что-то новое, расскажи мне."]},

    "home_mother": {"topic":"семье и домашнем хозяйстве", "openers":["Дома сегодня было особенно много дел. Хорошо, что всё успели.","Я думаю, нам стоит чаще собираться всей семьёй.","В последнее время я редко успеваю спокойно отдохнуть дома."],"replies":["Можно распределить обязанности, чтобы никому не было слишком тяжело.","Согласен. Даже короткая встреча многое меняет.","Тогда сегодня вечером постараемся не задерживаться."],"followups":["Я поговорю с остальными и предложу общий ужин.","Давай начнём с небольших дел, а остальное подождёт.","Главное — не забывать помогать друг другу."]},
    "home_father": {"topic":"семье и домашних делах", "openers":["Надо проверить, всё ли готово к завтрашнему дню.","Кажется, дома накопилось несколько мелких дел.","Мне бы хотелось провести сегодня немного времени с близкими."],"replies":["Давай составим список, чтобы ничего не забыть.","Я могу взять часть работы на себя.","Это хорошая идея. Не каждый день удаётся собраться."],"followups":["После работы зайду и помогу.","Тогда договорились — сделаем это вместе.","Пожалуй, сегодня стоит закончить пораньше."]},
    "home_child": {"topic":"учёбе и играх", "openers":["Сегодня я узнал кое-что интересное и хочу рассказать.","Мне кажется, я стал лучше справляться с задачами.","После занятий хочется немного поиграть на площади."],"replies":["Расскажешь подробнее? Мне тоже интересно.","Главное — продолжай пробовать, даже если не всё выходит сразу.","Только не забудь сначала закончить важные дела."],"followups":["Завтра попробую ещё раз и покажу результат.","Может, позовём кого-нибудь играть вместе?","Я обязательно запомню."]},
    "home_commander": {"topic":"службе и ответственности", "openers":["Иногда труднее всего не приказать, а выслушать каждого.","Я хочу убедиться, что у всех есть время на отдых.","Деревня держится не только на стенах, но и на доверии."],"replies":["Люди охотнее помогают, когда знают, что их слышат.","Это важно. Уставшая стража хуже замечает детали.","Верно. Доверие нельзя получить одним приказом."],"followups":["Завтра поговорю с каждым по очереди.","Надо проверить расписание смен.","Постараюсь чаще спрашивать мнение жителей."]},
    "home_knight": {"topic":"службе и товарищах", "openers":["Сегодняшний дозор заставил меня кое о чём задуматься.","Я хочу стать надёжнее для своих товарищей.","После тренировки понял, что мне ещё есть чему учиться."],"replies":["Опыт приходит, когда замечаешь собственные ошибки.","Товарищи ценят не только силу, но и поддержку.","Главное — не переставать учиться."],"followups":["Завтра попрошу кого-нибудь потренироваться со мной.","Я постараюсь внимательнее следить за сменой.","В следующий раз попробую другой подход."]},
    "family_shelter": {"topic":"помощи и безопасности", "openers":["Здесь важно, чтобы каждый чувствовал себя в безопасности.","Нужно проверить, хватает ли всем места и припасов.","Когда кому-то трудно, остальные не должны отворачиваться."],"replies":["Я могу помочь проверить запасы.","Согласен. Лучше заранее заметить, чего не хватает.","Давай узнаем, кому сейчас нужна поддержка."],"followups":["Я поговорю с соседями и вернусь с новостями.","Можно распределить помощь между несколькими людьми.","Тогда начнём с самого срочного."]},
    "default": {"topic":"сегодняшних делах", "openers":["Как проходит твой день? У меня всё пошло не совсем по плану.","Ты заметил, что сегодня в деревне что-то изменилось?","Я хотел узнать, как у тебя продвигаются дела."],"replies":["Неплохо, хотя дел оказалось больше, чем ожидалось.","Пока не уверен. Надо ещё немного понаблюдать.","Потихоньку. А у тебя как?"] ,"followups":["Может, позже продолжим разговор.","Если понадобится помощь, скажи.","Ладно, не буду тебя задерживать."]}
}

const ACTIVITY_LINES := {
    "tend_crops": "Я сегодня отвечаю за грядки. Надо успеть проверить рассаду до вечера.",
    "gather_and_cut_wood": "Сегодня занимаюсь древесиной. Сухие брёвна нужно отделить от сырых.",
    "study_and_play": "Сегодня помогаю детям с занятиями. У них постоянно появляются новые вопросы.",
    "patrol_and_command": "Сегодня отвечаю за дозор и смены. Важно никого не оставить без отдыха.",
    "train_and_guard": "Сегодня тренируюсь и помогаю со стражей. Есть над чем поработать."
}

const HUMOR_LINES := {
    "work_garden": ["Если бы морковь росла быстрее, чем слухи, мы бы уже кормили полмира.","Кажется, сорняки знают расписание лучше нас — появляются ровно перед проверкой."],
    "work_woodyard": ["Брёвна сегодня тяжелее обычного. Или это я вчера слишком мало отдыхал.","Если сложить все наши поленья в одну башню, дозорным больше не понадобится вышка."],
    "work_schoolyard": ["Дети задают столько вопросов, что скоро мне понадобится ещё один учитель.","Сегодня один ученик объяснил мне задачу так, что я сам пошёл учиться."],
    "work_watchtower": ["С башни даже облака выглядят так, будто куда-то спешат.","Я так долго смотрю на дорогу, что скоро начну здороваться с каждым камнем."],
    "work_training_yard": ["Если бы тренировки сами делали нас сильнее, я бы уже не вставал с лавки.","После сегодняшней тренировки даже лестница кажется серьёзным испытанием."],
    "meal_hall": ["Кто-то сказал, что суп сегодня лучше вчерашнего. Похоже, это правда.","Если повар продолжит так готовить, скоро у нас будет очередь длиннее городской стены."],
    "village_square": ["На площади новости бегают быстрее, чем дети.","Кажется, даже колодец уже знает все сегодняшние новости."],
    "default": ["Если бы у нас был колокол для хороших новостей, сегодня он бы точно пригодился.","Похоже, сегодня даже ветер спешит по своим делам."]
}
const HUMOR_REPLIES := ["Ха, может быть. Только не рассказывай это командиру.","Тогда надо записать эту мысль в летопись.","Не говори так громко, а то попросят повторить.","Вот теперь день стал немного лучше."]

const INTENT_RESPONSES := {
    "question": ["Я не знаю наверняка, но могу узнать.","Хороший вопрос. Давай проверим это вместе.","Я слышал разные мнения. Надо сначала разобраться."],
    "proposal": ["Можно попробовать, если остальные не против.","Давай сначала оценим, сколько на это потребуется времени.","Мне нравится идея. Я помогу, чем смогу."],
    "self_disclosure": ["Понимаю. Иногда у меня бывает так же.","Спасибо, что поделился. Не обязательно справляться со всем одному.","Надеюсь, скоро станет легче. Если что — обращайся."],
    "observation": ["Я тоже это заметил.","Возможно, ты прав. Стоит понаблюдать ещё немного.","Интересно, я раньше смотрел на это иначе."]
}

const RESPONSE_STRATEGY_LINES := {
    "answer_question":["Насколько я знаю, дело обстоит именно так, но лучше проверить.","Я могу объяснить, что видел сам.","Точного ответа пока нет. Не хочу вводить тебя в заблуждение."],
    "investigate_question":["Давай проверим вместе. Мне самому интересно узнать точно.","Я пока не уверен. Сначала посмотрю, что происходит на месте."],
    "defer_question":["Не хочу сейчас гадать. Давай сначала разберёмся в фактах.","Пока не готов отвечать. Лучше проверить, чем ошибиться."],
    "accept_proposal":["Я согласен. Можешь рассчитывать на меня.","Хорошая мысль. Давай сделаем это вместе."],
    "evaluate_proposal":["Давай сначала проверим, хватит ли времени и припасов.","Идею понял. Нужно оценить последствия, прежде чем решать."],
    "consider_proposal":["В этом есть смысл. Давай подумаем, с чего лучше начать.","Можно попробовать, если всё заранее согласуем."],
    "empathize":["Понимаю, почему тебя это тревожит. Не обязательно решать всё одному.","Мне жаль, что тебе пришлось через это пройти. Я готов выслушать."],
    "ask_more":["Что именно произошло? Если хочешь, расскажи подробнее.","Я хочу понять, что ты имеешь в виду. С чего всё началось?"],
    "acknowledge":["Спасибо, что рассказал. Я тебя услышал.","Понимаю. Я не стану делать вид, будто это пустяк."],
    "challenge":["Я вижу это иначе. Давай сравним, на чём основаны наши выводы.","Не уверен, что это верно. У меня есть причины сомневаться."],
    "add_detail":["Я заметил ещё одну деталь, которая может быть важна.","Есть кое-что, что стоит учесть перед выводами."],
    "agree":["Согласен, я тоже это заметил.","Да, похоже, ты прав. Я пришёл к похожему выводу."]
}

const EVENT_LINES := {
    "neighbor_needs_help":["Соседям сейчас нужна помощь. Не хочется оставлять их одних с этой проблемой.","Я видел, что у соседей сегодня непростой день."],
    "weather_bad":["Погода быстро портится. Надо подумать, что оставить на потом.","Ветер усиливается. Надеюсь, крыши выдержат."],
    "family_separated":["Семья давно не собиралась вместе. Может, поможем им встретиться?","Кажется, сегодня кому-то особенно не хватает близких."],
    "supplies_low":["Припасы заканчиваются быстрее, чем хотелось бы.","Нужно внимательнее следить за запасами, иначе скоро будет трудно."]
}

const EVENT_REPLIES := {
    "neighbor_needs_help":["Кого именно нужно поддержать? Я могу сходить и узнать, что им требуется.","Давай разделим работу: один узнает, что случилось, другой подготовит помощь."],
    "weather_bad":["Сначала проверю крышу и укрою то, что осталось на улице.","Согласен. Лучше перенести дела снаружи и предупредить жителей."],
    "family_separated":["Я попробую найти остальных членов семьи и передать им весть","Давай узнаем, где они сейчас, и поможем им встретиться."],
    "supplies_low":["Нужно проверить кладовую и понять, чего не хватает в первую очередь.","Я могу помочь пересчитать запасы и найти, чем пополнить их."]
}

const EVENT_MEMORY_LINES := {
    "neighbor_needs_help": "как мы помогали соседям",
    "weather_bad": "как мы готовились к плохой погоде",
    "family_separated": "как мы помогали семье снова собраться",
    "supplies_low": "как мы разбирались с нехваткой припасов"
}

const RELATIONSHIP_OPENERS := {
    "trusted": ["Хорошо, что мы снова встретились. С тобой можно говорить откровенно.", "Я хотел узнать твоё мнение. Ты не раз помогал мне разобраться."],
    "guarded": ["Давай обсудим только то, что сейчас важно для деревни.", "Я не хочу спорить. Скажи лучше, что нужно сделать."],
    "hostile": ["Я не хочу снова возвращаться к нашей ссоре. Давай хотя бы выслушаем друг друга.", "Нам непросто общаться, но сейчас важнее разобраться с делом."]
}
const RELATIONSHIP_REPLIES := {
    "trusted": ["Я тебе доверяю. Давай решим это вместе.", "Помню, как ты меня выручил. Я готов помочь в ответ."],
    "guarded": ["Я пока не уверен, что мы согласны друг с другом. Давай проверим факты.", "Предлагаю держаться дела и не делать поспешных выводов."],
    "hostile": ["Я пока не готов забыть разногласия. Но готов выслушать.", "Давай спокойно обсудим только то, что нельзя отложить."]
}

func _init(seed_value: int = 0) -> void:
    if seed_value == 0:
        rng.randomize()
    else:
        rng.seed = seed_value

func _pick_not_recent(values: Array, history: Array) -> String:
    var candidates: Array = []
    for value in values:
        if not history.has(value):
            candidates.append(value)
    if candidates.is_empty():
        candidates = values.duplicate()
    return str(candidates[rng.randi_range(0, candidates.size() - 1)])

func _last_shared_topic(brain: Variant, other_id: String) -> String:
    if brain == null:
        return ""
    var memories: Array = brain.memories
    for index in range(memories.size() - 1, -1, -1):
        var entry: Dictionary = memories[index]
        if str(entry.get("key", "")) != "npc_dialogue":
            continue
        var value: Dictionary = entry.get("value", {})
        if str(value.get("with", "")) == other_id:
            return str(value.get("topic", ""))
    return ""

func _recent_dialogue_lines(brain: Variant, other_id: String) -> Array:
    var lines: Array = []
    if brain == null:
        return lines
    var memories: Array = brain.memories
    var start := maxi(0, memories.size() - 24)
    for index in range(start, memories.size()):
        var entry: Dictionary = memories[index]
        if str(entry.get("key", "")) != "npc_dialogue":
            continue
        var value: Dictionary = entry.get("value", {})
        if str(value.get("with", "")) == other_id:
            var line := str(value.get("line", ""))
            if not line.is_empty():
                lines.append(line)
    return lines

func _last_shared_event(brain: Variant, other_id: String) -> String:
    if brain == null:
        return ""
    var memories: Array = brain.memories
    var pair_memories_seen := 0
    # Only recall a meaningful event from the last eight conversations with this partner.
    for index in range(memories.size() - 1, -1, -1):
        var entry: Dictionary = memories[index]
        if str(entry.get("key", "")) != "npc_dialogue":
            continue
        var value: Dictionary = entry.get("value", {})
        if str(value.get("with", "")) != other_id:
            continue
        pair_memories_seen += 1
        var remembered_event := str(value.get("event", ""))
        if EVENT_MEMORY_LINES.has(remembered_event):
            return remembered_event
        if pair_memories_seen >= 8:
            break
    return ""

func _classify_intent(line: String) -> String:
    var normalized := line.strip_edges().to_lower()
    if normalized.ends_with("?"):
        return "question"
    if normalized.contains("давай") or normalized.contains("может") or normalized.contains("надо") or normalized.contains("нужно") or normalized.contains("стоит"):
        return "proposal"
    if normalized.begins_with("я ") or normalized.begins_with("мне ") or normalized.begins_with("последние события"):
        return "self_disclosure"
    return "observation"

func _choose_response_strategy(intent: String, relationship_state: String, listener_brain: Variant) -> String:
    var curiosity_value := float(listener_brain.personality.get("curiosity", 0.5)) if listener_brain != null else 0.5
    var sociability_value := float(listener_brain.personality.get("sociability", 0.5)) if listener_brain != null else 0.5
    var discipline_value := float(listener_brain.personality.get("discipline", 0.5)) if listener_brain != null else 0.5
    match intent:
        "question":
            if relationship_state == "hostile":
                return "defer_question"
            return "investigate_question" if curiosity_value > 0.72 else "answer_question"
        "proposal":
            if relationship_state == "trusted":
                return "accept_proposal"
            if relationship_state in ["guarded", "hostile"] or discipline_value > 0.76:
                return "evaluate_proposal"
            return "consider_proposal"
        "self_disclosure":
            if sociability_value > 0.68:
                return "empathize"
            return "ask_more" if curiosity_value > 0.72 else "acknowledge"
        "observation":
            if relationship_state == "hostile":
                return "challenge"
            return "add_detail" if curiosity_value > 0.68 else "agree"
    return "agree"

func _activity_context_line(action: String) -> String:
    return str(ACTIVITY_LINES.get(action, ""))

func _personal_context_line(brain: Variant) -> String:
    if brain == null:
        return ""
    if float(brain.stress) > 0.72:
        return "Последние события вымотали меня. Надеюсь, скоро станет спокойнее."
    if float(brain.energy) < 0.22:
        return "Я сегодня уже порядком устал. Надо будет немного отдохнуть."
    if float(brain.hunger) > 0.78:
        return "После работы обязательно загляну поесть. С утра почти ничего не ел."
    if float(brain.social_need) > 0.76:
        return "Хорошо, что встретил тебя. В последнее время почти не удавалось поговорить."
    if float(brain.curiosity) > 0.82:
        return "Мне всё ещё интересно, что находится за дальним холмом."
    return ""

func _life_goal_line(brain: Variant) -> String:
    if brain == null:
        return ""
    match str(brain.life_goal):
        "support_family":
            return "Я стараюсь чаще бывать дома. Семье тоже нужно моё внимание."
        "become_skilled_crafter":
            return "Хочу освоить ремесло лучше. Пока у меня ещё многому можно научиться."
        "help_neighbors":
            return "Мне важно, чтобы соседи могли рассчитывать друг на друга."
        "explore_the_world":
            return "Когда появится свободное время, хочу исследовать дальние тропы."
        "protect_the_village":
            return "Главное для меня — чтобы деревня оставалась в безопасности."
        "train_the_guard", "master_combat_training":
            return "Я хочу, чтобы наша стража стала надёжнее и действовала слаженно."
        "protect_companions":
            return "Я не хочу оставлять товарищей в беде."
        "earn_honor", "earn_respect":
            return "Хочу заслужить уважение не словами, а поступками."
    return ""

func create_exchange(a: Node, b: Node, context: Dictionary) -> Dictionary:
    if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
        return {}
    # A social exchange must involve two distinct, identifiable NPCs.
    # Reject self-talk and duplicate IDs before reading or writing pair memory.
    if a == b:
        return {}
    var speaker_id := str(a.get("npc_id"))
    var listener_id := str(b.get("npc_id"))
    if speaker_id.is_empty() or listener_id.is_empty() or speaker_id == listener_id:
        return {}
    var brain_a: Variant = a.get("brain")
    var brain_b: Variant = b.get("brain")
    if brain_a == null or brain_b == null:
        return {}
    var poi_a := str(a.get("current_poi_id"))
    var poi_b := str(b.get("current_poi_id"))
    if not poi_a.is_empty() and poi_a == poi_b:
        context["poi_id"] = poi_a
    var poi := str(context.get("poi_id", "default"))
    var data: Dictionary = TOPICS.get(poi, TOPICS["default"])
    var id_a := str(a.get("npc_id"))
    var id_b := str(b.get("npc_id"))
    var pair_ids := [id_a, id_b]
    pair_ids.sort()
    var pair_key := str(pair_ids[0]) + "|" + str(pair_ids[1])
    var history: Array = pair_topic_history.get(pair_key, [])
    var prior_lines := _recent_dialogue_lines(brain_a, id_b)
    prior_lines.append_array(_recent_dialogue_lines(brain_b, id_a))
    history.append_array(prior_lines)
    var relationship_ab := float(brain_a.get_relationship(id_b))
    var relationship_ba := float(brain_b.get_relationship(id_a))
    var relationship := (relationship_ab + relationship_ba) * 0.5
    var relationship_state := "hostile" if relationship < -0.35 else ("guarded" if relationship < -0.15 else ("trusted" if relationship > 0.55 else ("familiar" if relationship > 0.2 else "new")))
    var sociability := (float(brain_a.personality.get("sociability", 0.5)) + float(brain_b.personality.get("sociability", 0.5))) * 0.5
    var curiosity := (float(brain_a.personality.get("curiosity", 0.5)) + float(brain_b.personality.get("curiosity", 0.5))) * 0.5
    var stress_a := float(brain_a.stress)
    var stress_b := float(brain_b.stress)
    var event := str(context.get("event", "daily_routine"))
    var tense := relationship < -0.35 and (stress_a > 0.4 or stress_b > 0.4)
    var opener := _pick_not_recent(data["openers"], history)
    var humor := false
    var humor_lines: Array = HUMOR_LINES.get(poi, HUMOR_LINES["default"])
    var memory_reference := _last_shared_topic(brain_a, id_b)
    if memory_reference.is_empty():
        memory_reference = _last_shared_topic(brain_b, id_a)
    var references_memory := false
    var event_driven := false
    var relationship_driven := false
    var event_memory_reference := _last_shared_event(brain_a, id_b)
    if event_memory_reference.is_empty():
        event_memory_reference = _last_shared_event(brain_b, id_a)
    if EVENT_LINES.has(event):
        # A live world event always outranks remembered events and routine small talk.
        opener = _pick_not_recent(EVENT_LINES[event], history)
        event_driven = true
    elif EVENT_MEMORY_LINES.has(event_memory_reference) and rng.randf() < 0.30:
        opener = "Кстати, помнишь, %s? Узнал, чем всё закончилось?" % EVENT_MEMORY_LINES[event_memory_reference]
        references_memory = true
    elif not memory_reference.is_empty() and rng.randf() < 0.34:
        opener = "Кстати, мы уже говорили о теме «%s». Появилось что-то новое?" % memory_reference
        references_memory = true
    elif RELATIONSHIP_OPENERS.has(relationship_state) and rng.randf() < 0.42:
        opener = _pick_not_recent(RELATIONSHIP_OPENERS[relationship_state], history)
        relationship_driven = true
    var personal_line := _personal_context_line(brain_a)
    var activity_line := _activity_context_line(str(context.get("speaker_activity", "")))
    if not tense and not references_memory and not event_driven and not relationship_driven and sociability > 0.65 and minf(stress_a, stress_b) < 0.6 and rng.randf() < 0.16:
        opener = _pick_not_recent(humor_lines, history)
        humor = true
    var listener_activity_line := _activity_context_line(str(context.get("listener_activity", "")))
    if not tense and not references_memory and not event_driven and not relationship_driven and not humor and not activity_line.is_empty() and rng.randf() < 0.22:
        opener = activity_line
    elif not tense and not references_memory and not event_driven and not relationship_driven and not humor and not personal_line.is_empty() and rng.randf() < 0.28:
        opener = personal_line
    var intent := _classify_intent(opener)
    var response_strategy := _choose_response_strategy(intent, relationship_state, brain_b)
    var reply := _pick_not_recent(data["replies"], history)
    var strategy_responses: Array = RESPONSE_STRATEGY_LINES.get(response_strategy, [])
    if not strategy_responses.is_empty():
        reply = _pick_not_recent(strategy_responses, history)
    else:
        var intent_responses: Array = INTENT_RESPONSES.get(intent, [])
        if not intent_responses.is_empty():
            reply = _pick_not_recent(intent_responses, history)
    var listener_personal := _personal_context_line(brain_b)
    if event_driven:
        response_strategy = "respond_to_event"
        reply = _pick_not_recent(EVENT_REPLIES[event], history)
    elif tense:
        response_strategy = "deescalate"
        reply = ["Не думаю, что сейчас мы друг друга поймём.","Давай не будем спорить при всех.","У меня сейчас слишком много забот, поговорим позже."][rng.randi_range(0, 2)]
    elif RELATIONSHIP_REPLIES.has(relationship_state) and rng.randf() < 0.58:
        response_strategy = "relationship_" + relationship_state
        reply = _pick_not_recent(RELATIONSHIP_REPLIES[relationship_state], history)
    elif humor:
        response_strategy = "humor"
        reply = HUMOR_REPLIES[rng.randi_range(0, HUMOR_REPLIES.size() - 1)]
    elif references_memory:
        response_strategy = "recall_shared_memory"
        reply = ["Да, помню. Пока новых сведений нет, но я не забыл об этом.","Я тоже думал об этом после нашего прошлого разговора.","Есть небольшие новости, но сначала хочу всё проверить."][rng.randi_range(0, 2)]
    elif not listener_activity_line.is_empty() and rng.randf() < 0.24:
        response_strategy = "reference_listener_activity"
        reply = listener_activity_line
    elif not listener_personal.is_empty() and rng.randf() < 0.38:
        response_strategy = "acknowledge_personal_state"
        reply = listener_personal
    elif sociability < 0.3 and rng.randf() < 0.7:
        response_strategy = "brief_acknowledgement"
        reply = "Я не очень разговорчив сегодня. Но я тебя услышал."
    elif relationship > 0.45 and rng.randf() < 0.35:
        response_strategy = "warm_reassurance"
        reply = "С тобой всегда проще всё обсудить."
    var turns: Array[Dictionary] = [
        {"participant":0,"line":opener},
        {"participant":1,"line":reply}
    ]
    var intent_bonus := 0.10 if intent in ["question", "proposal"] else 0.0
    var continue_chance := clampf(0.25 + sociability * 0.45 + curiosity * 0.25 + relationship * 0.15 + intent_bonus, 0.12, 0.9)
    if not tense and rng.randf() < continue_chance:
        var followup := _pick_not_recent(data.get("followups", data["replies"]), history)
        var goal_line := _life_goal_line(brain_a)
        if not goal_line.is_empty() and rng.randf() < 0.3:
            followup = goal_line
        turns.append({"participant":0,"line":followup})
        if rng.randf() < clampf(0.25 + sociability * 0.5, 0.15, 0.8):
            var reaction_options := ["Хорошо, так и сделаем.","Договорились. Увидимся позже.","Посмотрим, как всё сложится.","Тогда не буду тебя задерживать."]
            turns.append({"participant":1,"line":reaction_options[rng.randi_range(0, reaction_options.size() - 1)]})
    history.append(opener)
    if history.size() > 24:
        history = history.slice(history.size() - 24)
    pair_topic_history[pair_key] = history
    return {
        "speaker_line": opener,
        "listener_line": reply,
        "topic": str(data["topic"]),
        "intent": intent,
        "response_strategy": response_strategy,
        "tone": "tense" if tense else ("playful" if humor else ("warm" if relationship > 0.35 else ("guarded" if relationship < -0.2 or sociability < 0.25 else "neutral"))),
        "humor": humor,
        "tense": tense,
        "memory_reference": memory_reference,
        "event_memory_reference": event_memory_reference,
        "event": event,
        "event_driven": event_driven,
        "relationship_state": relationship_state,
        "relationship_driven": relationship_driven,
        "turns": turns,
        "duration": 1.9
    }
