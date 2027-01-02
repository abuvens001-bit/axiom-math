extends RefCounted
# CARDINAL Code Workshop.
# It drafts data-driven GDScript modules from validated specifications.
# Drafts are staged under user:// and are NEVER executed or copied into res://.
const MAX_DRAFTS := 20
const MAX_SOURCE_BYTES := 12000
const ALLOWED_KINDS := ["building", "biome", "event", "npc_role", "item", "mechanic"]
const ALLOWED_FIELDS := ["id", "title", "kind", "description", "parameters"]

var last_error := ""
var draft_count := 0

func draft_module(spec: Dictionary) -> Dictionary:
    last_error = ""
    var checked := _validate_spec(spec)
    if not bool(checked.get("ok", false)):
        last_error = str(checked.get("reason", "invalid specification"))
        return {"ok": false, "reason": last_error}
    if draft_count >= MAX_DRAFTS:
        last_error = "draft limit reached; review or export existing drafts first"
        return {"ok": false, "reason": last_error}
    var definition: Dictionary = checked["definition"]
    var source := _render_source(definition)
    if source.to_utf8_buffer().size() > MAX_SOURCE_BYTES:
        last_error = "generated source exceeds the size limit"
        return {"ok": false, "reason": last_error}
    var parsed := _parse_without_execution(source)
    if not bool(parsed.get("ok", false)):
        last_error = str(parsed.get("reason", "generated source did not parse"))
        return {"ok": false, "reason": last_error}
    var path := "user://cardinal_workshop/drafts/%s.gd" % definition["id"]
    var absolute_dir := ProjectSettings.globalize_path("user://cardinal_workshop/drafts")
    var dir_error := DirAccess.make_dir_recursive_absolute(absolute_dir)
    if dir_error != OK and dir_error != ERR_ALREADY_EXISTS:
        last_error = "could not create the draft directory"
        return {"ok": false, "reason": last_error}
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        last_error = "could not write the staged draft"
        return {"ok": false, "reason": last_error}
    file.store_string(source)
    file.close()
    draft_count += 1
    return {"ok": true, "id": definition["id"], "path": path,
        "bytes": source.to_utf8_buffer().size(), "status": "staged_not_executed",
        "message": "Draft parsed and staged for human review; it has not changed the game."}

func validate_module_source(source: String) -> Dictionary:
    if source.is_empty() or source.to_utf8_buffer().size() > MAX_SOURCE_BYTES:
        return {"ok": false, "reason": "source is empty or exceeds the size limit"}
    return _parse_without_execution(source)

func _validate_spec(spec: Dictionary) -> Dictionary:
    for key in spec.keys():
        if not ALLOWED_FIELDS.has(str(key)):
            return {"ok": false, "reason": "unsupported field: %s" % str(key)}
    for field in ["id", "title", "kind", "description", "parameters"]:
        if not spec.has(field):
            return {"ok": false, "reason": "missing field: %s" % field}
    var module_id := str(spec["id"])
    var id_regex := RegEx.new()
    id_regex.compile("^[a-z][a-z0-9_]{1,47}$")
    if id_regex.search(module_id) == null:
        return {"ok": false, "reason": "id must be 2-48 lowercase letters, digits or underscores"}
    var kind := str(spec["kind"])
    if not ALLOWED_KINDS.has(kind):
        return {"ok": false, "reason": "unsupported module kind"}
    var title := str(spec["title"]).strip_edges()
    var description := str(spec["description"]).strip_edges()
    if title.is_empty() or title.length() > 100 or description.is_empty() or description.length() > 1000:
        return {"ok": false, "reason": "title or description has an invalid length"}
    if not spec["parameters"] is Dictionary or spec["parameters"].size() > 24:
        return {"ok": false, "reason": "parameters must be a dictionary with at most 24 entries"}
    var safe_parameters := {}
    var key_regex := RegEx.new()
    key_regex.compile("^[a-z][a-z0-9_]{0,31}$")
    for raw_key in spec["parameters"]:
        var key := str(raw_key)
        if key_regex.search(key) == null:
            return {"ok": false, "reason": "invalid parameter name: %s" % key}
        var value: Variant = spec["parameters"][raw_key]
        if value is bool or value is int or value is float:
            if value is float and not is_finite(value):
                return {"ok": false, "reason": "parameter values must be finite"}
            if (value is int or value is float) and absf(float(value)) > 1000000.0:
                return {"ok": false, "reason": "numeric parameter is outside the allowed range"}
        elif value is String:
            if value.length() > 128:
                return {"ok": false, "reason": "string parameter is too long"}
        else:
            return {"ok": false, "reason": "parameters may only contain strings, numbers or booleans"}
        safe_parameters[key] = value
    return {"ok": true, "definition": {"id": module_id, "title": title,
        "kind": kind, "description": description, "parameters": safe_parameters}}

func _render_source(definition: Dictionary) -> String:
    # JSON encoding escapes every user-provided string; no raw text enters syntax.
    return "extends RefCounted\n# Generated by CARDINAL Code Workshop. Review before integration.\nconst DEFINITION: Dictionary = %s\n\nfunc get_definition() -> Dictionary:\n    return DEFINITION.duplicate(true)\n" % JSON.stringify(definition)

func _parse_without_execution(source: String) -> Dictionary:
    if source.contains("OS.execute") or source.contains("Expression.new") or source.contains("JavaScriptBridge"):
        return {"ok": false, "reason": "forbidden execution API in generated source"}
    var script := GDScript.new()
    script.source_code = source
    var parse_result: Error = script.reload()
    if parse_result != OK:
        return {"ok": false, "reason": "GDScript parser rejected the draft"}
    return {"ok": true, "reason": ""}
