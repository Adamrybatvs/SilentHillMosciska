## A thing the player uses with E (input action "interact"): pick it up, read it, or anything a
## script connects to `used`. Place the node at the thing itself (its centre is what the player
## has to look at). player.gd shows "[E]  <prompt>" when it is within `reach` metres of the eye,
## near the middle of the view and not behind a wall, and calls interact() on E.
##   kind "pickup": adds `item_name` (or the node name) to player.inventory and hides the node.
##   kind "read":   opens a DialogueBox with `title` above and `text`; E, Space, Enter or Esc closes it.
##   kind "use":    only emits `used`; the connected script does the rest.
## `used` is emitted for every kind, after the built-in behaviour.
class_name Interactable
extends Node3D

signal used(player: Node)

@export_enum("use", "pickup", "read") var kind := "use"
@export var prompt := ""                 ## text after "[E]"; empty = a default for the kind
@export var item_name := ""              ## pickup: name put in player.inventory
@export var title := ""                  ## read: heading above the text
@export_multiline var text := ""         ## read: the text shown
@export var reach := 2.0                 ## metres from the player's eye
@export var enabled := true
@export var once := false                ## read / use: only the first time


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if prompt != "":
		return prompt
	match kind:
		"pickup":
			return "Podnieś" + (" " + item_name if item_name != "" else "")
		"read":
			return "Przeczytaj"
	return "Użyj"


func interact(player: Node) -> void:
	if not enabled:
		return
	match kind:
		"pickup":
			var list = player.get("inventory")
			if list is Array:
				list.append(item_name if item_name != "" else String(name))
			enabled = false
			visible = false
		"read":
			var box := DialogueBox.new()
			add_child(box)
			box.open({"speaker": title, "start": "start", "nodes": {"start": {"text": text, "end": true}}},
				"", null, player)
	if once:
		enabled = false
	used.emit(player)
