## The village kit: what lies about by day, what Halinka gives for it, and what it does at night.
##   Bottles - BOTTLES of them lie at random SPOTS; new ones appear at every dawn and on Wednesday. Halinka
##             pays a zloty each, though not on Friday.
##   Finds   - FINDS: one jar from Marianna's store and one of Ewonka's pickle water on the steps of no. 21,
##             put out again together with the bottles.
##   Shop    - her conversation (characters/halinka/dialogue.json) and, while she is away, the note on her counter
##             (kartka.json) have answers with a "do"; serve() says what they do. Both use the same nodes.
##   Bag     - pickle water takes RELIEF off the madness bar, a candle keeps the spiders out of its light
##             (candle.gd), a jar of mayonnaise draws them away (bait.gd). Only at night; otherwise he
##             says why not ("use" in items.json).
## Dying gives back what he had at nightfall.
extends Node

const Things = preload("res://story/items.gd")
const Candle = preload("res://story/candle.gd")
const Bait = preload("res://story/bait.gd")
const BOTTLE := "Butelka zwrotna"
const COIN := "Złotówka"
const GOODS := {                                      # zlotys, the node that hands it over
	"Woda po ogórkach": [3, "kup_ogorki"],
	"Znicz": [4, "kup_znicz"],
	"Słoik majonezu": [5, "kup_majonez"],
}
const RELIEF := 25.0
const BOTTLES := 10
const CLEAR := 12.0                                   # metres round the player where none appears
const SPOTS := [                                      # x, z: found by rays, all within a step of the spiders' paths
	Vector2(-88.4, 23.4),                             # bus shelter, under the bench
	Vector2(-95.4, 22.4),                             # white stone by the path
	Vector2(-100.9, 4.5),                             # Krzychu's drive
	Vector2(-106.5, -26.5),                           # garages
	Vector2(-102.0, -20.6),                           # barn
	Vector2(-169.4, 13.1),                            # shop wall
	Vector2(-142.5, 18.6),                            # pump
	Vector2(-147.6, 15.9),                            # bend by the shop
	Vector2(6.5, 5.9),                                # Ewonka's fence
	Vector2(10.1, 21.6),                              # gate by the willow
	Vector2(-40.0, 21.8),                             # stone fence
	Vector2(-64.0, 21.3),                             # skip
	Vector2(65.1, 6.1),                               # no. 12
	Vector2(109.0, 7.8),                              # stone house
	Vector2(159.9, 20.8),                             # lilac on the way to the gallery
	Vector2(30.6, 17.6),                              # green fence
	Vector2(219.3, 18.5),                             # gallery steps
]
const FINDS := {                                      # on the steps of no. 21: x, z, half its height, the prompt
	"Słoik majonezu": [Vector2(-1.0, 3.9), 0.055, "Podpierdol Mariannie majonez"],
	"Woda po ogórkach": [Vector2(0.9, 3.5), 0.069, "Weź wodę po ogórkach od Ewonki"],
}
const NOTE_AT := Vector3(-176.45, 0.985, 13.0)

var main: Node
var player: Node
var atmo: Node
var sanity: Node
var spiders: Node
var halinka: Node3D
var post := Vector3.ZERO                              # where Halinka stands when she is in
var bottles := {}                                     # spot -> Interactable
var finds := {}                                       # name of a thing -> Interactable
var at_nightfall: Array[String] = []
var note: Interactable
var more_on_note := Callable()                        # story/first_fog.gd adds the socket to what the note offers
var extra := {}                                       # as GOODS, one piece of each: what the story sells (story/days.gd)
var caption := preload("res://ui/caption.gd").new()
var clink := AudioStreamPlayer.new()


func _ready() -> void:
	name = "Gear"
	main = get_parent()
	player = main.player
	sanity = main.get_node("Sanity")
	spiders = main.get_node("Spiders")
	halinka = main.get_node("Halinka")
	post = halinka.global_position
	add_child(caption)
	clink.bus = &"SFX"
	add_child(clink)
	_teach("Woda po ogórkach", _drink, func() -> bool: return _night() and sanity.madness > 0.0)
	_teach("Znicz", _light, _night)
	_teach("Słoik majonezu", _throw, _night)
	_write_note()
	await main.ready
	atmo = main.get_node("Atmosphere")
	atmo.mode_changed.connect(_on_mode)
	await get_tree().physics_frame                    # the ground must exist
	refill()


func _teach(thing: String, deed: Callable, when: Callable) -> void:
	player.bag.actions[thing] = func() -> void:
		player.inventory.erase(thing)
		caption.say(Things.texts[thing]["said"], Things.texts[thing].get("voice", ""))
		deed.call()
	player.bag.conditions[thing] = when


func _night() -> bool:
	return atmo != null and atmo.mode == "night"


func _on_mode(mode: String) -> void:
	if mode == "night":
		at_nightfall = player.inventory.duplicate()
	elif mode == "day":
		refill()


## After GAME OVER (ui/sanity.gd).
func restart_night() -> void:
	player.inventory.assign(at_nightfall)
	for thing in get_tree().get_nodes_in_group("candles") + get_tree().get_nodes_in_group("baits"):
		thing.queue_free()
	refill()


# ---------------------------------------------------------------- bottles
## With `near` (x, z) the free places closest to it are filled first, otherwise any.
func refill(near := Vector2.INF) -> void:
	var free := SPOTS.filter(func(p: Vector2) -> bool:
		return p not in bottles and p.distance_to(Vector2(player.global_position.x, player.global_position.z)) > CLEAR)
	free.shuffle()
	if near.is_finite():
		free.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(near) < b.distance_to(near))
	for p: Vector2 in free.slice(0, maxi(0, BOTTLES - bottles.size())):
		_lay(BOTTLE, p, 0.031, "Podnieś butelkę", bottles, p)
	for thing: String in FINDS:
		if thing not in finds:
			_lay(thing, FINDS[thing][0], FINDS[thing][1], FINDS[thing][2], finds, thing)


## Puts `thing` on the ground at `p` with its middle `up` above it; it stays in `lying` under `key` until taken.
func _lay(thing: String, p: Vector2, up: float, prompt: String, lying: Dictionary, key: Variant) -> void:
	var from := Vector3(p.x, 1.9, p.y)                # under the shelter's roof
	var hit := main.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1)) as Dictionary
	if hit.is_empty():
		return
	var item := Interactable.new()
	item.kind = "pickup"
	item.item_name = thing
	item.prompt = prompt
	item.reach = 2.6
	add_child(item)
	item.global_position = hit.position + Vector3.UP * up
	var model := Things.model(Things.texts[thing]["model"])
	model.rotation.y = randf() * TAU
	item.add_child(model)
	item.add_child(Things.glint())
	item.used.connect(func(_player: Node) -> void:
		lying.erase(key)
		_ring(1.0)
		item.queue_free())
	lying[key] = item


func _ring(pitch: float) -> void:
	clink.stream = preload("res://ui/bag/brzek.wav")
	clink.pitch_scale = pitch * randf_range(0.93, 1.08)
	clink.play()


# ---------------------------------------------------------------- the shop
## Gives the answers with a "do" in `talk` their meaning (ui/dialogue_box.gd calls them for the next node).
func serve(talk: Dictionary) -> void:
	var nodes: Dictionary = talk["nodes"]
	talk["deeds"] = {
		"kaucja": func(_answer: Dictionary) -> String: return _return_bottles(),
		"towar": func(_answer: Dictionary) -> String: return _shelf(nodes),
		"kup": func(answer: Dictionary) -> String: return _buy(answer["what"]),
	}


func _return_bottles() -> String:
	var n: int = player.inventory.count(BOTTLE)
	if n == 0:
		return "bez_butelek"
	for i in n:
		player.inventory.erase(BOTTLE)
		player.inventory.append(COIN)
	_ring(0.9)
	return "kaucja"


func _shelf(nodes: Dictionary) -> String:
	var answers := []
	var goods := extra.merged(GOODS)
	for thing: String in goods:
		answers.append({"text": "%s — %d zł" % [thing, goods[thing][0]], "do": "kup", "what": thing})
	answers.append({"text": "Nic więcej.   (W kieszeni: %d zł)" % player.inventory.count(COIN), "next": null})
	nodes["towar"]["choices"] = answers
	return "towar"


## `price` zlotys into the tin; false when he has not got that much.
func pay(price: int) -> bool:
	if player.inventory.count(COIN) < price:
		return false
	for i in price:
		player.inventory.erase(COIN)
	clink.stream = preload("res://characters/halinka/lada/drobne.wav")
	clink.pitch_scale = 1.0
	clink.play()
	return true


func _buy(thing: String) -> String:
	var goods: Array = extra.get(thing, GOODS.get(thing))
	if not pay(goods[0]):
		return "na_zeszyt"
	extra.erase(thing)
	player.inventory.append(thing)
	return goods[1]


## Halinka's own words for the days when she is hiding at home, or at the gallery.
func _write_note() -> void:
	note = Interactable.new()
	note.name = "Kartka"
	note.prompt = "Przeczytaj kartkę na ladzie"
	note.reach = 2.4
	add_child(note)
	note.global_position = NOTE_AT
	note.rotation.y = PI / 2 + 0.18                  # readable from the customers' side
	var sheet := MeshInstance3D.new()
	var paper := BoxMesh.new()
	paper.size = Vector3(0.21, 0.001, 0.15)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("e9e4d2")
	white.roughness = 0.9
	paper.material = white
	sheet.mesh = paper
	note.add_child(sheet)
	var ink := Label3D.new()
	ink.text = "ZARAZ WRACAM\nbutelki do skrzynki,\nkaucja w puszce. H."
	ink.font_size = 48
	ink.outline_size = 0
	ink.pixel_size = 0.00040
	ink.modulate = Color("1d2f7a")
	ink.shaded = true
	ink.rotation.x = -PI / 2
	ink.position.y = 0.002
	note.add_child(ink)
	note.add_child(Things.glint())
	note.used.connect(func(who: Node) -> void:
		var talk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/kartka.json"))
		serve(talk)
		if more_on_note.is_valid():
			more_on_note.call(talk)
		var box := DialogueBox.new()
		note.add_child(box)
		box.open(talk, "", null, who))


func _process(_dt: float) -> void:
	var away: bool = not halinka.is_visible_in_tree() or halinka.global_position.distance_to(post) > 1.5
	note.visible = away
	note.enabled = away


# ---------------------------------------------------------------- at night
func _drink() -> void:
	sanity.soothe(RELIEF)


## On the ground a step in front of him, or at his feet when there is a wall.
func _light() -> void:
	var candle := Candle.new()
	var ahead: Vector3 = -player.global_basis.z * 0.9
	var from: Vector3 = player.global_position + Vector3.UP * 1.1
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * 1.3, 1)).is_empty():
		ahead = Vector3.ZERO
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + ahead, from + ahead + Vector3.DOWN * 3.0, 1))
	add_child(candle)
	candle.global_position = hit.position if hit else player.global_position
	spiders.drive_off(candle)


func _throw() -> void:
	var bait := Bait.new()
	add_child(bait)
	var aim: Vector3 = -player.cam.global_basis.z
	bait.throw(player.cam.global_position + aim * 0.35, aim * 11.0 + Vector3.UP * 2.2)
	spiders.rest = maxf(spiders.rest, Bait.LIFE)      # nobody else takes up the chase meanwhile
