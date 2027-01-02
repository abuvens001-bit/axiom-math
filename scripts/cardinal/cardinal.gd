extends RefCounted
# CARDINAL: watches the world, decides what story it needs, builds it in the
# game, watches how it goes and remembers. It shapes circumstances only: people
# keep their own minds and states their own governments.

const Gate = preload("res://scripts/cardinal/cardinal_gate.gd")
const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Library = preload("res://scripts/cardinal/cardinal_library.gd")
const EventDirector = preload("res://scripts/cardinal/cardinal_event_director.gd")
const Memory = preload("res://scripts/cardinal/cardinal_memory.gd")
const Observer = preload("res://scripts/cardinal/cardinal_observer.gd")
const World = preload("res://scripts/cardinal/cardinal_world.gd")
const QUIET_TICKS := 6 # a breather between stories
const FIRST_STORY := 12
const MAX_LOG := 12
const REACH := 7.0

var world: Node3D
var body = World.new()
var memory = Memory.new()
var rng := RandomNumberGenerator.new()
var enabled := true
var arc := {} # the story being told
var quiet := QUIET_TICKS - FIRST_STORY
var ticks_since_boss := Policy.BOSS_COOLDOWN
var ticks := 0
var losses := 0.0 # share of the army lately lost, fading with time
var last_army := 0
var neighbours := 0 # friendly settlements found, each brings trade
var why := "Наблюдаю за миром."
var chronicle: Array = []

func setup(target: Node3D) -> void:
    world = target
    body.world = target
    rng.seed = int(target.LAYOUT.SEED) * 31 + 7

func view() -> Dictionary:
    var seen: Dictionary = Observer.capture(world)
    seen["recent_losses"] = losses
    seen["tier"] = Policy.tier(seen)
    seen["ticks_since_boss"] = ticks_since_boss
    seen["boss_alive"] = body.has_boss()
    seen["sites"] = body.sites.size()
    seen["landforms"] = world.landforms.size()
    seen["wanderers"] = body.wanderers.size()
    seen["boss_block"] = Policy.boss_block(seen)
    seen["boss_allowed"] = seen["boss_block"] == ""
    return seen

func act(action: Dictionary) -> Dictionary:
    return body.execute(action, view())

# Steady effects of the stories, added to the village's income.
func income() -> Dictionary:
    return {"food": int(body.season["food"]) if int(body.season["ticks"]) > 0 else 0, "gold": neighbours * 2}

func say(text: String) -> void:
    chronicle.append(text)
    memory.remember_fact(text, "cardinal_event", 2, "cardinal")
    while chronicle.size() > MAX_LOG:
        chronicle.pop_front()
    if is_instance_valid(world) and world.hint_label != null:
        world.hint_label.text = "CARDINAL: " + text

func tick() -> void:
    if not enabled or not is_instance_valid(world):
        return
    ticks += 1
    ticks_since_boss += 1
    if ticks % 12 == 0:
        memory.observe_world(view(), ticks)
    if int(body.season["ticks"]) > 0:
        body.season["ticks"] -= 1
    var army: int = world.military.soldiers().size()
    losses *= 0.9
    if army < last_army:
        losses = minf(1.0, losses + float(last_army - army) / last_army)
    last_army = army
    if arc.is_empty():
        quiet += 1
        if quiet >= QUIET_TICKS:
            plan()
    else:
        _advance()

# Which stories fit the village now, weighted by what has gone well before.
func candidates() -> Dictionary:
    var seen := view()
    var level: int = Library.TIERS.find(Policy.tier(seen))
    var result := {}
    for id in Library.ARCS:
        if Library.TIERS.find(Library.ARCS[id]["tier"]) > level:
            continue
        if id == "darkness" and not seen["boss_allowed"]:
            continue
        if id == "relief" and float(seen["food_days"]) > 12.0:
            continue
        if id == "refugees" and (seen["wanderers"] >= Gate.MAX_WANDERERS or float(seen["food_days"]) < 2.0):
            continue
        if id == "bandits" and seen["under_attack"]:
            continue
        if id == "neighbours" and neighbours >= 3:
            continue
        var weight: float = memory.weight(id)
        if id == "relief" and Policy.tier(seen) == "frail" and float(seen["food_days"]) < 3.0:
            weight += 3.0 # help comes first
        result[id] = weight
    return result

func plan(forced: String = "") -> bool:
    if not arc.is_empty():
        return false
    var options := candidates()
    var chosen := forced
    if chosen.is_empty():
        var total := 0.0
        for id in options:
            total += options[id]
        var roll := rng.randf() * total
        for id in options:
            chosen = id
            roll -= options[id]
            if roll <= 0.0:
                break
    if not options.has(chosen):
        return false
    var seen := view()
    why = "Деревня: %s, солдат %d, еды на %d. Выбрано: %s." % [{"frail": "уязвима", "guarded": "под охраной", "ready": "готова"}[Policy.tier(seen)],
        seen["soldiers"], int(seen["food_days"]), Library.ARCS[chosen]["title"]]
    arc = {"id": chosen, "stage": "", "left": 0, "site": "", "made": [], "army": seen["soldiers"], "fought": false}
    arc["variant"] = EventDirector.choose(chosen, memory, rng)
    if not _begin():
        _undo()
        arc = {}
        quiet = 0
        return false
    return true

# Carries out one operation for the story and remembers it for undoing.
func _do(action: Dictionary) -> bool:
    var result: Dictionary = act(action)
    if result["ok"]:
        arc["made"].append(result["id"])
    else:
        why = "Отклонено (%s): %s" % [action.get("op"), result["reason"]]
    return result["ok"]

func _found(kind: String, label: String, clearance: float = 10.0) -> bool:
    var place: Variant = body.find_place(rng, clearance)
    if place == null or not _do({"op": "site", "kind": kind, "at": place, "name": label, "seed": rng.randi()}):
        return false
    arc["site"] = arc["made"][-1]
    return true

func _stage(name: String, ticks_left: int) -> void:
    arc["stage"] = name
    arc["left"] = ticks_left

func _announce(fallback: String) -> void:
    var variant: Dictionary = arc.get("variant", {})
    say("%s: %s" % [variant.get("title", "Событие"), variant.get("description", fallback)])

func _reward(defaults: Dictionary) -> Dictionary:
    var variant: Dictionary = arc.get("variant", {})
    var reward: Variant = variant.get("reward", defaults)
    return reward.duplicate(true) if reward is Dictionary else defaults.duplicate(true)

func _begin() -> bool:
    match str(arc["id"]):
        "relief":
            _stage("wait", int(arc["variant"].get("duration", 3)))
            _announce("К деревне идёт караван с припасами.")
        "refugees":
            # Each arrival represents a small group: create two independent
            # wanderers, respecting Gate limits and allowing rollback if either fails.
            if not _do({"op": "wanderer"}) or not _do({"op": "wanderer"}):
                return false
            _stage("wait", int(arc["variant"].get("duration", 2)))
            _announce("В деревне просят приюта беженцы. У каждого свой характер и своя воля.")
        "ruins":
            var label := "%s %s" % [arc["variant"].get("title", "Руины"), Library.place_name(rng)]
            if not _found(str(arc["variant"].get("site_kind", "ruin")), label):
                return false
            _stage("explore", int(arc["variant"].get("duration", 40)))
            _announce("Найдены %s. Отправьте туда кого-нибудь." % label)
        "neighbours":
            var label := "%s %s" % [arc["variant"].get("title", "Поселение"), Library.place_name(rng)]
            var kind := str(arc["variant"].get("site_kind", "hamlet"))
            if not _found(kind, label, 13.0):
                return false
            _stage("visit", int(arc["variant"].get("duration", 45)))
            _announce("Вдали основано поселение %s. Навестите его, чтобы начать торговлю." % label)
        "drought":
            if not _do({"op": "season", "food": int(arc["variant"].get("food_delta", -3)), "ticks": int(arc["variant"].get("duration", 14))}):
                return false
            _stage("endure", int(arc["variant"].get("duration", 14)))
            _announce("Засуха: урожай скуден. Запасайте еду, стройте фермы.")
        "bandits":
            var label := "%s %s" % [arc["variant"].get("title", "Стан"), Library.place_name(rng)]
            if not _found("camp", label):
                return false
            var node: Node3D = body.sites[arc["site"]]
            var count: int = clampi(int(round(float(Policy.raid_size(view(), memory.difficulty)) * float(arc["variant"].get("raid_scale", 1.0)))), 1, mini(Gate.MAX_RAIDERS, int(view().get("defenders", 1))))
            if not _do({"op": "camp_guards", "count": count, "at": Vector2(node.position.x, node.position.z)}):
                return false
            arc["fought"] = true
            _stage("clear", int(arc["variant"].get("duration", 60)))
            _announce("%s: разбойников %d. Разбейте их, иначе они придут сами." % [label, count])
        "darkness":
            var label := "Обелиск %s" % Library.place_name(rng)
            var place: Variant = body.find_place(rng, 14.0)
            if place == null:
                return false
            if not _do({"op": "reshape", "at": place, "radius": 13.0, "height": 2.2}):
                return false
            if not _do({"op": "site", "kind": "obelisk", "at": place, "name": label, "seed": rng.randi()}):
                return false
            arc["site"] = arc["made"][-1]
            arc["boss"] = Library.boss(rng)
            var shrine: Variant = body.find_place(rng, 6.0)
            if shrine == null or not _do({"op": "site", "kind": "shrine", "at": shrine, "name": "Святилище", "seed": rng.randi()}):
                return false
            arc["shrine"] = arc["made"][-1]
            arc["known"] = false
            _stage("signs", int(arc["variant"].get("warning_ticks", 6)))
            _announce("Знамения: над землёй вырос %s. %s" % [label, arc["boss"]["lore"]])
    return true

# Is anyone of the player's standing at this place?
func visited(site_id: String) -> bool:
    if not body.sites.has(site_id):
        return false
    var centre: Vector3 = body.sites[site_id].position
    for node in world.units + world.military.soldiers():
        if Vector2(node.global_position.x - centre.x, node.global_position.z - centre.z).length() < REACH:
            return true
    return false

func _advance() -> void:
    arc["left"] = int(arc["left"]) - 1
    var timeout: bool = int(arc["left"]) <= 0
    match str(arc["id"]):
        "relief":
            if timeout:
                _do({"op": "grant", "amounts": _reward({"food": 70, "wood": 40})})
                say("Караван прибыл: припасы доставлены.")
                _end("won", false)
        "refugees":
            if timeout:
                say("Новые жители осваиваются.")
                _end("won", false)
        "ruins":
            if visited(arc["site"]):
                _do({"op": "grant", "amounts": _reward({"gold": 90, "stone": 40})})
                say("Тайник в руинах найден: награда получена.")
                _end("won", false)
            elif timeout:
                _undo()
                _end("ignored", false)
        "neighbours":
            if visited(arc["site"]):
                neighbours = mini(3, neighbours + 1)
                say("Соседи согласны торговать: +2 золота за цикл.")
                _end("won", false)
            elif timeout:
                _undo()
                _end("ignored", false)
        "drought":
            if timeout:
                say("Дожди вернулись.")
                _end("won" if world.food > 20 else "lost", false)
        "bandits":
            var centre: Vector3 = body.sites[arc["site"]].position
            var guards: Array = world.military.soldiers(1).filter(func(f): return f.order == "guard" and Vector2(f.position.x - centre.x, f.position.z - centre.z).length() < 20.0)
            if guards.is_empty():
                _do({"op": "grant", "amounts": _reward({"gold": 80, "food": 30})})
                body.remove_site(arc["site"])
                say("Стан разгромлен: +80 золота.")
                _end("won", true)
            elif timeout:
                for guard in guards:
                    guard.send("raid", world.get_village_poi_position("village_square"))
                world.military.raid_active = true
                body.remove_site(arc["site"])
                say("Разбойники снялись со стана и идут на деревню!")
                _end("ignored", false)
        "darkness":
            _advance_darkness(timeout)

func _advance_darkness(timeout: bool) -> void:
    if not arc["known"] and visited(arc["shrine"]):
        arc["known"] = true
        if body.has_boss():
            body.boss.known_weakness = true
        say("Святилище открыло слабость: %s." % Library.WEAKNESSES[arc["boss"]["weakness"]])
    if arc["stage"] == "signs" and timeout:
        _stage("prepare", int(arc.get("variant", {}).get("prepare_ticks", 12)))
        say("Тьма сгущается. Соберите войско и найдите слабость в святилище.")
    elif arc["stage"] == "prepare" and timeout:
        var seen := view()
        var at: Vector3 = body.sites[arc["site"]].position
        # It steps out beside the obelisk, on the village's side.
        var start := Vector2(at.x, at.z) - Vector2(at.x, at.z).normalized() * 6.0
        # Fairness is checked again at the last moment.
        if not _do({"op": "boss", "spec": arc["boss"], "numbers": Policy.boss_numbers(seen, memory.difficulty), "at": start}):
            say("Тьма отступила: сейчас бой был бы нечестным.")
            _undo()
            _end("ignored", false)
            return
        arc["army"] = seen["soldiers"]
        arc["fought"] = true
        _connect_boss()
        body.boss.known_weakness = arc["known"]
        ticks_since_boss = 0
        _stage("battle", 999)
        say("%s идёт на деревню! Красный круг означает удар: отводите воинов." % arc["boss"]["name"])
    elif arc["stage"] == "battle" and not body.has_boss():
        _boss_finished("ignored")

func _connect_boss() -> void:
    body.boss.finished.connect(_boss_finished)
    body.boss.wants_help.connect(_summon)

func _summon() -> void:
    # Helpers only join against an army large enough to spare men for them.
    var count := mini(2, int(view()["soldiers"]) / 10)
    var at: Vector3 = body.boss.global_position
    for i in range(count):
        var minion = world.military.add_fighter("infantry", 1, at + Vector3(2.0 - i * 4.0, 0, 1.0))
        minion.send("raid", world.get_village_poi_position("village_square"))

func _boss_finished(result: String) -> void:
    if arc.is_empty() or str(arc["id"]) != "darkness" or arc["stage"] != "battle":
        return
    arc["stage"] = "over"
    if result == "won":
        act({"op": "grant", "amounts": {"gold": 150, "stone": 100}})
        say("%s повержен! +150 золота." % arc["boss"]["name"])
    else:
        # A setback, never a ruin.
        world.gold -= world.gold / 7
        world.food -= world.food / 7
        say("%s разорил часть запасов и ушёл." % arc["boss"]["name"])
    _undo()
    _end(result, true)

# Takes back whatever the story built: sites and landforms, not rewards.
func _undo() -> void:
    for id in arc.get("made", []):
        for entry in body.journal.duplicate():
            if entry["id"] == id and entry["op"] in ["site", "reshape", "season"]:
                body.rollback(id)

func _end(result: String, fought: bool) -> void:
    var before: int = int(arc.get("army", 0))
    var lost := 0.0 if before <= 0 else clampf(float(before - world.military.soldiers().size()) / before, 0.0, 1.0)
    memory.record(str(arc["id"]), result, lost if fought else 0.0, fought and bool(arc["fought"]))
    EventDirector.remember_outcome(arc.get("variant", {}), result, memory)
    arc = {}
    quiet = 0
    # Keep room: the oldest discovered places fade away.
    while body.sites.size() > Gate.MAX_SITES - 2:
        body.remove_site(body.sites.keys()[0])

# Public memory interface for trusted game systems (dialogue, quests, combat).
# Example: remember_fact("The player promised to protect the eastern village.", "promise", 5, "player", "eastern village")
func remember_fact(content: String, category: String = "general", importance: int = 2,
        source: String = "player", subject: String = "") -> String:
    return memory.remember_fact(content, category, importance, source, subject)

func recall_memories(query: String = "", category: String = "", limit: int = 10) -> Array:
    return memory.recall(query, category, limit)

# What an outside reasoning model may do: suggest which story to tell next.
# It cannot pass the fairness rules, invent operations or send code.
func suggest(raw: String) -> Dictionary:
    if raw.length() > 2000:
        return Gate.deny("too long")
    var parsed: Variant = JSON.parse_string(raw)
    if not parsed is Dictionary:
        return Gate.deny("not a JSON object")
    for key in parsed:
        if key != "arc" and key != "reason":
            return Gate.deny("unexpected field: " + str(key))
    if not candidates().has(str(parsed.get("arc", ""))):
        return Gate.deny("that story does not fit the world now")
    return {"ok": plan(str(parsed["arc"])), "reason": ""}

func report() -> Array:
    var lines := [why]
    if not arc.is_empty():
        lines.append("Сейчас: %s (%s)" % [arc.get("variant", {}).get("title", Library.ARCS[arc["id"]]["title"]), arc["stage"]])
        if arc.has("boss"):
            lines.append(arc["boss"]["lore"])
            lines.append("Слабость: " + (Library.WEAKNESSES[arc["boss"]["weakness"]] if arc["known"] else "неизвестна, ищите святилище"))
        if body.has_boss():
            lines.append("Здоровье врага: %d из %d" % [int(body.boss.health), int(body.boss.stats["hp"])])
    lines.append("Сложность боёв: %d%%, историй прожито: %d" % [int(round(memory.difficulty * 100)), memory.records.size()])
    lines.append_array(chronicle.slice(-6))
    return lines

func export_state() -> Dictionary:
    return {"version": 2, "world": body.export_state(), "memory": memory.export_state(), "arc": arc.duplicate(true), "quiet": quiet,
        "ticks": ticks, "since_boss": ticks_since_boss, "losses": losses, "army": last_army, "neighbours": neighbours,
        "rng": str(rng.state), "log": chronicle.duplicate()}

func import_state(data: Dictionary) -> void:
    if int(data.get("version", 0)) != 2 or not data.get("world") is Dictionary or not data.get("memory") is Dictionary:
        return
    body.import_state(data["world"])
    memory.import_state(data["memory"])
    quiet = clampi(int(data.get("quiet", 0)), -FIRST_STORY, QUIET_TICKS)
    ticks = maxi(0, int(data.get("ticks", 0)))
    ticks_since_boss = maxi(0, int(data.get("since_boss", Policy.BOSS_COOLDOWN)))
    losses = clampf(float(data.get("losses", 0.0)), 0.0, 1.0)
    last_army = maxi(0, int(data.get("army", 0)))
    neighbours = clampi(int(data.get("neighbours", 0)), 0, 3)
    rng.state = int(str(data.get("rng", rng.state)))
    var saved_log: Variant = data.get("log", [])
    chronicle = saved_log.slice(-MAX_LOG) if saved_log is Array else []
    var saved: Variant = data.get("arc", {})
    if not saved is Dictionary or not Library.ARCS.has(str(saved.get("id", ""))) or not saved.get("made") is Array:
        return
    var needs_site: bool = str(saved["id"]) in ["ruins", "neighbours", "bandits", "darkness"]
    if needs_site and not body.sites.has(str(saved.get("site", ""))):
        return
    if str(saved["id"]) == "darkness" and (not saved.get("boss") is Dictionary or not body.sites.has(str(saved.get("shrine", "")))):
        return
    arc = saved.duplicate(true)
    if body.has_boss():
        _connect_boss()
