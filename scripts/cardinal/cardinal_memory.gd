extends RefCounted
# Persistent, bounded long-term memory. This is explicit data storage and
# outcome bookkeeping, not a neural network or an LLM.

const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Library = preload("res://scripts/cardinal/cardinal_library.gd")
const MAX_RECORDS := 64
const MAX_FACTS := 256
const MAX_FACT_LENGTH := 500

var records: Array = [] # {arc, result, losses, score}
var facts: Array = [] # durable facts/events with importance and provenance
var next_fact_id := 1
var last_observed: Dictionary = {}
var difficulty := 1.0

# Store a meaningful fact. Importance is 1 (minor) to 5 (critical).
# Calling this repeatedly with the same category/subject/text reinforces it.
func remember_fact(content: String, category: String = "general", importance: int = 2,
        source: String = "player", subject: String = "") -> String:
    var clean := content.strip_edges()
    if clean.is_empty():
        return ""
    clean = clean.substr(0, MAX_FACT_LENGTH)
    category = category.strip_edges().to_lower()
    if category.is_empty():
        category = "general"
    subject = subject.strip_edges().substr(0, 100)
    importance = clampi(importance, 1, 5)
    for item in facts:
        if item.get("category", "") == category and item.get("subject", "") == subject and item.get("content", "") == clean:
            item["importance"] = maxi(int(item.get("importance", 1)), importance)
            item["seen_count"] = int(item.get("seen_count", 1)) + 1
            item["updated_at"] = int(Time.get_unix_time_from_system())
            return str(item.get("id", ""))
    var id := "memory_%d" % next_fact_id
    next_fact_id += 1
    facts.append({
        "id": id,
        "content": clean,
        "category": category,
        "importance": importance,
        "source": source.substr(0, 40),
        "subject": subject,
        "created_at": int(Time.get_unix_time_from_system()),
        "updated_at": int(Time.get_unix_time_from_system()),
        "last_recalled": 0,
        "seen_count": 1
    })
    _trim_facts()
    return id

# Keep the strongest and newest memories when the bounded store is full.
func _trim_facts() -> void:
    while facts.size() > MAX_FACTS:
        var weakest_index := 0
        for i in range(1, facts.size()):
            var candidate: Dictionary = facts[i]
            var weakest: Dictionary = facts[weakest_index]
            if int(candidate.get("importance", 1)) < int(weakest.get("importance", 1)) or (
                    int(candidate.get("importance", 1)) == int(weakest.get("importance", 1)) and
                    int(candidate.get("updated_at", 0)) < int(weakest.get("updated_at", 0))):
                weakest_index = i
        facts.remove_at(weakest_index)

# Search stored memories by text, category or subject. Highest importance first.
func recall(query: String = "", category: String = "", limit: int = 10) -> Array:
    var needle := query.strip_edges().to_lower()
    var wanted_category := category.strip_edges().to_lower()
    var matches: Array = []
    for item in facts:
        if not wanted_category.is_empty() and str(item.get("category", "")) != wanted_category:
            continue
        var searchable := (str(item.get("content", "")) + " " + str(item.get("subject", ""))).to_lower()
        if not needle.is_empty() and not searchable.contains(needle):
            continue
        matches.append(item.duplicate(true))
    matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        if int(a.get("importance", 1)) == int(b.get("importance", 1)):
            return int(a.get("updated_at", 0)) > int(b.get("updated_at", 0))
        return int(a.get("importance", 1)) > int(b.get("importance", 1)))
    var result := matches.slice(0, clampi(limit, 0, 50))
    var now := int(Time.get_unix_time_from_system())
    for item in facts:
        for found in result:
            if item.get("id", "") == found.get("id", ""):
                item["last_recalled"] = now
                break
    return result

func forget_fact(id: String) -> bool:
    for i in range(facts.size()):
        if str(facts[i].get("id", "")) == id:
            facts.remove_at(i)
            return true
    return false

# Automatically preserve significant changes CARDINAL notices in the world.
func observe_world(seen: Dictionary, tick: int) -> void:
    var food_days := float(seen.get("food_days", 0.0))
    var food_state := "critical" if food_days < 2.0 else ("low" if food_days < 6.0 else "stable")
    var soldiers := int(seen.get("soldiers", 0))
    var army_state := "none" if soldiers == 0 else ("small" if soldiers < 10 else ("medium" if soldiers < 30 else "large"))
    var observations := {
        "settlement_tier": str(seen.get("tier", "unknown")),
        "food_supply": food_state,
        "army_strength": army_state,
        "boss_presence": "present" if bool(seen.get("boss_alive", false)) else "absent",
        "under_attack": "yes" if bool(seen.get("under_attack", false)) else "no"
    }
    for key in observations:
        var value := str(observations[key])
        if not last_observed.has(key):
            last_observed[key] = value
            remember_fact("Первое наблюдение: %s — %s." % [key, value], "world_observation", 2, "world", key)
        elif str(last_observed[key]) != value:
            var importance := 4 if key in ["boss_presence", "under_attack"] else (3 if key == "food_supply" else 2)
            remember_fact("Изменение мира: %s: %s → %s." % [key, str(last_observed[key]), value],
                "world_observation", importance, "world", key)
            last_observed[key] = value

# result: "won", "lost" or "ignored"; losses: share of the army that fell.
func record(arc: String, result: String, losses: float = 0.0, fought: bool = false) -> void:
    if not Library.ARCS.has(arc):
        return
    losses = clampf(losses, 0.0, 1.0)
    var score: float = {"won": 1.0, "lost": 0.3, "ignored": 0.1}.get(result, 0.1)
    if result == "won" and losses > 0.5:
        score = 0.6
    records.append({"arc": arc, "result": result, "losses": losses, "score": score})
    remember_fact("Событие «%s» завершилось: %s; потери армии: %d%%." % [arc, result, int(round(losses * 100.0))],
        "event_outcome", 3 if fought else 2, "cardinal", arc)
    while records.size() > MAX_RECORDS:
        records.pop_front()
    if fought:
        if result != "won" or losses > 0.5:
            difficulty -= 0.12
        elif losses < 0.2:
            difficulty += 0.07
        difficulty = clampf(difficulty, Policy.MIN_DIFFICULTY, Policy.MAX_DIFFICULTY)

func weight(arc: String) -> float:
    var total := 0.0
    var count := 0
    for record_entry in records:
        if record_entry["arc"] == arc:
            total += float(record_entry["score"])
            count += 1
    var value: float = float(Library.ARCS[arc]["appeal"]) if count == 0 else total / count
    if count == 0:
        value += 0.4
    var recent := records.slice(-3)
    for i in range(recent.size()):
        if recent[i]["arc"] == arc:
            value -= 0.25 * (i + 1)
    return maxf(0.05, value)

func export_state() -> Dictionary:
    return {
        "records": records.duplicate(true),
        "difficulty": difficulty,
        "facts": facts.duplicate(true),
        "next_fact_id": next_fact_id,
        "last_observed": last_observed.duplicate(true)
    }

func import_state(data: Dictionary) -> void:
    records = []
    var saved: Variant = data.get("records", [])
    if saved is Array:
        for item in saved.slice(-MAX_RECORDS):
            if item is Dictionary and Library.ARCS.has(str(item.get("arc", ""))):
                records.append({"arc": str(item["arc"]), "result": str(item.get("result", "ignored")),
                    "losses": clampf(float(item.get("losses", 0.0)), 0.0, 1.0), "score": clampf(float(item.get("score", 0.1)), 0.0, 1.0)})
    facts = []
    var saved_facts: Variant = data.get("facts", [])
    if saved_facts is Array:
        for item in saved_facts:
            if not item is Dictionary:
                continue
            var content := str(item.get("content", "")).strip_edges()
            var id := str(item.get("id", ""))
            if content.is_empty() or id.is_empty():
                continue
            facts.append({
                "id": id, "content": content.substr(0, MAX_FACT_LENGTH),
                "category": str(item.get("category", "general")),
                "importance": clampi(int(item.get("importance", 1)), 1, 5),
                "source": str(item.get("source", "unknown")),
                "subject": str(item.get("subject", "")),
                "created_at": maxi(0, int(item.get("created_at", 0))),
                "updated_at": maxi(0, int(item.get("updated_at", 0))),
                "last_recalled": maxi(0, int(item.get("last_recalled", 0))),
                "seen_count": maxi(1, int(item.get("seen_count", 1)))
            })
    _trim_facts()
    next_fact_id = maxi(1, int(data.get("next_fact_id", facts.size() + 1)))
    last_observed = data.get("last_observed", {}).duplicate(true) if data.get("last_observed", {}) is Dictionary else {}
    difficulty = clampf(float(data.get("difficulty", 1.0)), Policy.MIN_DIFFICULTY, Policy.MAX_DIFFICULTY)
