extends RefCounted
# Authored scenario patterns. All world mutations still pass through CARDINAL's Gate.
const VARIANTS := {
"relief":[{"id":"grain_train","title":"Зерновой караван","description":"Обоз с зерном пробирается к деревне через разбитые дороги.","reward":{"food":95,"wood":10},"duration":3},{"id":"timber_convoy","title":"Лесной обоз","description":"К деревне идёт обоз с древесиной и строительными материалами.","reward":{"wood":75,"stone":20},"duration":4},{"id":"mixed_supplies","title":"Караван снабжения","description":"Разведчики заметили караван с продовольствием и материалами.","reward":{"food":55,"wood":35,"stone":20},"duration":3}],
"refugees":[{"id":"craftsfolk","title":"Мастера в пути","description":"У ворот просят приюта ремесленники, ищущие новое место для работы.","duration":2},{"id":"field_scouts","title":"Путники-разведчики","description":"В деревню пришли путники, знающие безопасные тропы вокруг поселения.","duration":2},{"id":"healers","title":"Странствующие лекари","description":"Небольшая группа лекарей ищет убежище и готова поделиться припасами.","duration":3}],
"ruins":[{"id":"sealed_archive","title":"Запечатанный архив","description":"За древней дверью скрыты записи и забытые сокровища.","site_kind":"dungeon","reward":{"gold":110,"stone":25},"duration":36},{"id":"buried_armory","title":"Погребённая оружейная","description":"Среди руин обнаружены следы старой оружейной и тайник с материалами.","site_kind":"ruin","reward":{"gold":55,"wood":35,"stone":55},"duration":42},{"id":"sunken_vault","title":"Затонувшее хранилище","description":"Находка указывает на затопленное хранилище прежней эпохи.","site_kind":"dungeon","reward":{"gold":145,"stone":15},"duration":48}],
"neighbours":[{"id":"market_hamlet","title":"Торговая слобода","description":"На дороге появилось поселение торговцев, ищущих новых партнёров.","site_kind":"hamlet","duration":42},{"id":"frontier_fort","title":"Пограничный форпост","description":"За холмами вырос укреплённый форпост. Его жители готовы к обмену.","site_kind":"fortress","duration":48},{"id":"river_town","title":"Речной городок","description":"Путники рассказали о новом городке у реки с запасами продовольствия.","site_kind":"city","duration":54}],
"drought":[{"id":"dry_winds","title":"Суховеи","description":"Сухие ветра иссушают поля. Нужны запасы и новые источники пищи.","food_delta":-3,"duration":14},{"id":"failed_rains","title":"Несвоевременные дожди","description":"Дожди обошли поля стороной. Урожай будет слабым ещё некоторое время.","food_delta":-2,"duration":22},{"id":"dust_season","title":"Пыльный сезон","description":"Пыльная буря повредила часть посевов, но скоро погода должна измениться.","food_delta":-2,"duration":17}],
"bandits":[{"id":"toll_robbers","title":"Грабители тракта","description":"Разбойники устроили засаду на торговом тракте и угрожают путникам.","raid_scale":1.0,"duration":60},{"id":"night_raiders","title":"Ночные налётчики","description":"Налётчики скрываются в лесу и готовятся к внезапному нападению.","raid_scale":1.1,"duration":54},{"id":"exiled_raiders","title":"Изгнанники с оружием","description":"Отряд изгнанников обосновался неподалёку. Их можно прогнать до нападения.","raid_scale":0.85,"duration":66}],
"darkness":[{"id":"ash_wake","title":"Пепельное пробуждение","description":"Из-под земли поднимается древняя сила, оставляя за собой пепельный след.","warning_ticks":6,"prepare_ticks":12},{"id":"frozen_wake","title":"Ледяное пробуждение","description":"Холодная аномалия распространяется от обелиска. Деревне грозит древний страж.","warning_ticks":8,"prepare_ticks":14},{"id":"whispering_wake","title":"Шёпот из глубин","description":"Ночью жители слышат зов из-под земли. У обелиска пробуждается древний противник.","warning_ticks":5,"prepare_ticks":16}]
}
static func choose(arc_id: String, memory: RefCounted, rng: RandomNumberGenerator) -> Dictionary:
    var options: Array = VARIANTS.get(arc_id, [])
    if options.is_empty():
        return {}
    # Only compare history for this event family; another family's choices must
    # never suppress a valid variant here. Fact IDs are monotonic, so they provide
    # deterministic ordering even when several choices share the same second.
    var recent: Array = memory.recall("", "event_variant", 50)
    var family_history: Array = []
    var prefix := arc_id + ":"
    for fact in recent:
        var subject := str(fact.get("subject", ""))
        if subject.begins_with(prefix):
            family_history.append(fact)
    family_history.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        return int(str(a.get("id", "memory_0")).trim_prefix("memory_")) > int(str(b.get("id", "memory_0")).trim_prefix("memory_")))
    var recent_ids: Array = []
    for i in range(mini(2, family_history.size())):
        recent_ids.append(str(family_history[i].get("subject", "")).trim_prefix(prefix))
    var available: Array = []
    for option in options:
        if not recent_ids.has(str(option["id"])):
            available.append(option)
    if available.is_empty():
        available = options.duplicate()
    var selected: Dictionary = available[rng.randi_range(0, available.size()-1)].duplicate(true)
    memory.remember_fact("Выбран вариант события: %s." % selected["title"], "event_variant", 2, "cardinal", prefix + str(selected["id"]))
    return selected
static func remember_outcome(variant: Dictionary, result: String, memory: RefCounted) -> void:
    var id := str(variant.get("id", ""))
    if id.is_empty():
        return
    memory.remember_fact("Вариант %s завершился: %s." % [variant.get("title", id), result], "event_variant_outcome", 3, "cardinal", id)
