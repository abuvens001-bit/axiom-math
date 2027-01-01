extends RefCounted
# What happened and how it went. Two things are learned from it, both visible
# and bounded: which stories land well, and how hard fights should be.
# This is bookkeeping, not a neural network.

const Policy = preload("res://scripts/cardinal/cardinal_policy.gd")
const Library = preload("res://scripts/cardinal/cardinal_library.gd")
const MAX_RECORDS := 64

var records: Array = [] # {arc, result, losses, score}
var difficulty := 1.0

# result: "won", "lost" or "ignored"; losses: share of the army that fell.
func record(arc: String, result: String, losses: float = 0.0, fought: bool = false) -> void:
    if not Library.ARCS.has(arc):
        return
    losses = clampf(losses, 0.0, 1.0)
    var score: float = {"won": 1.0, "lost": 0.3, "ignored": 0.1}.get(result, 0.1)
    if result == "won" and losses > 0.5:
        score = 0.6 # a victory that hurt too much
    records.append({"arc": arc, "result": result, "losses": losses, "score": score})
    while records.size() > MAX_RECORDS:
        records.pop_front()
    if fought:
        if result != "won" or losses > 0.5:
            difficulty -= 0.12
        elif losses < 0.2:
            difficulty += 0.07
        difficulty = clampf(difficulty, Policy.MIN_DIFFICULTY, Policy.MAX_DIFFICULTY)

# Liked stories return more often; the one just told waits its turn.
func weight(arc: String) -> float:
    var total := 0.0
    var count := 0
    for record_entry in records:
        if record_entry["arc"] == arc:
            total += float(record_entry["score"])
            count += 1
    var value: float = float(Library.ARCS[arc]["appeal"]) if count == 0 else total / count
    if count == 0:
        value += 0.4 # try what has not been tried
    var recent := records.slice(-3)
    for i in range(recent.size()):
        if recent[i]["arc"] == arc:
            value -= 0.25 * (i + 1)
    return maxf(0.05, value)

func export_state() -> Dictionary:
    return {"records": records.duplicate(true), "difficulty": difficulty}

func import_state(data: Dictionary) -> void:
    records = []
    var saved: Variant = data.get("records", [])
    if saved is Array:
        for item in saved.slice(-MAX_RECORDS):
            if item is Dictionary and Library.ARCS.has(str(item.get("arc", ""))):
                records.append({"arc": str(item["arc"]), "result": str(item.get("result", "ignored")),
                    "losses": clampf(float(item.get("losses", 0.0)), 0.0, 1.0), "score": clampf(float(item.get("score", 0.1)), 0.0, 1.0)})
    difficulty = clampf(float(data.get("difficulty", 1.0)), Policy.MIN_DIFFICULTY, Policy.MAX_DIFFICULTY)
