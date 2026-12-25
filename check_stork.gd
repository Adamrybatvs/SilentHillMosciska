# Pictures and measurements of the night stork.
# Run (windowed): Godot_console --path godot --script ../check_stork.gd -- --no-story --shots= --out=<folder> --where=studio|game|cost|first|shots [--views=a,b] [--light=soft,torch]
# Behaviour (headless is enough): ... --headless --fixed-fps 60 ... --where=reach|attack|fight|flee
extends SceneTree

const VIEWS := {                       # camera, point looked at, fov, reach
	"whole": [Vector3(1.5, 1.35, -2.4), Vector3(0.0, 1.05, -0.2), 46.0, 0.0],
	"side": [Vector3(2.9, 1.1, -0.3), Vector3(0.0, 1.05, -0.3), 46.0, 0.0],
	"below": [Vector3(0.5, -1.6, -2.6), Vector3(0.0, 1.05, -0.3), 40.0, 0.2],
	"back": [Vector3(-1.4, 1.7, 1.9), Vector3(0.0, 1.05, 0.0), 44.0, 0.0],
	"rise": [Vector3(0.6, 0.6, -3.1), Vector3(0.0, 1.35, -0.3), 52.0, 0.5],
	"riseside": [Vector3(3.1, 1.3, -1.2), Vector3(0.0, 1.35, -0.4), 50.0, 0.5],
	"face": [Vector3(0.75, 1.75, -1.75), Vector3(0.20, 1.90, -0.98), 34.0, 0.5],
	"profile": [Vector3(0.95, 1.95, -1.25), Vector3(0.20, 1.86, -1.12), 40.0, 0.5],
	"belly": [Vector3(0.25, 0.55, -1.0), Vector3(0.0, 0.92, -0.05), 36.0, 0.5],
	"feet": [Vector3(0.5, 0.45, -0.85), Vector3(0.0, 0.12, -0.05), 36.0, 0.0],
	"wing": [Vector3(1.5, 1.2, -1.1), Vector3(0.45, 1.0, 0.0), 40.0, 0.5],
	"eyes": [Vector3(0.0, 0.4, -4.4), Vector3(0.0, 1.0, -0.3), 75.0, 1.0],
}
var out := ""
var ok := true


func _initialize() -> void:
	run.call_deferred()


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.trim_prefix("--" + name + "=")
	return fallback


func frames(n: int) -> void:
	for i in n:
		await process_frame


func save(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func expect(what: String, cond: bool) -> void:
	print(("ok    " if cond else "FAIL  ") + what)
	ok = ok and cond


func run() -> void:
	out = arg("out", ProjectSettings.globalize_path("res://../out/stork"))
	DirAccess.make_dir_recursive_absolute(out)
	seed(7)
	root.msaa_3d = Viewport.MSAA_2X
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	match arg("where", "studio"):
		"studio": await studio()
		"game": await game()
		"cost": await cost()
		"first": await first()
		"reach": await reach_()
		"attack": await attack()
		"fight": await fight()
		"flee": await flee()
		"shots": await shots()
	print("stork: ", "all ok" if ok else "FAILED")
	quit(0 if ok else 1)


class Stage extends Node3D:
	var player := self                 # stork.gd looks for its camera there
	var cam := Camera3D.new()


func studio() -> void:
	root.size = Vector2i(1200, 900)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.86, 1.0)
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 2.0
	we.environment = e
	world.add_child(we)
	var suns: Array[DirectionalLight3D] = []
	for l in [[Vector3(1.6, 2.2, -1.9), 1.15, Color(0.98, 0.98, 1.0), true], [Vector3(-2.2, 1.1, -1.0), 0.45, Color(1.0, 0.80, 0.55), false],
			[Vector3(-0.6, 1.6, 2.0), 0.6, Color(0.9, 0.95, 1.0), false]]:
		var d := DirectionalLight3D.new()
		world.add_child(d)
		d.look_at_from_position(l[0], Vector3.ZERO)
		d.light_energy = l[1]
		d.light_color = l[2]
		d.shadow_enabled = l[3]
		d.directional_shadow_max_distance = 9.0
		suns.append(d)
	var ground := MeshInstance3D.new()
	ground.mesh = BoxMesh.new()
	ground.mesh.size = Vector3(4, 0.1, 3)
	ground.position = Vector3(0, -0.05, 1.28)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.20, 0.19, 0.18)
	ground.material_override = gm
	world.add_child(ground)
	var bird: Node3D = load("res://characters/stork.gd").new()
	var stage := Stage.new()
	world.add_child(stage)
	stage.cam.near = 0.05
	stage.add_child(stage.cam)
	stage.cam.current = true
	var sky := Node.new()              # stands in for fog_town.gd
	sky.name = "Atmosphere"
	var fake := GDScript.new()
	fake.source_code = "extends Node\nsignal mode_changed(m: String)\nvar mode := \"night\"\n"
	fake.reload()
	sky.set_script(fake)
	stage.add_child(sky)
	stage.add_child(bird)
	bird.set_physics_process(false)
	bird.show()
	var size: float = bird.SIZE
	var cam := stage.cam
	var torch := SpotLight3D.new()                         # the player's, from atmosphere/fog_town.gd
	torch.position = Vector3(0.18, -0.2, 0.05)
	torch.light_color = Color(1.0, 0.92, 0.78)
	torch.light_energy = 4.5
	torch.spot_range = 28.0
	torch.spot_angle = 26.0
	torch.spot_attenuation = 1.05
	torch.shadow_enabled = true
	cam.add_child(torch)
	await frames(3)
	for light in arg("light", "soft,torch").split(","):
		var soft := light == "soft"
		e.background_color = Color(0.30, 0.29, 0.27) if soft else Color(0.004, 0.005, 0.007)
		e.ambient_light_energy = 0.55 if soft else 0.02
		for l in suns:
			l.visible = soft
		torch.visible = not soft
		for v in arg("views", ",".join(VIEWS.keys())).split(","):
			var view: Array = VIEWS[v]
			cam.look_at_from_position(view[0] * size, view[1] * size)
			cam.fov = view[2]
			bird.reach = view[3]
			bird.elapsed = 2.35
			bird.tilt = 0.14 if view[3] > 0.61 else -0.51
			var eye: Vector3 = view[0] * size if view[3] > 0.6 else Vector3(0.6, -1.0, -4.0)
			var face_at: Vector3 = eye + (Vector3(0, 1.3, -0.3) * size - eye).normalized() * bird.FACE
			bird.target = bird.to_local(face_at)
			if view[3] > 0.6:
				cam.look_at_from_position(eye, face_at + Vector3(0, 0.05, 0))
			bird.pose(eye if v not in ["face", "profile"] else Vector3(0.3, 1.2, -4.0), 0.0)
			await frames(5)
			await save("%s_%s" % [light, v])


## The real game at night with the player standing where the bird comes to him.
func start() -> Node:
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	current_scene = g
	await create_timer(1.0).timeout
	g.get_node("Atmosphere").set_mode("night")
	for n in ["Spiders", "Centipede", "Mikus"]:
		if g.has_node(n):
			g.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
	return g


func perch(g: Node) -> Node3D:
	var bird: Node3D = g.get_node("Stork")
	g.player.set_physics_process(false)
	var spots := [Vector3(0, 0, 9), Vector3(26, 0, 17), Vector3(34, 0, 17), Vector3(42, 0, 17), Vector3(-40, 0, 3), Vector3(-30, 0, 3)]
	for i in int(arg("spot", "0")):                      # start from another part of the street
		spots.append(spots.pop_front())
	for spot: Vector3 in spots:
		g.player.global_position = Vector3(spot.x, g.player.global_position.y, spot.z)
		bird.reset_perch()
		for i in 130:
			await physics_frame
			if bird.visible:
				return bird
	return null


## Walks the player towards the bird until it can reach him; returns the distance.
func approach(g: Node, bird: Node3D) -> float:
	var player: Node3D = g.player
	for i in 400:
		var flat: Vector3 = bird.global_position + bird.global_basis.z * -2.6 - player.global_position
		flat.y = 0.0
		if flat.length() > 0.3:
			player.global_position += flat.normalized() * minf(0.05, flat.length())
		player.cam.look_at(bird.head.global_position)
		await physics_frame
		if bird.reach > 0.2:
			break
	return bird.global_position.distance_to(player.cam.global_position)


func reach_() -> void:
	var g := await start()
	var bird := await perch(g)
	expect("it finds a roof", bird != null)
	if bird == null:
		return
	print("on the roof at ", bird.global_position, ", ", snappedf(bird.global_position.distance_to(g.player.cam.global_position), 0.1), " m from the player")
	expect("it sits tucked in", bird.reach == 0.0)
	var d := await approach(g, bird)
	expect("it notices the player (%.1f m away)" % d, bird.reach > 0.2)
	var least := 9.0
	var shrieked := false
	var fastest := 0.0
	var at: Vector3 = bird.head.global_position
	var time := 0.0
	while time < 9.0 and bird.reach < 1.0:
		await physics_frame
		time += 1.0 / 60
		shrieked = shrieked or bird.shriek.playing
		fastest = maxf(fastest, at.distance_to(bird.head.global_position) * 60)
		at = bird.head.global_position
	for i in 90:
		await physics_frame
	least = bird.head.global_position.distance_to(g.player.cam.global_position)
	print("in %.1f s, fastest %.1f m/s, head %.2f m from the eyes" % [time, fastest, least])
	expect("it hangs before the player's face", bird.reach == 1.0 and absf(least - bird.FACE) < 0.12)
	expect("it shrieks on the way", shrieked)
	g.player.global_position += (g.player.global_position - bird.global_position).normalized() * Vector3(12, 0, 12)
	for i in 120:
		await physics_frame
	expect("it draws back when the player goes", bird.reach < 0.05)
	g.get_node("Atmosphere").set_mode("day")
	await physics_frame
	expect("gone by day", not bird.visible and not bird.is_physics_processing() and not bird.shriek.playing)


func game() -> void:
	root.size = Vector2i(1600, 900)
	var g := await start()
	var bird := await perch(g)
	expect("it finds a roof", bird != null)
	if bird == null:
		return
	g.player.cam.look_at(bird.to_global(Vector3(0, 1.0, 0)))
	await create_timer(0.5).timeout
	await save("game_far")
	await approach(g, bird)
	while bird.reach < 0.5:
		g.player.cam.look_at(bird.to_global(Vector3(0, 1.3, -0.4)))
		await physics_frame
	await save("game_rise")
	for i in 600:
		g.player.cam.look_at(bird.head.global_position if bird.reach > 0.6 else bird.to_global(Vector3(0, 1.3, -0.4)))
		await physics_frame
		if bird.reach == 1.0:
			break
	for i in 40:
		g.player.cam.look_at(bird.head.global_position)
		await physics_frame
	await save("game_face")


func measure(n: int) -> Array:
	var rid := root.get_viewport_rid()
	var gpu := []
	var frame := []
	var last := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		frame.append((now - last) / 1000.0)
		last = now
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	gpu.sort()
	frame.sort()
	return [gpu[n / 2], frame[n / 2], frame[n - 1]]


## GPU and frame time at the user's 2560x1440, with the bird shown and hidden, far and in the face.
func cost() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	root.content_scale_size = Vector2i.ZERO
	var g := await start()
	var bird := await perch(g)
	if bird == null:
		expect("it finds a roof", false)
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("window ", root.size)
	await approach(g, bird)
	for r: float in [0.0, 1.0]:
		bird.set_physics_process(false)
		bird.reach = r
		var eye: Vector3 = g.player.cam.global_position
		bird.target = bird.to_local(eye + (bird.to_global(Vector3(0, 1.3, -0.3)) - eye).normalized() * bird.FACE)
		bird.tilt = 0.14 * r
		var t := Time.get_ticks_usec()
		for i in 100:
			bird.pose(eye, 0.0)
		var script := (Time.get_ticks_usec() - t) / 100000.0
		g.player.cam.look_at(bird.head.global_position if r > 0 else bird.to_global(Vector3(0, 1, 0)))
		await create_timer(1.0).timeout
		var a := []
		for round_ in 3:
			bird.show()
			await frames(20)
			var with_ := await measure(120)
			bird.hide()
			await frames(20)
			var without := await measure(120)
			a.append(with_[0] - without[0])
			print("  reach %.0f: gpu %.2f / %.2f ms, frame %.1f ms, longest %.1f ms" % [r, with_[0], without[0], with_[1], with_[2]])
		a.sort()
		print("reach %.0f: the bird costs %.2f ms GPU, %.2f ms script" % [r, a[1], script])


## Does the picture stop when the bird is first seen and when it first lunges? The longest frame of each stretch.
func first() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	root.content_scale_size = Vector2i.ZERO
	var g := await start()
	await create_timer(2.0).timeout
	var longest := {}
	var state := {"now": "before"}
	var last := [Time.get_ticks_usec()]
	var watch := func() -> void:
		var now := Time.get_ticks_usec()
		longest[state.now] = maxf(longest.get(state.now, 0.0), (now - last[0]) / 1000.0)
		last[0] = now
	process_frame.connect(watch)
	var bird: Node3D = g.get_node("Stork")
	g.player.set_physics_process(false)
	bird.set_physics_process(false)
	bird.reset_perch()
	g.player.global_position = Vector3(0, g.player.global_position.y, 9)
	await frames(60)
	state.now = "looking for a roof"
	for i in 200:
		var t := Time.get_ticks_usec()
		bird._perch(g.player.cam.global_position)
		longest["the search itself"] = maxf(longest.get("the search itself", 0.0), (Time.get_ticks_usec() - t) / 1000.0)
		var found: bool = bird.visible
		bird.hide()
		await process_frame
		if found:
			break
	state.now = "turning to the empty roof"
	for i in 60:
		g.player.cam.look_at(bird.to_global(Vector3(0, 1, 0)))
		await process_frame
	state.now = "first seen"
	bird.show()
	bird.set_physics_process(true)
	await frames(60)
	state.now = "coming near"
	await approach(g, bird)
	state.now = "lunge"
	for i in 420:
		g.player.cam.look_at(bird.head.global_position)
		await process_frame
	state.now = "attack"
	bird.calm = 0.0
	settle(g, bird)
	while bird.state == "sit" and bird.reach < 1.0 or bird.hang > 0.0:
		aim(g, bird)
		await process_frame
	while bird.state != "sit":
		await process_frame
	state.now = "after it"
	await create_timer(3.5).timeout
	g.player.set_physics_process(false)
	for blow in 3:
		state.now = "coming back"
		bird.calm = 0.0
		while bird.reach < 1.0:
			aim(g, bird)
			await process_frame
		state.now = "blow %d" % (blow + 1)
		bird.strike(g.player.cam)
		await create_timer(1.2 if blow < 2 else 3.0).timeout
	expect("dead", bird.state == "dead" and bird.landed)
	process_frame.disconnect(watch)
	for k: String in longest:
		print("%s: longest frame %.1f ms" % [k, longest[k]])


## Stands the player before the hanging face.
func hang(g: Node) -> Node3D:
	var bird := await perch(g)
	if bird == null:
		expect("it finds a roof", false)
		return null
	await approach(g, bird)
	expect("a free place to stand", settle(g, bird))
	for i in 600:
		aim(g, bird)
		await physics_frame
		if bird.reach >= 1.0:
			break
	expect("it hangs before the face", bird.reach >= 1.0)
	var ear: float = bird.head.global_basis.x.normalized().y       # 0 = the eyes are level
	expect("the right way up (%.2f)" % ear, absf(ear) < 0.35 and bird.head.global_basis.y.y > 0.0)
	return bird


## The walk of approach() goes through walls and fences: the nearest place where a player could really be.
func settle(g: Node, bird: Node3D) -> bool:
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.32
	body.shape.height = 1.75
	body.exclude = [g.player.get_rid()]
	var from: Vector3 = g.player.global_position
	for i in 160:
		var p := from + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * 0.025 * i
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 3.0, 1, [g.player.get_rid()]))
		if hit.is_empty() or hit.position.y > 0.4 or hit.normal.y < 0.9:
			continue
		body.transform.origin = hit.position + Vector3.UP * 0.93
		if space.intersect_shape(body, 1).is_empty() and bird._ray(bird.to_global(Vector3(0, 1.9, -0.8)), hit.position + Vector3.UP * 1.65).is_empty():
			g.player.global_position = hit.position
			return true
	return false


func aim(g: Node, bird: Node3D) -> void:
	var to: Vector3 = bird.head.global_position - g.player.cam.global_position
	g.player.rotation.y = atan2(-to.x, -to.z)
	g.player.cam.rotation = Vector3(asin(clampf(to.normalized().y, -1.0, 1.0)), 0, 0)


func attack() -> void:
	var g := await start()
	var bird := await hang(g)
	if bird == null:
		return
	var sanity: Node = g.get_node("Sanity")
	var spiders: Node = g.get_node("Spiders")
	g.player.set_physics_process(true)
	var ground: Vector3 = g.player.global_position
	var t := 0.0
	while bird.state == "sit" and t < 5.0:
		await physics_frame
		t += 1.0 / 60
	expect("it warns first (%.1f s)" % t, t > 1.3 and t < 2.2 and bird.state == "snap")
	expect("the attack is its own", spiders.attacker == bird)
	var top := 0.0
	var off := 0.0
	t = 0.0
	while bird.state != "sit" and t < 6.0:
		await physics_frame
		t += 1.0 / 60
		top = maxf(top, g.player.global_position.y - ground.y)
		if bird.state == "lift":
			off = maxf(off, absf(bird.head.global_position.distance_to(g.player.cam.global_position) - bird.GRIP))
	expect("lifted %.1f m (room for %.1f), held for %.1f s" % [top, bird.room, t], top > minf(bird.room, 2.3) - 0.3 and t < 3.5)
	expect("the head stays with them (off by %.2f m at most)" % off, off < 0.2)
	expect("madness %d" % sanity.madness, sanity.madness == 25.0)
	expect("free for the others again", spiders.attacker == null and spiders.grace > 0.0)
	for i in 240:
		await physics_frame
	expect("the player is back on their feet where they were", g.player.stunned <= 0.0 and g.player.global_position.distance_to(ground) < 0.3
		and g.player.cam.rotation.z == 0.0 and g.player.cam.h_offset == 0.0)
	expect("it has drawn back", bird.reach < 0.05)
	for i in 480:
		await physics_frame
	expect("and leaves them alone", bird.reach < 0.05 and sanity.madness == 25.0)
	# GAME OVER while it holds the player: nothing sticks
	bird.calm = 0.0
	while bird.state != "lift":
		await physics_frame
		t += 1.0 / 60
		if t > 40.0:
			break
	bird.reset_perch()
	expect("let go by a restart", bird.state == "sit" and not bird.visible and spiders.attacker == null and g.player.cam.h_offset == 0.0)


func fight() -> void:
	var g := await start()
	var bird := await hang(g)
	if bird == null:
		return
	var plank: Node3D = g.player.plank
	var sanity: Node = g.get_node("Sanity")
	var t := 0.0
	var back := false
	var was := 0
	var roof: float = bird.global_position.y
	while bird.state != "dead" and t < 60.0:
		await physics_frame
		t += 1.0 / 60
		aim(g, bird)
		if bird.hits > was:
			was = bird.hits
			back = false
		back = back or (was > 0 and bird.reach < 0.1)
		if bird.reach >= 1.0 and plank.elapsed >= plank.DURATION:
			plank.swing()
	expect("%d blows of the plank kill it (%.0f s)" % [bird.hits, t], bird.state == "dead" and bird.hits == bird.HITS)
	expect("nobody was hurt", sanity.madness == 0.0)
	for i in 240:
		await physics_frame
	expect("it falls off the roof (%.1f m)" % (roof - bird.global_position.y), roof - bird.global_position.y > 1.5 and bird.landed)
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	for what: Array in [["body", bird.to_global(Vector3(0, 0.9, 0))], ["head", bird.head.global_position]]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(what[1] + Vector3.UP * 0.3, what[1] + Vector3.DOWN * 3.0, 1))
		expect("the %s lies on the ground (%.2f m)" % [what[0], what[1].y - hit.position.y if hit else 99.0], hit and absf(what[1].y - hit.position.y) < 0.35)
	expect("the plank passes through the dead", not bird.strike(g.player.cam))
	expect("the label says so", "BOCIAN ZABITY" in plank.score_label.text)
	for i in 600:
		await physics_frame
	expect("it stays dead", bird.state == "dead" and bird.visible and sanity.madness == 0.0)
	g.get_node("Atmosphere").set_mode("day")
	g.get_node("Atmosphere").set_mode("night")
	expect("alive again the next night", bird.state == "sit" and bird.hits == 0)


## Running from the hanging face, a candle, somebody else's attack.
func flee() -> void:
	var g := await start()
	var bird := await hang(g)
	if bird == null:
		return
	var sanity: Node = g.get_node("Sanity")
	var spiders: Node = g.get_node("Spiders")
	var other := Node.new()
	spiders.attacker = other
	for i in 180:
		await physics_frame
	expect("it waits while another monster attacks", bird.state == "sit" and spiders.attacker == other)
	spiders.attacker = null
	other.free()
	bird.hang = 0.0
	for i in 24:                                         # a moment of fright
		await physics_frame
	var away: Vector3 = g.player.global_position - bird.global_position
	away = Vector3(away.x, 0, away.z).normalized()
	for i in 150:
		g.player.global_position += away * g.player.RUN / 60.0
		await physics_frame
	expect("whoever runs gets away", bird.state == "sit" and sanity.madness == 0.0 and bird.reach < 0.6)


## Pictures of the attack through the player's eyes and of its death.
func shots() -> void:
	root.size = Vector2i(1200, 675)
	var g := await start()
	g.get_node("Atmosphere").set_flashlight(true)
	var bird := await hang(g)
	if bird == null:
		return
	await save("a1_hang")
	g.player.set_physics_process(true)
	while bird.state == "sit":
		aim(g, bird)
		await physics_frame
		if bird.hang > 1.6:
			await save("a2_open")
	while bird.state == "snap":
		await physics_frame
	await save("a3_snap")
	for at: float in [0.5, 1.2, 1.9]:
		while bird.state == "lift" and bird.held < at:
			await physics_frame
		await save("a4_lift_%.1f" % at)
	while bird.state != "sit":
		await physics_frame
	await create_timer(1.2).timeout
	await save("a5_down")
	await create_timer(2.5).timeout
	bird.calm = 0.0
	while bird.reach < 1.0:
		aim(g, bird)
		await physics_frame
	bird.hits = bird.HITS - 2                            # one to look for a place to fall, one to kill it
	bird.strike(g.player.cam)
	await create_timer(1.5).timeout
	bird.calm = 0.0
	while bird.reach < 1.0:
		aim(g, bird)
		await physics_frame
	bird.strike(g.player.cam)
	for at: float in [0.15, 0.7, 1.1, 2.6]:
		while bird.held < at:
			g.player.cam.look_at(bird.to_global(Vector3(0, 1.0, 0)))
			await physics_frame
		await save("d_%.2f" % at)
	var eye := Camera3D.new()
	g.add_child(eye)
	eye.fov = 70.0
	eye.current = true
	var mid: Vector3 = bird.to_global(Vector3(0, 1.1, -0.4))
	for i in 12:                                         # from wherever nothing is in the way
		var at_: Vector3 = mid + Vector3.UP * 1.7 + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0) * 1.6
		if bird._ray(at_, mid + Vector3.UP * 0.2).is_empty():
			eye.look_at_from_position(at_, mid)
			break
	var lamp := OmniLight3D.new()
	lamp.light_energy = 1.5
	lamp.omni_range = 6.0
	eye.add_child(lamp)
	await create_timer(0.3).timeout
	await save("d_top")
