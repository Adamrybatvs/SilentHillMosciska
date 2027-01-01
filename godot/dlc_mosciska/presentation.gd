extends Node

## Keeps the original village's conversations out of the DLC instance.
const VOICE_BUS := &"DLC_Mosciska_NPC"
const ACTORS := ["krzychu", "ewonka", "halinka", "marysia", "stasiu", "mlody", "brutus", "marian", "henas", "awokado"]
var world: Node
var bus_created := false

func setup(game_world: Node) -> void:
	world = game_world
	# Podmień skrypt przed wejściem świata do drzewa sceny.
	var henas := world.get_node_or_null("Henas")
	if henas != null:
		henas.set_script(preload("res://dlc_mosciska/henas_performance.gd"))
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, VOICE_BUS)
	AudioServer.set_bus_mute(index, true)
	bus_created = true
	get_tree().node_added.connect(_on_node_added)
	world.set_meta("dlc_hide_hud", true)

func configure_existing() -> void:
	for child in world.get_children():
		_configure_actor(child)

func _is_actor(node: Node) -> bool:
	var script := node.get_script() as Script
	if script == null:
		return false
	var path := script.resource_path
	if path == "res://dlc_mosciska/henas_performance.gd":
		return true
	if path == "res://npc.gd":
		return true
	for actor in ACTORS:
		if path.begins_with("res://characters/" + actor + "/"):
			return true
	return false

func _on_node_added(node: Node) -> void:
	if node is Node3D and _is_actor(node):
		_configure_actor.call_deferred(node)

func _configure_actor(node: Node) -> void:
	if not is_instance_valid(node) or not is_instance_valid(world) or not world.is_ancestor_of(node) or not _is_actor(node):
		return
	node.set_meta("dlc_no_dialogue", true)
	var properties := {}
	for property in node.get_property_list():
		properties[str(property.name)] = true
	for key in ["voice", "speaker", "singing"]:
		if properties.has(key):
			var sound = node.get(key)
			if sound is AudioStreamPlayer3D or sound is AudioStreamPlayer:
				sound.bus = VOICE_BUS
	if node.get_script().resource_path == "res://dlc_mosciska/henas_performance.gd":
		return
	for key in ["talk_hint", "sub_box"]:
		if properties.has(key):
			var item = node.get(key)
			if item is CanvasItem:
				item.hide()
				if not item.visibility_changed.is_connected(_keep_hidden.bind(item)):
					item.visibility_changed.connect(_keep_hidden.bind(item))

func _keep_hidden(item: CanvasItem) -> void:
	if is_instance_valid(item) and item.visible:
		item.hide()

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if bus_created:
		var index := AudioServer.get_bus_index(VOICE_BUS)
		if index > 0:
			AudioServer.remove_bus(index)


