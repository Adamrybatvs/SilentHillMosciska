## Wednesday, the first fog: from the shelter floor to the first night (story/outbreak.gd). Five goals, one after another and
## without a clock:
##   PHONE   - it buzzes under the bench. The recording on it (phone.gd): Krzychu curses the village. Then the battery dies
##   LEAVE   - out of the village, whichever way: the mist brings him back to the bus stop
##   KRZYCHU - he stands at the end of his drive and denies everything until he hears it
##   CHARGE  - the socket in the shop costs a zloty, and Halinka's note gives the phone back only to those who buy a candle.
##             Five bottles in all; if they have been spent on something else, new ones appear
##   TAPE    - Krzychu says the curse again, aloud: siren, night
## The words and the names of their recordings are in fog.json; the hero's own are characters/player/voice/sr_*.mp3.
extends Node

const Things = preload("res://story/items.gd")
enum Stage { PHONE, LEAVE, KRZYCHU, CHARGE, TAPE, CURSED }

const UNDER_BENCH := Vector3(-89.5, 0.092, 23.57)     # against the plinth, whose front is at z 23.65
const SOCKET := Vector3(-176.55, 0.97, 13.54)         # on Halinka's counter, between the scale and the coin tray
const BY_SHOP := Vector2(-135.0, 12.0)                # the bottles lie round here, between the shop and the bus stop
const RINGS := 16.9                                   # seconds after waking up, when he has asked where his phone is
const DEAD := "Zdechły telefon"
const ALIVE := "Mój telefon"
const CANDLE := "Znicz"
const POWER := 1                                      # zloty
const CHARGE_TIME := 60.0

var stage := Stage.PHONE
var story: Node
var main: Node
var player: Node
var krzychu: Node
var gear: Node
var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://story/fog.json"))
var caption := preload("res://ui/caption.gd").new()
var phone: Interactable
var plugged: Interactable                             # the phone on the counter
var charge := 0.0                                     # 0..1
var asked_price := false
var awake := 0.0
var look_left := 0.0


func _ready() -> void:
	name = "FirstFog"
	story = get_parent()
	main = story.main
	player = main.player
	gear = main.gear
	krzychu = main.get_node("Krzychu")
	add_child(caption)
	phone = preload("res://story/phone.gd").new()
	phone.item_name = DEAD                            # by the time he puts it away
	phone.position = UNDER_BENCH
	phone.rotation.y = 1.4
	add_child(phone)
	phone.heard.connect(_heard)
	gear.more_on_note = _power
	_settle()


## The brothers in their drive, and other bottles than on Friday: enough of them on the way to the shop.
func _settle() -> void:
	for i in 2:                                       # the ground must exist, when the game starts here
		await get_tree().physics_frame
	krzychu.keep_at("mouth")
	main.get_node("Stasiu").keep_beside()
	for bottle: Node in gear.bottles.values():
		bottle.queue_free()
	gear.bottles.clear()
	gear.refill(BY_SHOP)


func _enter(next: Stage) -> void:
	stage = next
	match stage:
		Stage.LEAVE:
			_talk("idziesz")
		Stage.KRZYCHU:
			_talk("start")
		Stage.CHARGE:
			_talk("czeka")
		Stage.TAPE:
			_talk("wrociles")
	_goal()


func _goal() -> void:
	var text := ""
	match stage:
		Stage.PHONE:
			text = "Coś brzęczy pod ławką. Podnieś telefon."
		Stage.LEAVE:
			text = "Spierdalaj z Mościsk. Kierunek dowolny, byle daleko."
		Stage.KRZYCHU:
			text = "Zapytaj Krzycha, co nagadał we wtorek.\nStoi na wjeździe po drugiej stronie drogi. Z wiaty w lewo."
		Stage.CHARGE:
			text = _charge_goal()
		Stage.TAPE:
			text = "Puść Krzychowi nagranie. Stoi tam, gdzie stał."
	story.objective.text = "ŚRODA   /   Mgła\n" + text
	story.objective.show()


func _charge_goal() -> String:
	var pocket := "W kieszeni: %d zł, butelek: %d." % [player.inventory.count(gear.COIN), player.inventory.count(gear.BOTTLE)]
	if plugged == null:
		return "Naładuj telefon w sklepie. Od Krzycha drogą w lewo, do zakrętu." \
				+ ("\nPrąd: %d zł. Butelki zwrotne leżą po całej wsi. %s" % [POWER, pocket] if asked_price else "")
	var how := "Telefon naładowany." if charge >= 1.0 else "Telefon się ładuje: %d%%." % int(charge * 100.0)
	if player.inventory.has(CANDLE):
		return how + ("\nZabierz go z lady." if charge >= 1.0 else "")
	return how + "\nHalinka odda go przy zakupie znicza: %d zł. %s" % [gear.GOODS[CANDLE][0], pocket]


func _process(dt: float) -> void:
	match stage:
		Stage.PHONE:
			awake += dt
			if not phone.enabled and phone.visible and awake > RINGS:
				phone.ring()
				_think("brzeczy")
				_goal()
		Stage.CHARGE:
			charge = minf(1.0, charge + (dt / CHARGE_TIME if plugged else 0.0))
			look_left -= dt
			if look_left <= 0.0:
				look_left = 0.5
				_goal()
				_keep_bottles()
		Stage.TAPE:
			# The siren does not let him finish.
			var talk: DialogueBox = krzychu.dialogue
			if talk and talk.node_id == "klatwa" and talk.finished():
				_curse()


func _think(what: String) -> void:
	caption.say(texts["Ty"][what], "sr_" + what)


# ---------------------------------------------------------------- the phone, the road
func _heard() -> void:
	_enter(Stage.LEAVE)
	_think("chiny")


## The mist has brought him back to the bus stop. True when that was what the story waited for.
func back_again() -> bool:
	if stage != Stage.LEAVE:
		return false
	story._show_note("Ten sam przystanek. Tak jak na nagraniu.\nZ Mościsk nie da się wyjechać.", 4.0, "note_escape")
	_enter(Stage.KRZYCHU)
	_understands()
	return true


## The thought comes when the note has left the screen, unless he is with Krzychu by then.
func _understands() -> void:
	await get_tree().create_timer(2.0, false).timeout
	while story.note.modulate.a > 0.01:
		await get_tree().process_frame
	if stage == Stage.KRZYCHU:
		_think("petla")


# ---------------------------------------------------------------- Krzychu
func _talk(start: String) -> void:
	var talk: Dictionary = texts["Krzychu"].duplicate()
	talk["start"] = start
	talk["done"] = _talked
	talk["mouths"] = {talk["nodes"]["tasma"]["speaker"]: phone.tape}
	krzychu.set_meta(&"dialogue_override", talk)


func _talked(node: String) -> void:
	phone.tape.stop()
	if stage == Stage.KRZYCHU and node == "zdechl":
		_enter(Stage.CHARGE)
	elif stage == Stage.TAPE and node == "klatwa":
		_curse()


func _curse() -> void:
	stage = Stage.CURSED
	krzychu.remove_meta(&"dialogue_override")
	gear.more_on_note = Callable()
	story._first_evening()
	await get_tree().create_timer(1.4, false).timeout
	if krzychu.dialogue:
		krzychu.dialogue.close()
	var last: Dictionary = texts["Krzychu"]["nodes"]["o_kurwa"]
	caption.say("Krzychu  —  " + last["text"], "res://characters/krzychu/" + last["voice"][0], krzychu.voice)
	await get_tree().create_timer(6.0, false).timeout
	krzychu.let_go()
	main.get_node("Stasiu").stays = false
	phone.reparent(story)                             # it still plays from the bag
	queue_free()


# ---------------------------------------------------------------- the shop
## Puts the socket on Halinka's note (gear.gd).
func _power(talk: Dictionary) -> void:
	if stage != Stage.CHARGE or plugged:
		return
	var nodes: Dictionary = talk["nodes"]
	nodes.merge(texts["Kartka"].duplicate(true))
	for id in ["start", "kaucja"]:
		nodes[id]["choices"].push_front({"text": "Podłącz telefon do gniazdka za ladą.", "do": "prad"})
	talk["deeds"]["prad"] = _plug_in


func _plug_in(_answer: Dictionary) -> String:
	asked_price = true
	if not gear.pay(POWER):
		return "prad_drogo"
	player.inventory.erase(DEAD)
	plugged = Interactable.new()
	plugged.name = "TelefonNaLadzie"
	plugged.prompt = "Weź telefon"
	plugged.reach = 2.4
	add_child(plugged)
	plugged.global_position = SOCKET
	plugged.rotation.y = PI / 2 - 0.2
	plugged.add_child(Things.model("telefon"))
	plugged.used.connect(_unplug)
	return "prad"


func _unplug(_player: Node) -> void:
	if charge < 1.0:
		caption.say(texts["Ty"]["ladowanie"] % int(charge * 100.0), "sr_ladowanie")
	elif not player.inventory.has(CANDLE):
		_think("bez_znicza")
	else:
		plugged.queue_free()
		player.inventory.append(ALIVE)
		player.bag.actions[ALIVE] = phone.listen
		_think("naladowany")
		_enter(Stage.TAPE)


## He may have spent the zlotys on something else: enough bottles for what he still has to pay must be left.
func _keep_bottles() -> void:
	var due: int = (0 if plugged else POWER) + (0 if player.inventory.has(CANDLE) else gear.GOODS[CANDLE][0])
	if player.inventory.count(gear.COIN) + player.inventory.count(gear.BOTTLE) + gear.bottles.size() < due:
		gear.refill(BY_SHOP)
