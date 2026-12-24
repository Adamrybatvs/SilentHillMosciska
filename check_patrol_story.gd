# Pan Awokado in the real cycle (story/outbreak.gd): away by day, there in the fog, through nightfall, shouting in
# the last minute, away again at dawn, and then the talk on the pitch starts with zakwasy.
# Godot --headless --fixed-fps 60 --path godot --script ../check_patrol_story.gd -- --siren=1 --fog-time=8 --night-time=75
extends SceneTree

var ok := true


func _initialize():
	run.call_deferred()


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 90:
		await physics_frame
	var him: Node = game.get_node("AwokadoPatrol")
	var atmo: Node = game.get_node("Atmosphere")
	var story: Node = game.get_node("Outbreak")
	var seen := {"day": 0, "fog": 0, "night": 0}
	var all := {"day": 0, "fog": 0, "night": 0}
	var shouts := {}
	var nights := false
	var turn := 0
	for i in 60 * 160:
		await physics_frame
		game.get_node("Sanity").madness = 0.0           # no GAME OVER: this is about the clock
		all[atmo.mode] += 1
		seen[atmo.mode] += 1 if him.out else 0
		if him.line_left > 0.0:
			shouts[him.line_key] = true
		if i % 240 == 0:                                 # the player wanders about
			turn += 1
			game.player.rotation.y += 1.3
		if atmo.mode == "night":
			nights = true
		elif nights:
			break
	print("frames there / in all: ", seen, " / ", all, "; said ", shouts.keys(), "; kills ", him.kills)
	expect("never by day", seen["day"] <= 1)
	expect("in the fog most of the time", seen["fog"] > all["fog"] * 0.6)
	expect("at night all the time", seen["night"] > all["night"] * 0.9)
	expect("the last minute called out", shouts.has("doliczony"))
	expect("the night came to its end", nights and story.phase == "day" or story.busy)
	for i in 30:
		await physics_frame
	expect("gone at dawn", not him.out and not him.man.is_visible_in_tree())
	expect("on the pitch he remembers his sore muscles", game.get_node("Lemiesz").awokado.slept)
	game.queue_free()
	await process_frame
	await process_frame
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
