extends RefCounted
class_name NpcSaveCodec

const SAVE_DIR := "user://npc_saves"
const FORMAT_VERSION := 1

static func _path_for(npc_id: String) -> String:
    return SAVE_DIR + "/" + npc_id.to_utf8_buffer().hex_encode() + ".json"

static func save(npc_id: String, role: String, state: Dictionary) -> bool:
    if npc_id.is_empty() or role.is_empty():
        push_warning("NPC save rejected: identity and role are required.")
        return false
    var directory := ProjectSettings.globalize_path(SAVE_DIR)
    if DirAccess.make_dir_recursive_absolute(directory) != OK:
        push_warning("NPC save directory could not be created.")
        return false
    var target_path := _path_for(npc_id)
    var absolute_target := ProjectSettings.globalize_path(target_path)
    var temporary_path := absolute_target + ".tmp"
    var file := FileAccess.open(temporary_path, FileAccess.WRITE)
    if file == null:
        push_warning("NPC temporary save could not be opened.")
        return false
    file.store_string(JSON.stringify({
        "format_version": FORMAT_VERSION,
        "npc_id": npc_id,
        "role": role,
        "state": state.duplicate(true)
    }))
    file.flush()
    var write_error := file.get_error()
    file.close()
    if write_error != OK:
        DirAccess.remove_absolute(temporary_path)
        push_warning("NPC temporary save could not be written completely.")
        return false
    var rename_error := DirAccess.rename_absolute(temporary_path, absolute_target)
    if rename_error != OK:
        DirAccess.remove_absolute(temporary_path)
        push_warning("NPC save could not be committed atomically.")
        return false
    return true

static func load(npc_id: String, expected_role: String) -> Dictionary:
    if npc_id.is_empty() or expected_role.is_empty():
        return {}
    var path := _path_for(npc_id)
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var raw := file.get_as_text()
    file.close()
    var parsed = JSON.parse_string(raw)
    if not parsed is Dictionary:
        push_warning("NPC save rejected: invalid JSON document.")
        return {}
    if int(parsed.get("format_version", -1)) != FORMAT_VERSION:
        push_warning("NPC save rejected: unsupported format version.")
        return {}
    if str(parsed.get("npc_id", "")) != npc_id or str(parsed.get("role", "")) != expected_role:
        push_warning("NPC save rejected: identity or role mismatch.")
        return {}
    var state = parsed.get("state", {})
    if not state is Dictionary:
        push_warning("NPC save rejected: state payload must be an object.")
        return {}
    return state.duplicate(true)
