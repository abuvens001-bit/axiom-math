extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
    call_deferred("_run_tests")

func _check(condition: bool, message: String) -> void:
    checks += 1
    if condition:
        print("PASS: " + message)
    else:
        failures += 1
        push_error("FAIL: " + message)

func _run_tests() -> void:
    var world = GAME_SCRIPT.new()
    world.village_event = "neighbor_needs_help"
    var context: Dictionary = world.get_village_context()
    _check(context["neighbor_needs_help"], "village event signals a neighbor needs help")

    world.village_event = "weather_bad"
    context = world.get_village_context()
    _check(context["weather_bad"], "village event signals bad weather")

    world.village_event = "family_separated"
    context = world.get_village_context()
    _check(context["family_separated"], "village event signals separated family")

    world.village_event = "supplies_low"
    context = world.get_village_context()
    _check(context["supplies_low"], "village event signals low supplies")

    world.village_event = "daily_routine"
    context = world.get_village_context()
    _check(not context["neighbor_needs_help"] and not context["weather_bad"] and not context["family_separated"] and not context["supplies_low"], "daily routine clears emergency flags")

    print("VILLAGE EVENT TESTS: %d checks, %d failures" % [checks, failures])
    quit(1 if failures > 0 else 0)
