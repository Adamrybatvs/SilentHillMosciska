# How hard is the last night (godot/story/days.gd, HOLD seconds by the table)? A simple player stands at the table, turns to
# whatever comes near and hits it with the plank, --react seconds after he could notice it (99: he only stands there).
# Godot_console --headless --fixed-fps 60 --path godot --script ../check_last_night.gd -- --no-intro --react=0.5 --seed=1
extends SceneTree

const TURN := 5.0                                     # rad/s
const HEARS := 7.0                                    # metres

var game: Node3D
var player: Node
var days: Node


func _initialize() -> void:
	run.call_deferred()


func arg(what: String, usual: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + what + "="):
			return float(a.trim_prefix("--" + what + "="))
	return usual


func until(test: Callable) -> void:
	while not test.call():
		await process_frame


## [where to hit, how pressing] of all that is after him.
func threats() -> Array:
	var eye: Vector3 = player.cam.global_position
	var out := []
	var pack: Node = game.get_node("Spiders")
	for s: Node3D in pack.spiders + pack.hunters:
		if s.visible and s.state not in ["off", "gone", "crushed", "latch"]:
			out.append([s, s.global_position + s.global_basis.y * 0.25])
	for c in get_nodes_in_group("centipedes"):
		if c.visible and c.state != "dead":
			out.append([c, c.head.global_position])
	for b in get_nodes_in_group("storks"):
		if b.visible and b.state == "sit" and b.reach > 0.3:
			out.append([b, b.head.global_position])
	return out.filter(func(x: Array) -> bool: return x[1].distance_to(eye) < HEARS)


func run() -> void:
	seed(int(arg("seed", 1)))
	var react := arg("react", 0.5)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	var story: Node = game.get_node("Outbreak")
	player = game.player
	await create_timer(0.2).timeout
	story.first_fog.queue_free()
	story.get_node("Hangover").elapsed = 1000.0
	story._first_evening()
	days = story.days
	for i in 3:
		days.dawn()
	story.siren.stop()
	player.inventory.append(days.WINE)
	story._nightfall()
	var place: Vector3 = days.table.global_position + Vector3(0.1, 1.67, 1.7)
	player.place(place, Vector3(0, -0.2, -1))
	await until(func(): return story.phase == "night" and not story.busy)
	days._at_table(player)
	var sanity: Node = game.get_node("Sanity")
	var pack: Node = game.get_node("Spiders")
	var noticed := {}
	var t := 0.0
	var before := 0.0
	var log := []
	while days.stage == days.Stage.DRINK and not sanity.over:
		await physics_frame
		t += 1.0 / 60.0
		if sanity.madness > before:
			log.append("%d s" % t)
		before = sanity.madness
		if player.stunned > 0.0:
			noticed.clear()
			continue
		var at: Vector3 = days.table.global_position + Vector3(0.1, 0, 1.7)
		if player.global_position.distance_to(at) > 1.2:          # carried off or thrown down: back to the table
			var home: Vector3 = at - player.global_position
			player.global_position += Vector3(home.x, 0, home.z).normalized() * 3.0 / 60.0
		if react > 90.0:
			continue
		var best: Array = []
		var here := {}
		for x: Array in threats():
			here[x[0]] = noticed.get(x[0], 0.0) + 1.0 / 60.0
			if here[x[0]] >= react and (best.is_empty() or x[1].distance_to(player.cam.global_position) < best[1].distance_to(player.cam.global_position)):
				best = x
		noticed = here
		if best.is_empty():
			continue
		var to: Vector3 = best[1] - player.cam.global_position
		var yaw := atan2(-to.x, -to.z)
		player.rotation.y = rotate_toward(player.rotation.y, yaw, TURN / 60.0)
		player.cam.rotation.x = rotate_toward(player.cam.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), TURN / 60.0)
		if to.length() < 2.8 and absf(angle_difference(player.rotation.y, yaw)) < 0.4:
			player.plank.swing()
	print("last night: react %.1f s, seed %d: %s after %.0f of %.0f s, madness %.0f, killed %d spiders, hurt at %s" % [react, int(arg("seed", 1)),
			"GAME OVER" if sanity.over else "held out", t, days.HOLD, sanity.madness, pack.score, log])
	quit()
