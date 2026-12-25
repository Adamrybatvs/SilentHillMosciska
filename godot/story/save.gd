## The saved game: one file, which story/outbreak.gd writes when he wakes up on Wednesday, after the comic, and at each of the
## story's four dawns. "Wczytaj grę" on the title screen (ui/title/title.gd) leaves what it has read in `waiting`, and the story of the next game takes it from there.
##   day        0..3, see DAYS: the day that has just dawned; WEDNESDAY: he wakes up in the fog
##   at, turn   where he stands (his feet) and which way he looks
##   inventory  the names of his things
##   knows      whether Mikuś has told him who spilled the wine
##   score      spiders killed
##   crossings  how often the mist has brought him back
##   said       what he has already muttered about the village (story/thoughts.gd)
## Everything else in the village starts afresh then anyway.
extends RefCounted

const DAYS := ["Czwartek", "Piątek", "Sobota", "Niedziela"]
const WEDNESDAY := -1
const FILE := "user://zapis.json"
const VERSION := 1

static var file := FILE
static var waiting := {}


## The check scripts play through dawns too, and none of them may write over the player's own game: they save only
## after giving `file` another name.
static func may_write() -> bool:
	return file != FILE or Engine.get_main_loop().get_script() == null


## The old file stays until the new one has been written and read back.
static func write(game: Dictionary) -> bool:
	var data := game.duplicate()
	data["version"] = VERSION
	data["when"] = Time.get_datetime_string_from_system()
	var fresh := file + ".new"
	var out := FileAccess.open(fresh, FileAccess.WRITE)
	if out == null:
		push_warning("Save: cannot write %s (%s)" % [fresh, error_string(FileAccess.get_open_error())])
		return false
	out.store_string(JSON.stringify(data, "\t"))
	out.close()
	if _read(fresh).is_empty():
		return false
	return DirAccess.rename_absolute(fresh, file) == OK


## The saved game, or {} when there is none that can be used.
static func read() -> Dictionary:
	return _read(file)


static func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not _sound(json.data):
		push_warning("Save: %s cannot be used" % path)
		return {}
	return json.data


static func _sound(game: Variant) -> bool:
	if not game is Dictionary or game.get("version") != VERSION:
		return false
	for key: String in ["day", "turn", "score", "crossings"]:
		if not game.get(key) is float:
			return false
	for key: String in ["at", "inventory", "said"]:
		if not game.get(key) is Array:
			return false
	var day := int(game["day"])                       # JSON knows only floats, and 1.0 is not in range(4)
	return day == game["day"] and day >= WEDNESDAY and day < DAYS.size() and game.get("knows") is bool and game.get("when") is String \
			and game["at"].size() == 3 and game["at"].all(func(x: Variant) -> bool: return x is float) \
			and (game["inventory"] + game["said"]).all(func(x: Variant) -> bool: return x is String)


## What the title screen calls it.
static func title(game: Dictionary) -> String:
	var when := Time.get_datetime_dict_from_datetime_string(game["when"], false)
	var morning: String = "Środa we mgle" if game["day"] == WEDNESDAY else DAYS[int(game["day"])] + " o świcie"
	return "%s   ·   %d.%02d, %02d:%02d" % [morning, when["day"], when["month"], when["hour"], when["minute"]]


## What the title screen has left for the game that is just starting; only once.
static func take() -> Dictionary:
	var game := waiting
	waiting = {}
	return game
