extends RefCounted
# The player profile kept on this device: a name and an optional PIN.
# The PIN keeps other people who pick up the phone out of the game. It is not an
# online account, and it cannot protect files from someone with root access.

const PATH := "user://profile.cfg"
const SAVE_FOLDERS := ["user://npc_saves", "user://npc_memory"]
const ROUNDS := 20000
const FREE_TRIES := 5
const FIRST_WAIT := 30
const LONGEST_WAIT := 900

var path := PATH
var name := ""
var salt := ""
var digest := ""
var fails := 0
var locked_until := 0

func exists() -> bool:
	return not name.is_empty()

func has_pin() -> bool:
	return not digest.is_empty()

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	name = str(file.get_value("profile", "name", ""))
	salt = str(file.get_value("profile", "salt", ""))
	digest = str(file.get_value("profile", "digest", ""))
	fails = int(file.get_value("profile", "fails", 0))
	locked_until = int(file.get_value("profile", "locked_until", 0))

func save_profile() -> bool:
	var file := ConfigFile.new()
	for entry in [["name", name], ["salt", salt], ["digest", digest], ["fails", fails], ["locked_until", locked_until]]:
		file.set_value("profile", entry[0], entry[1])
	return file.save(path) == OK

static func valid_pin(pin: String) -> bool:
	if pin.length() < 4 or pin.length() > 6:
		return false
	for letter in pin:
		if not "0123456789".contains(letter):
			return false
	return true

static func clean_name(text: String) -> String:
	return text.strip_edges().left(20)

# An empty PIN makes a profile that opens with one tap.
func create(new_name: String, pin: String = "") -> bool:
	if clean_name(new_name).is_empty() or not (pin.is_empty() or valid_pin(pin)):
		return false
	name = clean_name(new_name)
	salt = ""
	digest = ""
	if not pin.is_empty():
		salt = Crypto.new().generate_random_bytes(16).hex_encode()
		digest = _hash(pin, salt)
	fails = 0
	locked_until = 0
	return save_profile()

static func _hash(pin: String, with_salt: String) -> String:
	var data := (with_salt + ":" + pin).to_utf8_buffer()
	var seed_bytes := with_salt.to_utf8_buffer()
	var context := HashingContext.new()
	for i in range(ROUNDS):
		context.start(HashingContext.HASH_SHA256)
		context.update(data)
		context.update(seed_bytes)
		data = context.finish()
	return data.hex_encode()

func wait_seconds(now: int = -1) -> int:
	return maxi(0, locked_until - _now(now))

func _now(now: int) -> int:
	return now if now >= 0 else int(Time.get_unix_time_from_system())

# True when the PIN opens the profile. Repeated mistakes cost ever longer waits.
func check(pin: String, now: int = -1) -> bool:
	if not has_pin():
		return true
	if wait_seconds(now) > 0:
		return false
	if _hash(pin, salt) == digest:
		fails = 0
		locked_until = 0
		save_profile()
		return true
	fails += 1
	if fails >= FREE_TRIES:
		var wait := mini(LONGEST_WAIT, FIRST_WAIT << mini(fails - FREE_TRIES, 10))
		locked_until = _now(now) + wait
	save_profile()
	return false

func tries_left() -> int:
	return maxi(0, FREE_TRIES - fails)

# The way out of a forgotten PIN: everything on the device goes with it.
func erase_everything(folders: Array = SAVE_FOLDERS) -> void:
	for folder in folders:
		var directory := DirAccess.open(folder)
		if directory != null:
			for file in directory.get_files():
				directory.remove(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	name = ""
	salt = ""
	digest = ""
	fails = 0
	locked_until = 0
