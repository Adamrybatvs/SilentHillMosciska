extends Node3D

## Starts the existing game world as the DLC's shared foundation.
## New DLC characters and story nodes can be added alongside OriginalGameWorld.
const ORIGINAL_GAME_SCENE := "res://main.tscn"
const ENTRY := "res://dlc_mosciska/entry.tscn"
const SAVE_PATH := "user://dlc_saves/dlc_mosciska.json"
const SAVE_INTERVAL := 8.0
const LoadingScreen := preload("res://dlc_mosciska/loading_screen.gd")
const Presentation := preload("res://dlc_mosciska/presentation.gd")

var world: Node
var player: CharacterBody3D
var intro: Node
var save_left := SAVE_INTERVAL
var restoring := false
var loading_screen: LoadingScreen
var presentation: Node

func _ready() -> void:
	Engine.set_meta("dlc_menu_return", "dlc_mosciska")
	var resume := str(Engine.get_meta("dlc_resume_entry", "")) == ENTRY
	if Engine.has_meta("dlc_resume_entry"):
		Engine.remove_meta("dlc_resume_entry")
	restoring = resume
	loading_screen = LoadingScreen.new()
	add_child(loading_screen)
	loading_screen.back_requested.connect(_back_to_title)
	# Let the loading screen draw before requesting or instantiating the world.
	await get_tree().process_frame
	await get_tree().process_frame
	await _load_world(resume)

func _load_world(resume: bool) -> void:
	loading_screen.set_progress(0.04)
	# Some of the original game's scripts preload imported assets. Load them on
	# the main thread so their dependencies are initialized reliably.
	await loading_screen.wait_until(0.04)
	var packed := load(ORIGINAL_GAME_SCENE) as PackedScene
	if packed == null:
		push_error("Nie znaleziono głównej sceny gry: " + ORIGINAL_GAME_SCENE)
		loading_screen.show_error("Brak głównej sceny gry.")
		return
	loading_screen.set_progress(0.84)
	await loading_screen.wait_until(0.83)
	world = packed.instantiate()
	world.set_script(preload("res://dlc_mosciska/dlc_world.gd"))
	(world.get_node("Spiders") as Node3D).set_script(preload("res://dlc_mosciska/empty_spiders.gd"))
	world.name = "OriginalGameWorld"
	world.set_meta("dlc_loading", true)
	# Mikuś belongs to the base game's night encounters, not this DLC.
	# Remove him before the world enters the tree so he never starts or connects signals.
	var mikus := world.get_node_or_null("Mikus")
	if mikus != null:
		world.remove_child(mikus)
		mikus.free()
	presentation = Presentation.new()
	add_child(presentation)
	presentation.setup(world)
	add_child(world)
	presentation.configure_existing()
	player = world.get_node_or_null("Player") as CharacterBody3D
	loading_screen.set_progress(0.95)
	if resume:
		world.set_meta("dlc_loading", false)
		await get_tree().process_frame
		await get_tree().process_frame
		_restore_game()
		restoring = false
	await loading_screen.finish()
	world.set_meta("dlc_loading", false)

func _back_to_title() -> void:
	get_tree().change_scene_to_file("res://ui/title/title.tscn")

func _process(delta: float) -> void:
	if not _ready_to_save():
		return
	save_left -= delta
	if save_left <= 0.0:
		_save_game()
		save_left = SAVE_INTERVAL

func _notification(what: int) -> void:
	# Opening the pause menu also saves the current position before returning to the title.
	if what == NOTIFICATION_PAUSED and _ready_to_save():
		_save_game()

func _ready_to_save() -> bool:
	if restoring or not is_instance_valid(world) or not is_instance_valid(player):
		return false
	if not is_instance_valid(intro):
		intro = world.get_node_or_null("LasDrzewaZycia/CutscenkaWypadku")
	return intro != null and intro.get("_finished") == true and not bool(intro.call("is_zenon_sequence_active"))

func _save_game() -> void:
	var camera := player.get("cam") as Camera3D
	if camera == null:
		return
	var pos := player.global_position
	var forward := -camera.global_basis.z
	var atmo := world.get_node_or_null("Atmosphere")
	var director := world.get_node_or_null("StoryDirector")
	var data := {"version": 1, "when": Time.get_datetime_string_from_system(),
		"at": [pos.x, pos.y, pos.z], "forward": [forward.x, forward.y, forward.z],
		"zenon_dialogue_done": bool(intro.call("is_zenon_dialogue_done")),
		"zenon_ambush_seen": bool(intro.call("is_zenon_ambush_seen")),
		"zenon_ritual_seen": bool(intro.call("is_zenon_ambush_seen")),
		"story_stage": int(director.call("get_stage")) if director != null else 0,
		"player_hp": float(director.call("get_hp")) if director != null else 65.0,
		"inventory": player.get("inventory"), "torch": atmo != null and atmo.get("torch_on") == true}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://dlc_saves"))
	var fresh := SAVE_PATH + ".new"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		push_warning("Nie można zapisać postępu DLC.")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	DirAccess.rename_absolute(fresh, SAVE_PATH)

func _restore_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH) or player == null:
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary or data.get("version") != 1:
		return
	for key in ["at", "forward"]:
		if not data.get(key) is Array or data[key].size() != 3:
			return
		if not data[key].all(func(v): return v is float):
			return
	if not data.get("inventory") is Array or not data["inventory"].all(func(v): return v is String):
		return
	intro = world.get_node_or_null("LasDrzewaZycia/CutscenkaWypadku")
	if intro == null:
		return
	intro.call("_finish_cutscene")
	intro.call("set_zenon_dialogue_done", bool(data.get("zenon_dialogue_done", false)), bool(data.get("zenon_ritual_seen", false)))
	var pos := Vector3(data["at"][0], data["at"][1], data["at"][2])
	var forward := Vector3(data["forward"][0], data["forward"][1], data["forward"][2]).normalized()
	if forward.length_squared() < 0.5:
		forward = Vector3.FORWARD
	player.call("place", pos + Vector3.UP * 1.65, forward)
	var inventory: Array = player.get("inventory")
	inventory.assign(data["inventory"])
	if not inventory.has("Latarka"):
		inventory.append("Latarka")
	var atmo := world.get_node_or_null("Atmosphere")
	if atmo != null:
		atmo.call("set_flashlight", bool(data.get("torch", false)))
	var director := world.get_node_or_null("StoryDirector")
	if director != null:
		director.call("restore_stage", int(data.get("story_stage", 0)), float(data.get("player_hp", 65.0)))

