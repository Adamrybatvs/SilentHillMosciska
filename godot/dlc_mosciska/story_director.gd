extends Node3D

## Orchestrates Scenes 06–10 of the "Drzewo Życia" DLC scenario:
##   stage 0: waiting for Scene 05 ritual to finish
##   stage 1: Scena 06 — Bezimienny & hiding in the Golf trunk
##   stage 2: Scena 07 — Entering Mościska (Stadion im. Stanisława Buffona), Elita & Bimber
##   stage 3: Scena 08 — Speech of Duch Grzegorza Szulca, Barrier Dome, Dzieci Basi attacks & group split
##   stage 4: Scena 09A — Piwniczka Sołtysa (Grunwald swords & armor)
##   stage 5: Scena 09B — Posesja Janusza Roli (horse)
##   stage 6: Scena 10 — Ursus C-330 departure & barrier collapse
##   stage 7: Act I finished (free roam)

const Placeholders := preload("res://dlc_mosciska/dlc_placeholders.gd")
const DlcHud := preload("res://dlc_mosciska/dlc_hud.gd")
const LifeTerrain := preload("res://dlc_mosciska/life_terrain.gd")
const DlcWalker := preload("res://dlc_mosciska/dlc_walker.gd")

const CRASH_POINT := Vector3(674.2, 0.0, -67.3)
const GOLF_REST := Vector3(670.2, 0.04, -74.2)
const TREE_POS := Vector3(1110.0, 0.0, -108.0)
const STADION_POS := Vector3(195.0, 0.04, 26.35)
const BARRIER_CENTER := Vector3(45.0, 0.0, 5.0)
const BARRIER_RADIUS := 195.0
const SOLTYS_SIGN_POS := Vector3(-50.5, 2.25, 26.78)
const SOLTYS_GATE_SIGN_POS := Vector3(-51.15, 1.56, 21.85)
const CELLAR_POS := Vector3(-53.4, 0.0, 33.6)
const CELLAR_INTERIOR_POS := Vector3(-53.4, -14.0, 33.6)
const PADDOCK_POS := Vector3(82.0, 0.0, 19.5)
const URSUS_START := Vector3(165.0, 0.0, 11.35)

var player: CharacterBody3D
var forest: Node3D
var hud: DlcHud
var stage := 0

var _intro: Node
var _trunk_active := false
var _trunk_t := 0.0
var _saved_cam_transform := Transform3D.IDENTITY
var _saved_cam_fov := 70.0
var _saved_phys := true
var _saved_inp := true
var _saved_unh := true
var _zenon_body_pos := Vector3(674.1, 0.25, -72.6)
var _bez_start_pos := Vector3(681.5, 0.0, -70.0)
var _trunk_body_light: OmniLight3D

var _bezimienny: Node3D
var _bez_walker: DlcWalker
var _bez_spawned := false
var _bez_phase := 0
var _zenon_bundle: MeshInstance3D

var _elite_root: Node3D
var _elite_nodes: Dictionary = {}
var _elite_triggered := false
var _walkers: Array = []
var _soltys_node: Node3D
var _janusz_node: Node3D
var _grzes_node: Node3D
var _horse_walker: DlcWalker
var _ursus_arriving := false
var _ursus_arrive_t := 0.0

var _barrier_dome: MeshInstance3D
var _barrier_mat: ShaderMaterial
var _attackers_root: Node3D
var _attackers: Array[Node3D] = []
var _attacker_walkers: Array = []
var _attacker_angles: Array[float] = []
var _attacker_is_pokraka: Array[bool] = []
var _attacker_base_offsets: Array[float] = []
var _attacker_anim_speeds: Array[float] = []
var _retreat_active := false
var _retreat_t := 0.0
var _retreat_starts: Array[Vector3] = []
var _retreat_speeds: Array[float] = []
var _hit_timer := 0.0
var _hit_flash := 0.0
var _crack_amount := 0.0

var _soltys_house_sign: Node3D
var _soltys_gate_sign: Node3D
var _cellar: Node3D
var _cellar_interior: Node3D
var _in_cellar := false
var _cellar_scene_started := false
var _cellar_scene_done := false
var _bulb_flicker_t := 0.0
var _window_scare_t := -1.0
var _lamp_buzz_player: AudioStreamPlayer
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_alpha := 0.0
var _fade_target := 0.0
var _paddock: Node3D
var _horse: Node3D
var _horse_scare_t := -1.0
var _roof_scare_t := -1.0
var _tile_vel := Vector3.ZERO
var _tile_landed := false
var _ursus: Node3D
var _ursus_curve: Curve3D
var _janusz_mounted: Node3D
var _grzes_straining: Node3D

var _departure_active := false
var _departure_t := 0.0
var _barrier_shattered := false
var _flash_layer: CanvasLayer
var _flash_rect: ColorRect
var _rng := RandomNumberGenerator.new()


func setup(p: CharacterBody3D, f: Node3D) -> void:
	player = p
	forest = f
	_rng.seed = 9091027
	hud = DlcHud.new()
	hud.name = "DlcHud"
	add_child(hud)
	hud.setup(player)
	_build_fade_overlay()
	_spawn_soltys_property()
	_enter_stage(stage)


func _build_fade_overlay() -> void:
	if is_instance_valid(_fade_layer):
		return
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 35
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.02, 0.02, 0.03, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade_rect)


func _spawn_soltys_property() -> void:
	if not is_instance_valid(_soltys_house_sign):
		_soltys_house_sign = Placeholders.make_soltys_house_sign()
		add_child(_soltys_house_sign)
		_soltys_house_sign.global_position = SOLTYS_SIGN_POS
	if not is_instance_valid(_soltys_gate_sign):
		_soltys_gate_sign = Placeholders.make_soltys_gate_sign()
		add_child(_soltys_gate_sign)
		_soltys_gate_sign.global_position = SOLTYS_GATE_SIGN_POS
	if not is_instance_valid(_cellar):
		_cellar = Placeholders.make_cellar_hatch()
		add_child(_cellar)
		_cellar.global_position = CELLAR_POS
		_cellar.rotation.y = 0.0
	if not is_instance_valid(_cellar_interior):
		_cellar_interior = Placeholders.make_cellar_underground()
		add_child(_cellar_interior)
		_cellar_interior.global_position = CELLAR_INTERIOR_POS
		_cellar_interior.rotation.y = 0.0


func _play_sfx(res_path: String, volume_db := -4.0, pitch := 1.0) -> void:
	if not ResourceLoader.exists(res_path):
		return
	var stream := load(res_path) as AudioStream
	if stream == null:
		return
	var asp := AudioStreamPlayer.new()
	asp.stream = stream
	asp.volume_db = volume_db
	asp.pitch_scale = pitch
	add_child(asp)
	asp.finished.connect(asp.queue_free)
	asp.play()


func _set_lamp_buzz(active: bool) -> void:
	if active:
		if not is_instance_valid(_lamp_buzz_player) and ResourceLoader.exists("res://audio/lamp_buzz.wav"):
			var stream := load("res://audio/lamp_buzz.wav") as AudioStream
			if stream != null:
				_lamp_buzz_player = AudioStreamPlayer.new()
				_lamp_buzz_player.stream = stream
				_lamp_buzz_player.volume_db = -14.0
				add_child(_lamp_buzz_player)
		if is_instance_valid(_lamp_buzz_player) and not _lamp_buzz_player.playing:
			_lamp_buzz_player.play()
	else:
		if is_instance_valid(_lamp_buzz_player) and _lamp_buzz_player.playing:
			_lamp_buzz_player.stop()


func get_stage() -> int:
	return stage


func get_hp() -> float:
	return hud.hp if is_instance_valid(hud) else 100.0


func restore_stage(saved_stage: int, saved_hp: float) -> void:
	stage = clampi(saved_stage, 0, 7)
	if is_instance_valid(hud):
		hud.set_hp(saved_hp)
	_clear_dynamic()
	_enter_stage(stage)


func _clear_dynamic() -> void:
	for n in [_bezimienny, _trunk_body_light, _elite_root, _barrier_dome, _attackers_root, _paddock, _horse, _ursus, _janusz_mounted, _grzes_straining, _soltys_node, _janusz_node, _grzes_node]:
		if is_instance_valid(n):
			n.queue_free()
	_bezimienny = null
	_trunk_body_light = null
	_bez_walker = null
	_elite_root = null
	_elite_nodes.clear()
	_soltys_node = null
	_janusz_node = null
	_grzes_node = null
	_horse_walker = null
	_ursus_arriving = false
	_ursus_arrive_t = 0.0
	_walkers.clear()
	_barrier_dome = null
	_barrier_mat = null
	_attackers_root = null
	_paddock = null
	_horse = null
	_horse_scare_t = -1.0
	_roof_scare_t = -1.0
	_tile_vel = Vector3.ZERO
	_tile_landed = false
	_ursus = null
	_janusz_mounted = null
	_grzes_straining = null
	_attackers.clear()
	_attacker_walkers.clear()
	_attacker_angles.clear()
	_attacker_is_pokraka.clear()
	_attacker_base_offsets.clear()
	_attacker_anim_speeds.clear()
	_retreat_active = false
	_retreat_t = 0.0
	_retreat_starts.clear()
	_retreat_speeds.clear()
	_bez_spawned = false
	_elite_triggered = false
	_barrier_shattered = false
	_in_cellar = false
	_cellar_scene_started = false
	_cellar_scene_done = false
	_window_scare_t = -1.0
	_set_lamp_buzz(false)
	_reset_cellar_visuals()


func _enter_stage(s: int) -> void:
	stage = s
	if not is_instance_valid(hud):
		return
	match stage:
		0:
			hud.set_objective("")
		1:
			hud.set_objective("Wróć na drogę w stronę rozbitego Golfa i Mościsk")
		2:
			_spawn_elite()
			hud.set_objective("Idź drogą do Mościsk (okolice Stadionu im. Stanisława Buffona)")
		3:
			_spawn_elite()
			_raise_barrier_and_attackers()
			_play_scene_08()
		4:
			_raise_barrier_and_attackers()
			_spawn_cellar()
			hud.set_objective("Idź do domu Sołtysa Andrzeja — wejdź do piwniczki na podwórku [E]")
		5:
			_raise_barrier_and_attackers()
			_spawn_cellar()
			_spawn_paddock()
			hud.set_objective("Udaj się na posesję Janusza Roli po jego konia [E]")
		6:
			_raise_barrier_and_attackers()
			_spawn_cellar()
			_spawn_paddock()
			_spawn_ursus_departure()
			hud.set_objective("Wsiądź na przyczepę Ursusa C-330 [E] — wyprawa na Drzewo Życia")
		7:
			hud.set_objective("Koniec Aktu I — swobodna eksploracja ([J] Notatnik)")


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not is_instance_valid(hud) or get_tree().paused:
		return

	for wi in range(_walkers.size() - 1, -1, -1):
		var w: DlcWalker = _walkers[wi]
		if not w.update(delta):
			_walkers.remove_at(wi)

	if _ursus_arriving and is_instance_valid(_ursus):
		_ursus_arrive_t += delta
		var u_arr := smoothstep(0.0, 1.0, clampf(_ursus_arrive_t / 6.5, 0.0, 1.0))
		_ursus.global_position = Vector3(lerpf(122.0, URSUS_START.x, u_arr), 0.0, URSUS_START.z)
		if u_arr >= 1.0:
			_ursus_arriving = false

	if is_instance_valid(_barrier_mat) and not _barrier_shattered:
		_animate_barrier_attack(delta)

	if _retreat_active:
		_update_attackers_retreat(delta)

	if _trunk_active:
		_update_trunk_sequence(delta)
		return

	if _departure_active:
		_update_departure(delta)
		return

	if is_instance_valid(_fade_rect):
		if _fade_alpha != _fade_target:
			_fade_alpha = move_toward(_fade_alpha, _fade_target, delta * 2.8)
			_fade_rect.color.a = _fade_alpha

	if _in_cellar:
		_update_cellar_fx(delta)

	if _horse_scare_t >= 0.0:
		_update_horse_corner_scare(delta)

	if _roof_scare_t >= 0.0:
		_update_roof_scare(delta)

	var ppos := player.global_position
	if _in_cellar:
		var exit_pos := CELLAR_INTERIOR_POS + Vector3(2.40, 0.0, 2.15)
		if not hud.is_dialogue_active() and ppos.distance_to(exit_pos) < 3.6:
			hud.set_prompt("[E] Wyjdź z piwniczki na podwórko")
		else:
			hud.set_prompt("")
		return

	match stage:
		0:
			if not is_instance_valid(_intro) and is_instance_valid(forest):
				_intro = forest.get_node_or_null("CutscenkaWypadku")
			if is_instance_valid(_intro):
				var ambush = _intro.get("zenon_ambush")
				if is_instance_valid(ambush):
					var ritual = ambush.get("ritual")
					if is_instance_valid(ritual) and str(ritual.get("state")) in ["run", "done"]:
						_enter_stage(1)
		1:
			var dist_crash := ppos.distance_to(CRASH_POINT)
			if not _bez_spawned and dist_crash < 34.0:
				_spawn_bezimienny()
			var dist_golf := ppos.distance_to(GOLF_REST)
			if _bez_spawned and dist_golf < 4.8:
				hud.set_prompt("[E] Schowaj się w bagażniku Golfa")
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")
		2:
			var dist_elite := ppos.distance_to(STADION_POS)
			if not _elite_triggered and dist_elite < 6.5:
				_play_scene_07()
			elif not _elite_triggered and dist_elite < 11.0:
				hud.set_prompt("[E] Podejdź do Elity Mościsk")
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")
		4:
			if ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Otwórz kłódkę i zejdź do piwniczki Sołtysa" if not _cellar_scene_started else "[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")
		5:
			if ppos.distance_to(PADDOCK_POS) < 7.2:
				hud.set_prompt("[E] Podejdź do stajni Janusza Roli")
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")
		6:
			if ppos.distance_to(URSUS_START) < 7.2:
				hud.set_prompt("[E] Wsiądź na przyczepę Ursusa C-330")
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")
		_:
			if ppos.distance_to(CELLAR_POS) < 4.8:
				hud.set_prompt("[E] Zejdź do piwniczki Sołtysa")
			else:
				hud.set_prompt("")


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or hud.is_dialogue_active() or _trunk_active or _departure_active:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_E:
		return
	var ppos := player.global_position
	if _in_cellar:
		if ppos.distance_to(CELLAR_INTERIOR_POS + Vector3(2.40, 0.0, 2.15)) < 3.6:
			get_viewport().set_input_as_handled()
			_exit_cellar()
		return
	match stage:
		1:
			if _bez_spawned and ppos.distance_to(GOLF_REST) < 4.8:
				get_viewport().set_input_as_handled()
				_start_trunk_sequence()
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()
		2:
			if not _elite_triggered and ppos.distance_to(STADION_POS) < 11.0:
				get_viewport().set_input_as_handled()
				_play_scene_07()
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()
		4:
			if ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()
		5:
			if ppos.distance_to(PADDOCK_POS) < 7.2:
				get_viewport().set_input_as_handled()
				_prepare_horse()
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()
		6:
			if ppos.distance_to(URSUS_START) < 7.2:
				get_viewport().set_input_as_handled()
				_start_departure()
			elif ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()
		_:
			if ppos.distance_to(CELLAR_POS) < 4.8:
				get_viewport().set_input_as_handled()
				_enter_cellar()


# ---------------------------------------------------------------------------
# SCENA 06 — BEZIMIENNY & BAGAZNIK GOLFA
# ---------------------------------------------------------------------------
func _resolve_intro() -> void:
	if not is_instance_valid(_intro) and is_instance_valid(forest):
		_intro = forest.get_node_or_null("CutscenkaWypadku")


func _get_zenon_body_pos() -> Vector3:
	_resolve_intro()
	if is_instance_valid(_intro):
		var f = _intro.get("forester")
		if is_instance_valid(f):
			var fn := f as Node3D
			var p := fn.global_position + fn.global_basis.y * 0.85
			p.y = maxf(fn.global_position.y + 0.22, 0.22)
			return p
	return Vector3(674.1, 0.25, -72.6)


func _get_trunk_sight_dir() -> Vector3:
	_resolve_intro()
	var gpos := GOLF_REST
	if is_instance_valid(_intro):
		var g = _intro.get("golf")
		if is_instance_valid(g):
			gpos = (g as Node3D).global_position
	var sight := _zenon_body_pos - gpos
	sight.y = 0.0
	if sight.length_squared() < 0.01:
		return Vector3(0.92, 0.0, 0.39).normalized()
	return sight.normalized()


func _spawn_bezimienny() -> void:
	if _bez_spawned:
		return
	_bez_spawned = true
	_zenon_body_pos = _get_zenon_body_pos()
	var sight_dir := _get_trunk_sight_dir()
	_bez_start_pos = Vector3(_zenon_body_pos.x, 0.0, _zenon_body_pos.z) + sight_dir * 8.5
	_bez_start_pos.y = LifeTerrain.height_at(Vector2(_bez_start_pos.x, _bez_start_pos.z))

	_bezimienny = Placeholders.make_bezimienny()
	add_child(_bezimienny)
	_bezimienny.global_position = _bez_start_pos
	_bezimienny.look_at(Vector3(_zenon_body_pos.x, _bez_start_pos.y, _zenon_body_pos.z), Vector3.UP, true)
	_bez_walker = DlcWalker.new(_bezimienny)
	hud.set_objective("BEZIMIENNY! Schowaj się w bagażniku Golfa [E]")
	hud.show_toast("Coś stoi na drodze... szybko do bagażnika Golfa!", 4.5)


func _start_trunk_sequence() -> void:
	_trunk_active = true
	_trunk_t = 0.0
	_bez_phase = 0
	_zenon_body_pos = _get_zenon_body_pos()
	var sight_dir := _get_trunk_sight_dir()
	hud.set_prompt("")
	hud.set_trunk_view(true)

	_saved_phys = player.is_physics_processing()
	_saved_inp = player.is_processing_input()
	_saved_unh = player.is_processing_unhandled_input()
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO

	# Subtle moonlight fill directly above Zenon's corpse so it is clearly visible through the narrow trunk slit
	if is_instance_valid(_trunk_body_light):
		_trunk_body_light.queue_free()
	_trunk_body_light = OmniLight3D.new()
	_trunk_body_light.light_color = Color("d8dce6")
	_trunk_body_light.light_energy = 1.05
	_trunk_body_light.omni_range = 6.0
	add_child(_trunk_body_light)
	_trunk_body_light.global_position = _zenon_body_pos + Vector3(0.0, 1.5, 0.0)

	var cam := player.get("cam") as Camera3D
	if is_instance_valid(cam):
		_saved_cam_transform = cam.transform
		_saved_cam_fov = cam.fov
		cam.fov = 34.0
		var cam_pos := Vector3(_zenon_body_pos.x, 0.0, _zenon_body_pos.z) - sight_dir * 2.95 + Vector3.UP * 0.92
		cam.look_at_from_position(cam_pos, Vector3(_zenon_body_pos.x, 0.24, _zenon_body_pos.z), Vector3.UP)

	hud.play_dialogue([
		{"speaker": "Gracz (szeptem)", "text": "Cholera... przez szparę w bagażniku widzę ciało Zenona.", "duration": 3.8},
		{"speaker": "", "text": "Bezimienny zbliża się ciężkim krokiem. Z jego barków kapie czarna żywica.", "duration": 4.2},
		{"speaker": "", "text": "Zabiera zwłoki leśniczego — ofiarę dla Drzewa Życia — i odchodzi w stronę czerwonego lasera.", "duration": 4.8},
	])


func _update_trunk_sequence(delta: float) -> void:
	_trunk_t += delta
	if is_instance_valid(_bezimienny):
		var prev_pos := _bezimienny.global_position
		var sight_dir := _get_trunk_sight_dir()
		var target_body := Vector3(_zenon_body_pos.x, 0.0, _zenon_body_pos.z) + sight_dir * 0.55
		target_body.y = LifeTerrain.height_at(Vector2(target_body.x, target_body.z))
		if _trunk_t < 4.5:
			var u := clampf(_trunk_t / 4.5, 0.0, 1.0)
			_bezimienny.global_position = _bez_start_pos.lerp(target_body, u)
			_bezimienny.look_at(Vector3(_zenon_body_pos.x, _bezimienny.global_position.y, _zenon_body_pos.z), Vector3.UP, true)
		else:
			if _bez_phase == 0:
				_bez_phase = 1
				# Hide Zenon's actor body if present and attach bundle to Bezimienny.
				if is_instance_valid(_intro):
					var forester = _intro.get("forester")
					if is_instance_valid(forester):
						(forester as Node3D).visible = false
				_zenon_bundle = MeshInstance3D.new()
				var cap := CapsuleMesh.new()
				cap.radius = 0.26
				cap.height = 1.65
				_zenon_bundle.mesh = cap
				var bmat := StandardMaterial3D.new()
				bmat.albedo_color = Color("3c3d2d")
				bmat.roughness = 0.92
				_zenon_bundle.material_override = bmat
				_zenon_bundle.position = Vector3(0.28, 1.48, 0.35)
				_zenon_bundle.rotation = Vector3(0.0, 0.0, PI * 0.48)
				_bezimienny.add_child(_zenon_bundle)
			var u2 := clampf((_trunk_t - 4.5) / 7.5, 0.0, 1.0)
			var leave_dir := (TREE_POS - target_body).normalized()
			var dest := target_body + leave_dir * 42.0
			_bezimienny.global_position = target_body.lerp(dest, u2)
			_bezimienny.look_at(dest, Vector3.UP, true)
		var moved := _bezimienny.global_position.distance_to(prev_pos)
		if _bez_walker != null:
			if moved > 0.002:
				_bez_walker.animate_step(moved, false)
			else:
				_bez_walker.settle(delta)
	if _trunk_t >= 12.2:
		_finish_trunk_sequence()


func _finish_trunk_sequence() -> void:
	_trunk_active = false
	hud.set_trunk_view(false)
	if is_instance_valid(_trunk_body_light):
		_trunk_body_light.queue_free()
		_trunk_body_light = null
	if is_instance_valid(_bezimienny):
		_bezimienny.queue_free()
		_bezimienny = null
	var cam := player.get("cam") as Camera3D
	if is_instance_valid(cam):
		cam.transform = _saved_cam_transform
		cam.fov = _saved_cam_fov
		cam.position = Vector3(0.0, 1.65, 0.0)
		cam.rotation.y = 0.0
		cam.rotation.z = 0.0
	player.set_physics_process(_saved_phys)
	player.set_process_input(_saved_inp)
	player.set_process_unhandled_input(_saved_unh)
	hud.unlock_lore("bezimienny")
	hud.show_toast("Droga wolna — ruszaj w stronę Mościsk!", 4.2)
	_enter_stage(2)


# ---------------------------------------------------------------------------
# SCENA 07 — ELITA MOSCISK I BIMBER
# ---------------------------------------------------------------------------
func _spawn_elite() -> void:
	if is_instance_valid(_elite_root):
		return
	_elite_root = Node3D.new()
	_elite_root.name = "Elita Mościsk"
	add_child(_elite_root)

	# Warm lantern/fire glow at the gathering spot near Stadion im. Stanisława Buffona
	var fire_light := OmniLight3D.new()
	fire_light.light_color = Color("ffb566")
	fire_light.light_energy = 5.2
	fire_light.omni_range = 16.0
	fire_light.position = STADION_POS + Vector3(0.0, 2.2, 0.0)
	_elite_root.add_child(fire_light)

	Placeholders.add_label(_elite_root, "ELITA MOŚCISK\n(Stadion im. Stanisława Buffona)", 0.0, Color("ffe2a8"), 28)
	_elite_root.get_child(_elite_root.get_child_count() - 1).global_position = STADION_POS + Vector3(0.0, 3.6, 0.0)

	var roster := [
		{"id": "krzychu", "label": "Krzychu Manikowski\n(Dziecko Boga)", "glb": "res://characters/krzychu/krzychu.glb", "c": Color("3b526b"), "a": Color("242b33"), "off": Vector3(-2.6, 0, -2.2)},
		{"id": "stasiu", "label": "Stanisław Manikowski", "glb": "res://characters/stasiu/stasiu.glb", "c": Color("4a4538"), "a": Color("29241e"), "off": Vector3(-3.8, 0, -0.6)},
		{"id": "jacek", "label": "Jacek Wlazły", "glb": "res://characters/jacek/jacek.glb", "c": Color("543931"), "a": Color("2c1e1b"), "off": Vector3(-2.2, 0, 1.8)},
		{"id": "zbychu", "label": "Zbychu Ludka", "glb": "res://dlc_mosciska/zbychu_ludka.glb", "c": Color("3f4a3c"), "a": Color("252c24"), "off": Vector3(-0.4, 0, 2.9)},
		{"id": "timi", "label": "Timi", "glb": "res://dlc_mosciska/timi.glb", "c": Color("3e5745"), "a": Color("212923"), "off": Vector3(1.6, 0, 2.6)},
		{"id": "henas", "label": "Henas", "glb": "res://characters/henas/henas.glb", "c": Color("69452f"), "a": Color("362419"), "off": Vector3(3.1, 0, 1.3)},
		{"id": "soltys", "label": "Sołtys Andrzej", "glb": "", "c": Color("524234"), "a": Color("2b231b"), "off": Vector3(2.9, 0, -1.6)},
		{"id": "janusz", "label": "Janusz Rola", "glb": "", "c": Color("493b2f"), "a": Color("241d17"), "off": Vector3(1.1, 0, -2.9)},
	]
	for entry in roster:
		var node := Placeholders.load_or_placeholder(entry["glb"], entry["label"], entry["c"], entry["a"])
		_elite_root.add_child(node)
		node.global_position = STADION_POS + entry["off"]
		node.look_at(STADION_POS, Vector3.UP, true)
		_elite_nodes[entry["id"]] = node

	var grzes := Placeholders.make_ghost_grzes()
	_elite_root.add_child(grzes)
	grzes.global_position = STADION_POS + Vector3(-0.9, 0.25, -2.8)
	grzes.look_at(STADION_POS, Vector3.UP, true)
	_elite_nodes["grzes"] = grzes


func _play_scene_07() -> void:
	if _elite_triggered:
		return
	_elite_triggered = true
	hud.set_prompt("")
	player.velocity = Vector3.ZERO

	# Give Bimber & heal player
	var inv: Array = player.get("inventory")
	if not inv.has("Bimber"):
		inv.append("Bimber")
	hud.heal(100.0)
	hud.show_toast("Otrzymałeś Bimber (+HP do pełna! [H] aby pić)", 4.8)

	hud.play_dialogue([
		{"speaker": "Krzychu Manikowski (Dziecko Boga)", "text": "Kurwa, patrzcie kto idzie z lasu! Jacek, podaj mu bimber, ledwo na nogach stoi!", "duration": 4.8},
		{"speaker": "Jacek Wlazły", "text": "Pij, bracie. Nasz domowy — od razu stawia na nogi.", "duration": 3.8},
		{"speaker": "Gracz", "text": "Mieliśmy wypadek z leśniczym Zenonem... z drzew spadł potwór, Mikuś, rozszarpał go! W lesie przy kapliczce modliły się dzieci Basi, a potem wystrzelił ten czerwony laser!", "duration": 6.4},
		{"speaker": "Gracz", "text": "Bezimienny zabrał ciało Zenona w stronę światła. Musimy z tym walczyć, zanim tu przyjdą!", "duration": 4.8},
	], func():
		_enter_stage(3)
	)


# ---------------------------------------------------------------------------
# SCENA 08 — DUCH GRZEGORZA SZULCA, BARIERA I PODZIAL NA GRUPY
# ---------------------------------------------------------------------------
func _raise_barrier_and_attackers() -> void:
	if is_instance_valid(_barrier_dome):
		return
	_barrier_dome = Placeholders.make_barrier_dome(BARRIER_RADIUS)
	add_child(_barrier_dome)
	_barrier_dome.global_position = BARRIER_CENTER
	_barrier_mat = _barrier_dome.material_override as ShaderMaterial

	_attackers_root = Node3D.new()
	_attackers_root.name = "Potwory Drzewa Życia (atak na barierę)"
	add_child(_attackers_root)
	_attackers.clear()
	_attacker_walkers.clear()
	_attacker_angles.clear()
	_attacker_is_pokraka.clear()
	_attacker_base_offsets.clear()
	_attacker_anim_speeds.clear()
	var count := 11
	for i in count:
		var is_pokraka := (i % 2 == 1)
		var attacker: Node3D = Placeholders.make_pokraka_node() if is_pokraka else Placeholders.make_ritual_child_node()
		_attackers_root.add_child(attacker)
		if is_pokraka:
			attacker.scale = Vector3.ONE * _rng.randf_range(0.95, 1.25)
		var ang := lerpf(-0.24, 0.24, float(i) / float(count - 1))
		var base_off := (1.5 if is_pokraka else 2.5) + _rng.randf_range(0.0, 2.2)
		var pos := BARRIER_CENTER + Vector3(cos(ang), 0.0, sin(ang)) * (BARRIER_RADIUS + base_off)
		pos.y = LifeTerrain.height_at(Vector2(pos.x, pos.z))
		attacker.global_position = pos
		var look_center := BARRIER_CENTER
		look_center.y = pos.y
		attacker.look_at(look_center, Vector3.UP, true)
		var w := DlcWalker.new(attacker)
		var anim_spd := _rng.randf_range(0.85, 1.15)
		if is_pokraka:
			w.play_attack(anim_spd, _rng.randf())
		_attackers.append(attacker)
		_attacker_walkers.append(w)
		_attacker_angles.append(ang)
		_attacker_is_pokraka.append(is_pokraka)
		_attacker_base_offsets.append(base_off)
		_attacker_anim_speeds.append(anim_spd)


func _animate_barrier_attack(delta: float) -> void:
	_hit_timer += delta
	_hit_flash = maxf(0.0, _hit_flash - delta * 2.1)
	if _hit_timer >= 1.15:
		_hit_timer = 0.0
		_hit_flash = 1.0
		if not _attackers.is_empty():
			var idx := _rng.randi_range(0, _attackers.size() - 1)
			var chosen := _attackers[idx]
			if is_instance_valid(chosen):
				var hit_p := chosen.global_position + Vector3(0.0, 2.2, 0.0)
				_barrier_mat.set_shader_parameter("hit_pos", hit_p)
	_barrier_mat.set_shader_parameter("hit_flash", _hit_flash)
	_barrier_mat.set_shader_parameter("crack_amount", _crack_amount)

	var t := float(Time.get_ticks_msec()) * 0.004
	for i in _attackers.size():
		var c := _attackers[i]
		if not is_instance_valid(c):
			continue
		var prev_pos := c.global_position
		var is_pokraka := _attacker_is_pokraka[i] if i < _attacker_is_pokraka.size() else false
		var ang := _attacker_angles[i] if i < _attacker_angles.size() else 0.0
		var base_off := _attacker_base_offsets[i] if i < _attacker_base_offsets.size() else 2.5
		var lunge := maxf(0.0, sin(t + float(i) * 1.3))
		var r := BARRIER_RADIUS + base_off - lunge * (0.65 if is_pokraka else 1.8)
		var pos := BARRIER_CENTER + Vector3(cos(ang), 0.0, sin(ang)) * r
		pos.y = LifeTerrain.height_at(Vector2(pos.x, pos.z))
		c.global_position = pos
		if i < _attacker_walkers.size():
			var w: DlcWalker = _attacker_walkers[i]
			if is_pokraka:
				w.play_attack(_attacker_anim_speeds[i] if i < _attacker_anim_speeds.size() else 1.0)
			else:
				w.animate_step(c.global_position.distance_to(prev_pos) + delta * 0.65, true)


func _play_scene_08() -> void:
	hud.play_dialogue([
		{"speaker": "Duch Grzegorza Szulca", "text": "CISZA! Wyczułem złą energię Drzewa Życia. Jeśli go nie powstrzymamy, zmieni każdego z nas w potwory!", "duration": 5.5},
		{"speaker": "Duch Grzegorza Szulca", "text": "Jako jedyny i ostatni król, premier, papież i prezydent Mościsk — wzywam was do wojny! Stawiam barierę nad wsią!", "duration": 6.0},
		{"speaker": "", "text": "Błękitna kopuła zamyka Mościska. Z lasu uderzają w nią Dzieci Basi i pokraki Drzewa Życia — błyski i drapanie na krawędzi bariery!", "duration": 5.0},
		{"speaker": "Duch Grzegorza Szulca", "text": "Podział na grupy: Grupa 1 (Dziecko Boga, Stachu, Jacek) — po wódkę i jabole do sklepu!", "duration": 4.8},
		{"speaker": "Duch Grzegorza Szulca", "text": "Grupa 2 (Timi, Zbychu, Henas) — do Mariana, byłego sołtysa, po Ursusa C-330 z przyczepą!", "duration": 4.8},
		{"speaker": "Duch Grzegorza Szulca", "text": "Grupa 3 (Ty, Sołtys Andrzej, Janusz Rola) — do piwniczki Sołtysa po broń z Grunwaldu, a potem po konia Janusza!", "duration": 5.4},
	], func():
		_dispatch_elite_groups()
		_enter_stage(4)
	)


func _dispatch_elite_groups() -> void:
	# Re-parent Elite NPCs directly under StoryDirector so nobody vanishes or teleports.
	for key in _elite_nodes.keys():
		var npc: Node3D = _elite_nodes[key]
		if not is_instance_valid(npc):
			continue
		var wp := npc.global_position
		var wrot := npc.global_rotation
		if npc.get_parent() != self:
			npc.get_parent().remove_child(npc)
			add_child(npc)
		npc.global_position = wp
		npc.global_rotation = wrot

	if is_instance_valid(_elite_root):
		_elite_root.queue_free()
		_elite_root = null

	# Group 1 (Krzychu, Stasiu, Jacek) -> walk west toward the shop
	var g1_idx := 0
	for id in ["krzychu", "stasiu", "jacek"]:
		var n: Node3D = _elite_nodes.get(id)
		if is_instance_valid(n):
			var w := DlcWalker.new(n)
			var off := float(g1_idx - 1) * 1.15
			var path_g1: Array[Vector3] = [
				Vector3(195.0 + off, 0.0, 14.0),
				Vector3(135.0, 0.0, 11.35 + off * 0.4),
				Vector3(60.0, 0.0, 11.35),
			]
			w.walk_to(path_g1, 1.48 + float(g1_idx) * 0.09, Vector3.INF, true)
			_walkers.append(w)
		g1_idx += 1

	# Group 2 (Timi, Zbychu, Henas) -> walk west toward Marian for Ursus C-330
	var g2_idx := 0
	for id in ["timi", "zbychu", "henas"]:
		var n: Node3D = _elite_nodes.get(id)
		if is_instance_valid(n):
			var w := DlcWalker.new(n)
			var off := float(g2_idx - 1) * 1.15
			var path_g2: Array[Vector3] = [
				Vector3(188.0 + off, 0.0, 13.5),
				Vector3(122.0, 0.0, 11.35 + off * 0.45),
				Vector3(52.0, 0.0, 11.35),
			]
			w.walk_to(path_g2, 1.58 + float(g2_idx) * 0.09, Vector3.INF, true)
			_walkers.append(w)
		g2_idx += 1

	# Group 3 (Sołtys Andrzej, Janusz Rola) -> physically walk along the road to Sołtys's house yard
	var soltys: Node3D = _elite_nodes.get("soltys")
	if is_instance_valid(soltys):
		_soltys_node = soltys
		var ws := DlcWalker.new(soltys)
		var path_s: Array[Vector3] = [
			Vector3(182.0, 0.0, 11.35),
			Vector3(60.0, 0.0, 11.35),
			Vector3(-53.2, 0.0, 11.35),
			Vector3(-53.2, 0.0, 22.5),
			CELLAR_POS + Vector3(-1.4, 0.0, -1.6),
		]
		ws.walk_to(path_s, 3.6, CELLAR_POS, false)
		_walkers.append(ws)

	var janusz: Node3D = _elite_nodes.get("janusz")
	if is_instance_valid(janusz):
		_janusz_node = janusz
		var wj := DlcWalker.new(janusz)
		var path_j: Array[Vector3] = [
			Vector3(182.0, 0.0, 12.2),
			Vector3(60.0, 0.0, 12.0),
			Vector3(-53.8, 0.0, 11.8),
			Vector3(-53.8, 0.0, 22.8),
			CELLAR_POS + Vector3(1.5, 0.0, -1.4),
		]
		wj.walk_to(path_j, 3.5, CELLAR_POS, false)
		_walkers.append(wj)

	# Duch Grzegorza Szulca smoothly floats east to his barrier post
	var grzes: Node3D = _elite_nodes.get("grzes")
	if is_instance_valid(grzes):
		_grzes_node = grzes
		var wg := DlcWalker.new(grzes)
		var path_gr: Array[Vector3] = [
			Vector3(210.0, 1.35, 19.0),
			Vector3(222.0, 1.35, 14.5),
		]
		wg.walk_to(path_gr, 2.6, URSUS_START, false)
		_walkers.append(wg)

	_elite_nodes.clear()


# ---------------------------------------------------------------------------
# SCENA 09A — PIWNICZKA SOLTYSA (POD ZIEMIĄ)
# ---------------------------------------------------------------------------
func _reset_cellar_visuals() -> void:
	if is_instance_valid(_cellar):
		var lid := _cellar.get_node_or_null("HatchLid") as Node3D
		if lid != null:
			lid.rotation.x = 0.0
		var padlock := _cellar.get_node_or_null("HatchLid/Padlock") as Node3D
		if padlock != null:
			padlock.visible = true
	if is_instance_valid(_cellar_interior):
		var hand := _cellar_interior.get_node_or_null("MalaDlon") as Node3D
		if hand != null:
			hand.visible = false
			hand.position = Vector3(0.0, 2.12, -3.445)
		var wl := _cellar_interior.get_node_or_null("WindowLight") as OmniLight3D
		if wl != null:
			wl.light_energy = 0.25


func _spawn_cellar() -> void:
	_spawn_soltys_property()
	if not is_instance_valid(_soltys_node):
		_soltys_node = Placeholders.make_humanoid("Sołtys Andrzej", Color("524234"), Color("2b231b"))
		add_child(_soltys_node)
		_soltys_node.global_position = CELLAR_POS + Vector3(-1.4, 0.0, -1.6)
		_soltys_node.look_at(CELLAR_POS, Vector3.UP, true)

	if stage == 4 and not is_instance_valid(_janusz_node):
		_janusz_node = Placeholders.make_humanoid("Janusz Rola", Color("493b2f"), Color("241d17"))
		add_child(_janusz_node)
		_janusz_node.global_position = CELLAR_POS + Vector3(1.5, 0.0, -1.4)
		_janusz_node.look_at(CELLAR_POS, Vector3.UP, true)


func _pulse_fade(mid_action: Callable) -> void:
	_fade_target = 1.0
	_fade_alpha = 0.85
	if is_instance_valid(_fade_rect):
		_fade_rect.color.a = _fade_alpha
	if mid_action.is_valid():
		mid_action.call()
	get_tree().create_timer(0.18).timeout.connect(func():
		_fade_target = 0.0
	)


func _enter_cellar() -> void:
	_spawn_soltys_property()
	hud.set_prompt("")
	_play_sfx("res://audio/night_far/gate.mp3", -5.0, 0.92)
	if is_instance_valid(_cellar):
		var lid := _cellar.get_node_or_null("HatchLid") as Node3D
		if lid != null:
			lid.rotation.x = 1.38
		var padlock := _cellar.get_node_or_null("HatchLid/Padlock") as Node3D
		if padlock != null:
			padlock.visible = false

	_pulse_fade(func():
		_in_cellar = true
		_set_lamp_buzz(true)
		player.call("place", CELLAR_INTERIOR_POS + Vector3(0.0, 1.70, 1.85), Vector3(0.0, 0.0, -1.0))
		if stage == 4 and not _cellar_scene_started:
			_cellar_scene_started = true
			_walkers.clear()
			if not is_instance_valid(_soltys_node):
				_soltys_node = Placeholders.make_humanoid("Sołtys Andrzej", Color("524234"), Color("2b231b"))
				add_child(_soltys_node)
			if not is_instance_valid(_janusz_node):
				_janusz_node = Placeholders.make_humanoid("Janusz Rola", Color("493b2f"), Color("241d17"))
				add_child(_janusz_node)
			_soltys_node.global_position = CELLAR_INTERIOR_POS + Vector3(-1.35, 0.0, -0.55)
			_soltys_node.look_at(CELLAR_INTERIOR_POS + Vector3(0.0, 0.0, 1.85), Vector3.UP, true)
			_janusz_node.global_position = CELLAR_INTERIOR_POS + Vector3(1.35, 0.0, -0.35)
			_janusz_node.look_at(CELLAR_INTERIOR_POS + Vector3(0.0, 0.0, 1.85), Vector3.UP, true)
			_play_scene_09a()
	)


func _exit_cellar() -> void:
	hud.set_prompt("")
	_play_sfx("res://audio/night_far/gate.mp3", -5.0, 1.05)
	_set_lamp_buzz(false)
	_pulse_fade(func():
		_in_cellar = false
		_window_scare_t = -1.0
		player.call("place", CELLAR_POS + Vector3(0.0, 1.70, -2.5), Vector3(0.0, 0.0, -1.0))
		if stage == 4 and _cellar_scene_done:
			_spawn_paddock()
			if is_instance_valid(_janusz_node):
				_janusz_node.global_position = CELLAR_POS + Vector3(1.5, 0.0, -1.4)
				var wj := DlcWalker.new(_janusz_node)
				var path_j: Array[Vector3] = [
					Vector3(-53.2, 0.0, 22.5),
					Vector3(-53.2, 0.0, 11.35),
					Vector3(78.5, 0.0, 11.35),
					PADDOCK_POS + Vector3(1.4, 0.0, -4.4),
				]
				wj.walk_to(path_j, 3.6, PADDOCK_POS, false)
				_walkers.append(wj)
			if is_instance_valid(_soltys_node):
				_soltys_node.global_position = CELLAR_POS + Vector3(-1.4, 0.0, -1.6)
				var ws := DlcWalker.new(_soltys_node)
				var path_s: Array[Vector3] = [
					Vector3(-53.2, 0.0, 22.5),
					Vector3(-53.2, 0.0, 11.35),
					Vector3(76.0, 0.0, 11.35),
					PADDOCK_POS + Vector3(-1.6, 0.0, -4.4),
				]
				ws.walk_to(path_s, 3.4, PADDOCK_POS, false)
				_walkers.append(ws)
			_enter_stage(5)
	)


func _grant_grunwald_equipment() -> void:
	var inv: Array = player.get("inventory")
	var newly_added := false
	for item in ["Miecz", "Kolczuga", "Hełm"]:
		if not inv.has(item):
			inv.append(item)
			newly_added = true
	if newly_added:
		hud.show_toast("EKWIPUNEK: MIECZ, KOLCZUGA, HEŁM", 4.5)


func _trigger_cellar_window_scare() -> void:
	_window_scare_t = 0.0
	_play_sfx("res://audio/night_far/drag.mp3", -2.0, 1.15)
	var win_target := CELLAR_INTERIOR_POS + Vector3(0.0, 2.15, -3.4)
	if is_instance_valid(_soltys_node):
		_soltys_node.look_at(Vector3(win_target.x, _soltys_node.global_position.y, win_target.z), Vector3.UP, true)
	if is_instance_valid(_janusz_node):
		_janusz_node.look_at(Vector3(win_target.x, _janusz_node.global_position.y, win_target.z), Vector3.UP, true)


func _update_cellar_fx(delta: float) -> void:
	if not is_instance_valid(_cellar_interior):
		return
	_bulb_flicker_t += delta
	var bulb_light := _cellar_interior.get_node_or_null("BulbLight") as OmniLight3D
	var bulb_mesh := _cellar_interior.get_node_or_null("BulbMesh") as MeshInstance3D
	var wave := sin(_bulb_flicker_t * 17.0) * sin(_bulb_flicker_t * 7.3)
	var dip := 0.25 if wave > 0.72 else (0.58 if wave > 0.55 else 1.0)
	if _window_scare_t >= 0.0 and _window_scare_t < 0.35:
		dip = 0.18
	var energy := (4.8 + sin(_bulb_flicker_t * 3.2) * 0.4) * dip
	if bulb_light != null:
		bulb_light.light_energy = energy
	if bulb_mesh != null and bulb_mesh.material_override is StandardMaterial3D:
		(bulb_mesh.material_override as StandardMaterial3D).emission_energy_multiplier = energy * 1.1

	if _window_scare_t >= 0.0:
		_window_scare_t += delta
		var hand := _cellar_interior.get_node_or_null("MalaDlon") as Node3D
		var wl := _cellar_interior.get_node_or_null("WindowLight") as OmniLight3D
		if hand != null:
			if _window_scare_t < 2.6:
				hand.visible = true
				hand.position = Vector3(sin(_window_scare_t * 32.0) * 0.015 * maxf(0.0, 1.0 - _window_scare_t * 3.0), 2.12, -3.445)
			elif _window_scare_t < 3.4:
				hand.visible = true
				hand.position.y = lerpf(2.12, 1.55, (_window_scare_t - 2.6) / 0.8)
			else:
				hand.visible = false
				_window_scare_t = -1.0
		if wl != null:
			wl.light_energy = 3.2 if _window_scare_t >= 0.0 and _window_scare_t < 2.6 else lerpf(3.2, 0.25, clampf((_window_scare_t - 2.6) / 0.8, 0.0, 1.0)) if _window_scare_t >= 2.6 else 0.25


func _play_scene_09a() -> void:
	hud.play_dialogue([
		{"speaker": "", "text": "Andrzej otwiera kłódkę i podnosi klapę. Schodzą we trzech. Żarówka mruga, a w kurzu stoją zbroje i miecze.", "duration": 5.2, "on_show": func(): _play_sfx("res://audio/night_far/cellar.mp3", -5.0, 1.0)},
		{"speaker": "Janusz Rola", "text": "Andrzej... skąd ty to masz?", "duration": 3.4},
		{"speaker": "Sołtys Andrzej", "text": "Spod Grunwaldu.", "duration": 2.8},
		{"speaker": "Janusz Rola", "text": "Byłeś pod Grunwaldem?", "duration": 3.0},
		{"speaker": "Sołtys Andrzej", "text": "Sołtys bywa na różnych zebraniach. (rzuca Graczowi kolczugę) Zakładaj.", "duration": 4.8},
		{"speaker": "Gracz", "text": "(ugina się) Ile to waży?", "duration": 3.0},
		{"speaker": "Sołtys Andrzej", "text": "Mniej niż trumna.", "duration": 2.8},
		{"speaker": "", "text": "[EKWIPUNEK: MIECZ, KOLCZUGA, HEŁM]", "duration": 3.2, "on_show": func(): _grant_grunwald_equipment()},
		{"speaker": "", "text": "Janusz próbuje dopiąć napierśnik na brzuchu.", "duration": 3.4},
		{"speaker": "Janusz Rola", "text": "Skurczył się.", "duration": 2.8},
		{"speaker": "Sołtys Andrzej", "text": "Od sześciuset lat leży i akurat dzisiaj się skurczył.", "duration": 4.2},
		{"speaker": "", "text": "Coś uderza w okienko piwniczne. Za brudną szybą mała dłoń. Po chwili znika.", "duration": 4.6, "on_show": func(): _trigger_cellar_window_scare()},
		{"speaker": "Gracz", "text": "Mówiliście, że bariera trzyma.", "duration": 3.4},
		{"speaker": "Sołtys Andrzej", "text": "(patrzy na okienko) Od tej strony miała trzymać najmocniej. Ruszamy.", "duration": 4.6},
	], func():
		_grant_grunwald_equipment()
		_cellar_scene_done = true
		hud.set_objective("Wyjdź z piwniczki schodami [E] i idź na posesję Janusza Roli")
	)


# ---------------------------------------------------------------------------
# SCENA 09B — POSESJA JANUSZA ROLI I KON
# ---------------------------------------------------------------------------
func _spawn_paddock() -> void:
	if is_instance_valid(_paddock):
		return
	_paddock = Placeholders.make_paddock()
	add_child(_paddock)
	_paddock.global_position = PADDOCK_POS
	_paddock.rotation.y = 0.0

	if not is_instance_valid(_horse):
		_horse = Placeholders.make_horse()
		add_child(_horse)
		_horse.global_position = PADDOCK_POS + Vector3(0.0, 0.0, 0.4)
		_horse.rotation.y = PI
		_horse_walker = DlcWalker.new(_horse)


func _trigger_horse_corner_scare() -> void:
	_horse_scare_t = 0.0


func _update_horse_corner_scare(delta: float) -> void:
	if not is_instance_valid(_horse):
		_horse_scare_t = -1.0
		return
	_horse_scare_t += delta
	var u := clampf(_horse_scare_t / 1.8, 0.0, 1.0)
	var start_p := PADDOCK_POS + Vector3(0.0, 0.0, 0.4)
	var corner_p := PADDOCK_POS + Vector3(-2.6, 0.0, 1.8)
	_horse.global_position = start_p.lerp(corner_p, smoothstep(0.0, 1.0, u))
	var roof_look := PADDOCK_POS + Vector3(0.4, 0.0, 5.2)
	_horse.look_at(roof_look, Vector3.UP, true)
	var head := _horse.get_node_or_null("horse_head") as Node3D
	if head != null:
		head.rotation.x = lerpf(0.0, -0.58, smoothstep(0.0, 1.0, u))
	if _horse_walker != null and u < 1.0:
		_horse_walker.animate_step(delta * 2.1, false)
	if _horse_scare_t >= 2.2:
		_horse_scare_t = -1.0


func _trigger_roof_scare() -> void:
	_roof_scare_t = 0.0
	_tile_landed = false
	_tile_vel = Vector3(0.25, 0.4, -1.35)
	if is_instance_valid(_paddock):
		var creature := _paddock.get_node_or_null("Stajnia/StworNaDachu") as Node3D
		if creature != null:
			creature.visible = true
			creature.position = Vector3(-2.4, 4.18, 5.05)
		var tile := _paddock.get_node_or_null("Stajnia/SpadajacaDachowka") as Node3D
		if tile != null:
			tile.position = Vector3(0.95, 2.86, 3.22)
			tile.rotation = Vector3.ZERO
	_play_sfx("res://audio/night_far/cackle.mp3", -3.0, 1.08)


func _update_roof_scare(delta: float) -> void:
	if not is_instance_valid(_paddock):
		_roof_scare_t = -1.0
		return
	_roof_scare_t += delta
	var creature := _paddock.get_node_or_null("Stajnia/StworNaDachu") as Node3D
	if creature != null:
		var u := clampf(_roof_scare_t / 1.55, 0.0, 1.0)
		creature.position = Vector3(lerpf(-2.4, 3.6, u), 4.18 + absf(sin(u * 18.0)) * 0.08, 5.05)
		creature.rotation.y = PI * 0.5
		if u >= 1.0:
			creature.visible = false
	var tile := _paddock.get_node_or_null("Stajnia/SpadajacaDachowka") as Node3D
	if tile != null and not _tile_landed:
		_tile_vel.y -= 9.8 * delta
		tile.position += _tile_vel * delta
		tile.rotation.x += 5.2 * delta
		tile.rotation.z += 2.1 * delta
		if tile.position.y <= 0.04:
			tile.position.y = 0.04
			tile.rotation = Vector3(0.02, 0.4, 0.04)
			_tile_landed = true
			_play_sfx("res://audio/night_far/gate.mp3", -7.0, 1.85)
	if _roof_scare_t >= 2.2 and _tile_landed:
		_roof_scare_t = -1.0


func _janusz_grab_sword() -> void:
	if not is_instance_valid(_janusz_node):
		return
	var roof_look := PADDOCK_POS + Vector3(0.8, 0.0, 4.8)
	_janusz_node.look_at(Vector3(roof_look.x, _janusz_node.global_position.y, roof_look.z), Vector3.UP, true)
	if _janusz_node.get_node_or_null("HeldSword") == null:
		var sword := Node3D.new()
		sword.name = "HeldSword"
		sword.position = Vector3(0.36, 1.05, 0.34)
		sword.rotation = Vector3(-0.65, 0.0, -0.15)
		var blade := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.055, 0.96, 0.022)
		blade.mesh = bm
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("cfd6dc")
		sm.metallic = 0.88
		sm.roughness = 0.25
		blade.material_override = sm
		blade.position = Vector3(0.0, 0.48, 0.0)
		sword.add_child(blade)
		var guard := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.24, 0.045, 0.045)
		guard.mesh = gm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color("cfa032")
		gmat.metallic = 0.80
		gmat.roughness = 0.35
		guard.material_override = gmat
		sword.add_child(guard)
		_janusz_node.add_child(sword)


func _prepare_horse() -> void:
	hud.set_prompt("")
	if not is_instance_valid(_janusz_node):
		_janusz_node = Placeholders.make_humanoid("Janusz Rola", Color("493b2f"), Color("241d17"))
		add_child(_janusz_node)
	if not is_instance_valid(_soltys_node):
		_soltys_node = Placeholders.make_humanoid("Sołtys Andrzej", Color("524234"), Color("2b231b"))
		add_child(_soltys_node)
	_janusz_node.global_position = PADDOCK_POS + Vector3(1.2, 0.0, -4.4)
	_janusz_node.look_at(PADDOCK_POS + Vector3(0.0, 0.0, 2.0), Vector3.UP, true)
	_soltys_node.global_position = PADDOCK_POS + Vector3(-1.5, 0.0, -4.4)
	_soltys_node.look_at(PADDOCK_POS + Vector3(0.0, 0.0, 2.0), Vector3.UP, true)

	hud.play_dialogue([
		{"speaker": "", "text": "Posesja Janusza Roli. Ze stajni słychać rżenie i walenie kopytami.", "duration": 4.4, "on_show": func(): _play_sfx("res://audio/night_far/beast.mp3", -5.0, 1.15)},
		{"speaker": "Janusz Rola", "text": "Spokojnie, mały. Tatuś wrócił. W blachach, ale wrócił.", "duration": 4.2},
		{"speaker": "", "text": "Koń cofa się w kąt. Nie patrzy na Janusza, tylko na dach.", "duration": 4.2, "on_show": func(): _trigger_horse_corner_scare()},
		{"speaker": "Gracz", "text": "(szeptem) Panie Januszu... on coś widzi.", "duration": 3.6},
		{"speaker": "", "text": "Na dachu przesuwa się coś małego. Dachówka spada. Krótki chichot.", "duration": 4.4, "on_show": func(): _trigger_roof_scare()},
		{"speaker": "Janusz Rola", "text": "(chwyta miecz) Zejdź mi z dachu, gówniarzu! Dopiero kładziony!", "duration": 4.4, "on_show": func(): _janusz_grab_sword()},
		{"speaker": "", "text": "Cisza. Z oddali odpala stary diesel: pyr, pyr, pyr.", "duration": 4.4, "on_show": func(): _play_sfx("res://dlc_mosciska/autobus_silnik.wav", -8.0, 0.60)},
		{"speaker": "Sołtys Andrzej", "text": "Marian dał ursusa. Albo Henas go nie pytał. Janusz, na koń!", "duration": 4.6},
	], func():
		_enter_stage(6)
		if is_instance_valid(_ursus):
			_ursus.global_position = Vector3(122.0, 0.0, URSUS_START.z)
			_ursus_arriving = true
			_ursus_arrive_t = 0.0
	)


# ---------------------------------------------------------------------------
# SCENA 10 — URSUS C-330 I UPADEK BARIERY
# ---------------------------------------------------------------------------
func _build_ursus_road_curve() -> Curve3D:
	var pts: Array[Vector3] = [
		Vector3(165.0, 0.0, 11.35),
		Vector3(185.0, 0.0, 11.35),
		Vector3(209.5, 0.0, 11.35),
	]
	for x in [215.0, 225.0, 235.0, 245.0]:
		var dx: float = x - 209.5
		pts.append(Vector3(x, 0.0, 11.35 - 0.00168 * dx * dx))
	var added_from_forest := false
	if is_instance_valid(forest):
		var mrp = forest.get("main_road_points")
		if mrp is PackedVector2Array and not (mrp as PackedVector2Array).is_empty():
			for p in (mrp as PackedVector2Array):
				if p.x >= 250.0 and p.x <= 385.0:
					pts.append(Vector3(p.x, 0.0, p.y))
					added_from_forest = true
	if not added_from_forest:
		for fallback in [
			Vector2(250.0, 8.58), Vector2(260.0, 7.06), Vector2(270.0, 5.20),
			Vector2(280.0, 3.02), Vector2(290.0, 0.69), Vector2(300.0, -1.75),
			Vector2(310.0, -4.09), Vector2(320.0, -6.42), Vector2(330.0, -8.75),
			Vector2(355.0, -11.5), Vector2(385.0, -10.0),
		]:
			pts.append(Vector3(fallback.x, 0.0, fallback.y))
	var curve := Curve3D.new()
	curve.bake_interval = 0.25
	for i in pts.size():
		var tangent := Vector3.ZERO
		if i > 0 and i < pts.size() - 1:
			tangent = (pts[i + 1] - pts[i - 1]) * 0.25
		curve.add_point(pts[i], -tangent, tangent)
	return curve


func _spawn_ursus_departure() -> void:
	if is_instance_valid(_ursus):
		return
	_ursus_curve = _build_ursus_road_curve()
	var start_pos := _ursus_curve.sample_baked(0.0, true)
	var start_ahead := _ursus_curve.sample_baked(2.2, true)
	var start_dir := (start_ahead - start_pos).normalized()
	var start_yaw := atan2(start_dir.x, start_dir.z)
	var start_right := start_dir.cross(Vector3.UP).normalized()

	_ursus = Placeholders.make_ursus_c330_with_trailer()
	add_child(_ursus)
	_ursus.global_position = start_pos
	_ursus.rotation.y = start_yaw

	# Henas seated at the steering wheel of Ursus C-330 (driver seat top y = 1.38)
	var henas := Placeholders.load_or_placeholder("res://characters/henas/henas.glb", "Henas", Color("69452f"), Color("362419"))
	_ursus.add_child(henas)
	henas.position = Vector3(0.0, 0.90, 0.50)
	DlcWalker.new(henas).pose_sitting(true)
	call_deferred("_reapply_henas_seat", henas)

	# Crew seated along left & right wooden benches inside Przyczepa (bench top y = 1.36)
	var trailer := _ursus.get_node_or_null("Przyczepa") as Node3D
	var crew_parent: Node3D = trailer if trailer != null else _ursus
	var crew_z_off := 0.0 if trailer != null else -3.35
	var crew := [
		# Left bench facing +X (toward center aisle)
		["res://characters/krzychu/krzychu.glb", "Krzychu", Color("3b526b"), Vector3(-0.74, 0.98, 1.15), PI * 0.5],
		["res://characters/stasiu/stasiu.glb", "Stasiu", Color("4a4538"), Vector3(-0.74, 0.98, 0.0), PI * 0.5],
		["", "Sołtys Andrzej", Color("524234"), Vector3(-0.74, 0.98, -1.15), PI * 0.5],
		# Right bench facing -X (toward center aisle)
		["res://characters/jacek/jacek.glb", "Jacek", Color("543931"), Vector3(0.74, 0.98, 1.15), -PI * 0.5],
		["res://dlc_mosciska/zbychu_ludka.glb", "Zbychu", Color("3f4a3c"), Vector3(0.74, 0.98, 0.0), -PI * 0.5],
		["res://dlc_mosciska/timi.glb", "Timi", Color("3e5745"), Vector3(0.74, 0.98, -1.15), -PI * 0.5],
	]
	for item in crew:
		var node := Placeholders.load_or_placeholder(item[0], item[1], item[2], Color("262220"))
		crew_parent.add_child(node)
		var local_p: Vector3 = item[3]
		node.position = Vector3(local_p.x, local_p.y, local_p.z + crew_z_off)
		node.rotation.y = float(item[4])
		node.scale = Vector3.ONE * 0.92
		DlcWalker.new(node).pose_sitting(false)

	# Clean up free-standing staging copies once boarded onto the Ursus/horse
	if is_instance_valid(_soltys_node):
		_soltys_node.queue_free()
		_soltys_node = null

	# Janusz mounts the existing horse at the paddock and trots to the Ursus!
	var rider_pos := start_pos + start_right * 3.1
	if is_instance_valid(_horse):
		_janusz_mounted = _horse
		_horse = null
	else:
		_janusz_mounted = Placeholders.make_horse()
		add_child(_janusz_mounted)
		_janusz_mounted.global_position = rider_pos
		_janusz_mounted.rotation.y = start_yaw
	if _horse_walker == null:
		_horse_walker = DlcWalker.new(_janusz_mounted)
	var janusz_rider: Node3D
	if is_instance_valid(_janusz_node):
		janusz_rider = _janusz_node
		_janusz_node = null
		if janusz_rider.get_parent() != null:
			janusz_rider.get_parent().remove_child(janusz_rider)
	else:
		janusz_rider = Placeholders.make_humanoid("Janusz Rola", Color("493b2f"), Color("241d17"))
	_janusz_mounted.add_child(janusz_rider)
	janusz_rider.position = Vector3(0.0, 1.48, -0.08)
	janusz_rider.rotation = Vector3.ZERO
	DlcWalker.new(janusz_rider).pose_sitting(true)
	if _janusz_mounted.global_position.distance_to(rider_pos) > 3.0:
		_horse_walker.walk_to([
			Vector3(86.0, 0.0, 11.35),
			rider_pos,
		], 3.8, start_pos + start_dir * 8.0, false)
		_walkers.append(_horse_walker)
	else:
		_janusz_mounted.global_position = rider_pos
		_janusz_mounted.rotation.y = start_yaw

	# Duch Grzegorza Szulca uses the already-floated node if present
	if is_instance_valid(_grzes_node):
		_grzes_straining = _grzes_node
		_grzes_node = null
	else:
		_grzes_straining = Placeholders.make_ghost_grzes()
		add_child(_grzes_straining)
		_grzes_straining.global_position = Vector3(222.0, 1.35, 14.5)
	_grzes_straining.look_at(start_pos, Vector3.UP, true)

	# Screen flash for barrier shatter
	_flash_layer = CanvasLayer.new()
	_flash_layer.layer = 40
	add_child(_flash_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(0.75, 0.95, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_layer.add_child(_flash_rect)


func _reapply_henas_seat(henas: Node3D) -> void:
	if is_instance_valid(henas):
		DlcWalker.new(henas).pose_sitting(true)


func _start_departure() -> void:
	_departure_active = true
	_departure_t = 0.0
	hud.set_prompt("")
	_saved_phys = player.is_physics_processing()
	_saved_inp = player.is_processing_input()
	_saved_unh = player.is_processing_unhandled_input()
	player.set_physics_process(false)
	player.set_process_input(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO
	var cam := player.get("cam") as Camera3D
	if is_instance_valid(cam):
		_saved_cam_transform = cam.transform
	hud.play_dialogue([
		{"speaker": "Henas", "text": "Trzymać się przyczepy! Ursus C-330 nie zawiedzie — jedziemy po to cholerne Drzewo Życia!", "duration": 4.8},
		{"speaker": "Krzychu Manikowski (Dziecko Boga)", "text": "Miecze są, bimber jest, jabole są — jadymy!", "duration": 3.8},
		{"speaker": "Duch Grzegorza Szulca", "text": "Nie... bariera... nie utrzymam jej dłużej...!", "duration": 4.2},
	])


func _update_departure(delta: float) -> void:
	_departure_t += delta
	if _ursus_curve == null:
		_ursus_curve = _build_ursus_road_curve()
	var total_len := _ursus_curve.get_baked_length()
	var travel := smoothstep(0.0, 1.0, clampf(_departure_t / 15.0, 0.0, 1.0))
	var dist := travel * total_len
	var pos := _ursus_curve.sample_baked(dist, true)
	var ahead := _ursus_curve.sample_baked(minf(dist + 2.2, total_len), true)
	var dir := ahead - pos
	if dir.length_squared() < 0.0001:
		dir = Vector3.RIGHT
	else:
		dir = dir.normalized()
	var yaw := atan2(dir.x, dir.z)
	var right := dir.cross(Vector3.UP).normalized()

	if is_instance_valid(_ursus):
		_ursus.global_position = pos
		_ursus.rotation.y = yaw
		var trailer := _ursus.get_node_or_null("Przyczepa") as Node3D
		if trailer != null:
			var rear_pos := _ursus_curve.sample_baked(maxf(dist - 3.35, 0.0), true)
			var t_dir := pos - rear_pos
			if t_dir.length_squared() > 0.001:
				var trailer_yaw := atan2(t_dir.x, t_dir.z)
				trailer.rotation.y = clampf(wrapf(trailer_yaw - yaw, -PI, PI), -0.55, 0.55)
	if is_instance_valid(_janusz_mounted):
		var prev_hp := _janusz_mounted.global_position
		_janusz_mounted.global_position = pos + right * 3.1 + Vector3(0.0, absf(sin(_departure_t * 6.5)) * 0.07, 0.0)
		_janusz_mounted.rotation.y = yaw
		if _horse_walker != null:
			_horse_walker.animate_step(_janusz_mounted.global_position.distance_to(prev_hp), true)

	var cam := player.get("cam") as Camera3D
	if is_instance_valid(cam):
		var cam_pos := pos - dir * 6.8 + right * 1.1 + Vector3.UP * 2.95
		cam.look_at_from_position(cam_pos, pos + dir * 14.0 + Vector3.UP * 2.3, Vector3.UP)

	# Ramp cracks as tractor approaches the barrier edge at x = 240
	if not _barrier_shattered and pos.x >= 205.0:
		_crack_amount = clampf((pos.x - 205.0) / 33.0, 0.0, 1.0)
		if is_instance_valid(_grzes_straining):
			_grzes_straining.position.y = 1.2 + sin(_departure_t * 28.0) * 0.14
	if not _barrier_shattered and pos.x >= 238.0:
		_barrier_shattered = true
		if is_instance_valid(_barrier_dome):
			_barrier_dome.queue_free()
			_barrier_dome = null
			_barrier_mat = null
		if is_instance_valid(_grzes_straining):
			_grzes_straining.queue_free()
			_grzes_straining = null
		if is_instance_valid(_flash_rect):
			_flash_rect.color.a = 0.92
		_start_attackers_retreat()
		hud.show_toast("BARIERA RUNĘŁA! Duch Grzegorza Szulca zniknął... Stwory uciekają do Drzewa Życia!", 5.5)

	if is_instance_valid(_flash_rect) and _flash_rect.color.a > 0.0:
		_flash_rect.color.a = maxf(0.0, _flash_rect.color.a - delta * 1.25)

	if _departure_t >= 15.2:
		_finish_departure()


func _finish_departure() -> void:
	_departure_active = false
	if is_instance_valid(_flash_layer):
		_flash_layer.queue_free()
		_flash_layer = null
	var cam := player.get("cam") as Camera3D
	if is_instance_valid(cam):
		cam.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 1.65, 0.0))
	if _ursus_curve != null:
		var total_len := _ursus_curve.get_baked_length()
		var end_pos := _ursus_curve.sample_baked(total_len, true)
		var prev_pos := _ursus_curve.sample_baked(maxf(total_len - 2.2, 0.0), true)
		var end_dir := (end_pos - prev_pos).normalized()
		var end_right := end_dir.cross(Vector3.UP).normalized()
		player.call("place", end_pos + end_right * 2.4 + Vector3.UP * 1.7, end_dir)
	else:
		player.call("place", Vector3(286.0, 1.7, URSUS_START.z + 2.0), Vector3(1.0, 0.0, 0.0))
	player.set_physics_process(_saved_phys)
	player.set_process_input(_saved_inp)
	player.set_process_unhandled_input(_saved_unh)
	hud.unlock_lore("basia")
	hud.unlock_lore("pochloniecie")
	hud.unlock_lore("roj")
	_enter_stage(7)
	hud.play_dialogue([
		{"speaker": "Koniec Aktu I", "text": "Bariera pękła, a Duch Grzegorza Szulca zniknął. Ekipa rusza Ursusem C-330 w stronę Drzewa Życia...", "duration": 6.0},
	])


func _start_attackers_retreat() -> void:
	_retreat_active = true
	_retreat_t = 0.0
	_retreat_starts.clear()
	_retreat_speeds.clear()
	for i in _attackers.size():
		var c := _attackers[i]
		if is_instance_valid(c):
			_retreat_starts.append(c.global_position)
			_retreat_speeds.append(_rng.randf_range(12.5, 15.5))
		else:
			_retreat_starts.append(BARRIER_CENTER + Vector3(BARRIER_RADIUS + 2.5, 0.0, 0.0))
			_retreat_speeds.append(14.0)


func _update_attackers_retreat(delta: float) -> void:
	_retreat_t += delta
	var remaining := 0
	var center_idx := float(_attackers.size() - 1) * 0.5
	for i in _attackers.size():
		var c := _attackers[i]
		if not is_instance_valid(c):
			continue
		var prev_p := c.global_position
		var start_p := _retreat_starts[i]
		var to_tree := TREE_POS - start_p
		to_tree.y = 0.0
		var total_dist := maxf(to_tree.length(), 0.01)
		var dir := to_tree / total_dist
		var side := Vector3(-dir.z, 0.0, dir.x)
		var travelled := _retreat_t * _retreat_speeds[i]
		var progress := clampf(travelled / total_dist, 0.0, 1.0)
		var spread := (float(i) - center_idx) * 1.35 * sin(progress * PI)
		var pos := start_p + dir * travelled + side * spread
		pos.y = LifeTerrain.height_at(Vector2(pos.x, pos.z)) + absf(sin(_retreat_t * 11.5 + float(i) * 1.1)) * 0.09
		c.global_position = pos
		if i < _attacker_walkers.size():
			var rw: DlcWalker = _attacker_walkers[i]
			rw.animate_step(pos.distance_to(prev_p), true)
		var look_target := TREE_POS
		look_target.y = pos.y
		if pos.distance_to(look_target) > 0.2:
			c.look_at(look_target, Vector3.UP, true)
		if Vector2(pos.x - TREE_POS.x, pos.z - TREE_POS.z).length() < 8.0 or progress >= 1.0:
			c.queue_free()
			_attackers[i] = null
		else:
			remaining += 1
	if remaining == 0:
		_retreat_active = false
		if is_instance_valid(_attackers_root):
			_attackers_root.queue_free()
			_attackers_root = null
		_attackers.clear()
