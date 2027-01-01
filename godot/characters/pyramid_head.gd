## Outruns a sprint, but commits to a direction when he raises the blade.
extends Node3D

const TEST_ALL_NIGHTS := true
const SIZE := 2.0
const HEALTH := 20
const SPEED := 5.2
const ENRAGED_SPEED := 6.4
const DAMAGE_MULTIPLIER := 2.0
const WINDUP := 0.9
const RECOVERY := 1.35
const REACH := 2.8 * SIZE
const AUDIO_DIR := "res://characters/pyramid_head/"
const Model = preload("res://characters/pyramid_model.gd")

var pack: Node
var player: CharacterBody3D
var model: Model
var state := "off"
var hp := HEALTH
var elapsed := 0.0
var recoil := 0.0
var stride := 0.0
var walk_weight := 0.0
var clock := 0.0
var repath := 0.0
var path := PackedVector3Array()
var waypoint := 0

var enraged := false
var cleaved := false
var collapsed := false
var last_step := 0
var last_step_var := -1
var groan_timer := 0.0
var candle_groan_cd := 0.0

var drag_player: AudioStreamPlayer3D
var step_player: AudioStreamPlayer3D
var breath_player: AudioStreamPlayer3D
var voice_player: AudioStreamPlayer3D
var windup_player: AudioStreamPlayer3D
var cleave_player: AudioStreamPlayer3D
var impact_player: AudioStreamPlayer3D
var hurt_player: AudioStreamPlayer3D
var spawn_player: AudioStreamPlayer3D

var sfx_spawn: AudioStreamMP3
var sfx_drag: AudioStreamMP3
var sfx_breath: AudioStreamMP3
var sfx_steps: Array[AudioStreamMP3] = []
var sfx_groans: Array[AudioStreamMP3] = []
var sfx_windups: Array[AudioStreamMP3] = []
var sfx_cleaves: Array[AudioStreamMP3] = []
var sfx_ground_slam: AudioStreamMP3
var sfx_hit_player: AudioStreamMP3
var sfx_hurt_metal: Array[AudioStreamMP3] = []
var sfx_hurt_crit: AudioStreamMP3
var sfx_enrage: AudioStreamMP3
var sfx_death_groan: AudioStreamMP3
var sfx_death_collapse: AudioStreamMP3


func _ready() -> void:
	add_to_group("night_boss")
	player = get_parent().player
	pack = get_node("../Spiders")
	_setup_audio()
	var atmosphere := get_node("../Atmosphere")
	atmosphere.mode_changed.connect(_mode)
	_mode(atmosphere.mode)


func _load_mp3(file: String, loop := false) -> AudioStreamMP3:
	var path_res := AUDIO_DIR + file
	var stream: AudioStreamMP3 = null
	if ResourceLoader.exists(path_res):
		stream = load(path_res) as AudioStreamMP3
	if stream == null:
		var abs_path := ProjectSettings.globalize_path(path_res)
		if FileAccess.file_exists(abs_path):
			stream = AudioStreamMP3.load_from_file(abs_path)
	if stream and loop:
		stream = stream.duplicate() as AudioStreamMP3
		stream.loop = true
	return stream


func _load_list(files: Array) -> Array[AudioStreamMP3]:
	var out: Array[AudioStreamMP3] = []
	for f: String in files:
		var s := _load_mp3(f)
		if s:
			out.append(s)
	return out


func _sound(pos: Vector3, unit: float, max_dist: float, gain: float, max_gain := 6.0, stream: AudioStream = null) -> AudioStreamPlayer3D:
	var sound := AudioStreamPlayer3D.new()
	sound.bus = &"SFX"
	sound.position = pos
	sound.unit_size = unit
	sound.max_distance = max_dist
	sound.volume_db = gain
	sound.max_db = max_gain
	sound.attenuation_filter_cutoff_hz = 6500.0
	if stream:
		sound.stream = stream
	add_child(sound)
	return sound


func _setup_audio() -> void:
	sfx_spawn = _load_mp3("spawn_horn.mp3")
	sfx_drag = _load_mp3("blade_drag.mp3", true)
	sfx_breath = _load_mp3("breath_loop.mp3", true)
	sfx_steps = _load_list(["step_1.mp3", "step_2.mp3", "step_3.mp3"])
	sfx_groans = _load_list(["groan_1.mp3", "groan_2.mp3"])
	sfx_windups = _load_list(["windup_1.mp3", "windup_2.mp3"])
	sfx_cleaves = _load_list(["cleave_1.mp3", "cleave_2.mp3"])
	sfx_ground_slam = _load_mp3("ground_slam.mp3")
	sfx_hit_player = _load_mp3("hit_player.mp3")
	sfx_hurt_metal = _load_list(["hurt_metal_1.mp3", "hurt_metal_2.mp3"])
	sfx_hurt_crit = _load_mp3("hurt_crit.mp3")
	sfx_enrage = _load_mp3("enrage.mp3")
	sfx_death_groan = _load_mp3("death_groan.mp3")
	sfx_death_collapse = _load_mp3("death_collapse.mp3")

	drag_player = _sound(Vector3(0.9, 0.25, 1.4), 6.0, 42.0, -38.0, 2.0, sfx_drag)
	step_player = _sound(Vector3(0.0, 0.2, 0.0), 5.5, 38.0, 0.0, 5.0)
	breath_player = _sound(Vector3(0.0, 3.3, -0.3), 3.2, 22.0, -6.0, 1.0, sfx_breath)
	voice_player = _sound(Vector3(0.0, 3.3, -0.3), 8.5, 55.0, 0.0, 7.0)
	windup_player = _sound(Vector3(0.8, 2.2, -0.4), 7.0, 42.0, 2.5, 6.0)
	cleave_player = _sound(Vector3(0.4, 2.0, -1.2), 7.5, 45.0, 3.5, 7.0)
	impact_player = _sound(Vector3(0.2, 0.5, -1.6), 9.0, 55.0, 3.0, 8.0)
	hurt_player = _sound(Vector3(0.0, 2.5, -0.3), 6.5, 38.0, 1.5, 7.0)
	spawn_player = _sound(Vector3(0.0, 3.0, 0.0), 16.0, 75.0, 1.0, 4.0, sfx_spawn)


func _stop_all_audio() -> void:
	for p: AudioStreamPlayer3D in [drag_player, step_player, breath_player, voice_player,
			windup_player, cleave_player, impact_player, hurt_player, spawn_player]:
		if p:
			p.stop()


func _play_one(p: AudioStreamPlayer3D, stream: AudioStream, gain: float, pitch := 1.0) -> void:
	if p == null or stream == null:
		return
	p.stream = stream
	p.volume_db = gain
	p.pitch_scale = pitch
	p.play()


func _pick_other(pool: Array[AudioStreamMP3], last_idx: int) -> int:
	if pool.size() <= 1:
		return 0
	var idx := randi() % pool.size()
	if idx == last_idx:
		idx = (idx + 1) % pool.size()
	return idx


func _play_step() -> void:
	if sfx_steps.is_empty():
		return
	last_step_var = _pick_other(sfx_steps, last_step_var)
	var is_enraged := hp <= HEALTH / 2
	var pitch := randf_range(0.98, 1.12) if is_enraged else randf_range(0.90, 1.04)
	_play_one(step_player, sfx_steps[last_step_var], 2.0 if is_enraged else 0.0, pitch)


func _play_groan() -> void:
	if sfx_groans.is_empty() or voice_player.playing:
		return
	var is_enraged := hp <= HEALTH / 2
	var clip: AudioStreamMP3 = sfx_groans[randi() % sfx_groans.size()]
	_play_one(voice_player, clip, 1.5 if is_enraged else 0.0, randf_range(0.92, 1.05))


func _mode(mode: String) -> void:
	if pack.attacker == self:
		pack.release_attack(self, false)
	_stop_all_audio()
	hide()
	hp = HEALTH
	enraged = false
	cleaved = false
	collapsed = false
	last_step = 0
	last_step_var = -1
	groan_timer = randf_range(4.0, 7.5)
	candle_groan_cd = 0.0
	recoil = 0.0
	stride = 0.0
	walk_weight = 0.0
	clock = 0.0
	repath = 0.0
	elapsed = 0.0
	var active: bool = mode == "night" and (TEST_ALL_NIGHTS or pack.night == 1)
	state = "spawn" if active else "off"
	set_physics_process(active)


func _clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()


## Wait for the shared navigation mesh and the player's final position after a restart.
func _spawn() -> void:
	var here := player.global_position
	for i in 16:
		var offset := -player.global_basis.z.rotated(Vector3.UP, i * 2.4) * 21.0
		var point := NavigationServer3D.map_get_closest_point(pack.nav_map, here + offset)
		if point.distance_to(here) < 14.0 or not pack._connected(point):
			continue
		if not _clear(point + Vector3.UP * 0.25, point + Vector3.UP * 2.7 * SIZE):
			continue
		var route: PackedVector3Array = pack.nav_path(point, here)
		if route.size() < 2 or route[-1].distance_to(here) > 2.0:
			continue
		global_position = _ground(point)
		look_at(Vector3(here.x, point.y, here.z))
		if not model:
			model = Model.new()
			model.scale = Vector3.ONE * SIZE
			add_child(model)
		state = "walk"
		repath = 0.0
		last_step = 0
		groan_timer = randf_range(4.5, 8.0)
		model.pose(0, 0, 0, 0, 0, 0, 0)
		show()
		_play_one(spawn_player, sfx_spawn, 1.0, randf_range(0.96, 1.03))
		if sfx_breath:
			breath_player.volume_db = -6.0
			breath_player.pitch_scale = 1.0
			breath_player.play(randf() * sfx_breath.get_length())
		return
	repath = 1.0


func _physics_process(dt: float) -> void:
	clock += dt
	elapsed += dt
	recoil = maxf(0.0, recoil - dt * 4.0)
	repath -= dt
	groan_timer -= dt
	candle_groan_cd = maxf(0.0, candle_groan_cd - dt)
	if state == "spawn":
		if pack.nav_ok and repath <= 0.0:
			_spawn()
		return
	var is_enraged := hp <= HEALTH / 2
	var moving := false
	var lift := 0.0
	var sweep := 0.0
	var fall := 0.0
	match state:
		"walk":
			moving = _pursue(dt)
			if moving:
				var step_idx := int(floor((stride + PI * 0.5) / PI))
				if step_idx != last_step:
					last_step = step_idx
					_play_step()
			if groan_timer <= 0.0 and not voice_player.playing:
				if global_position.distance_to(player.global_position) <= 36.0:
					_play_groan()
				groan_timer = randf_range(4.2, 8.5) if is_enraged else randf_range(6.0, 12.0)
		"windup":
			lift = smoothstep(0.0, WINDUP * 0.65, elapsed)
			sweep = smoothstep(WINDUP - 0.27, WINDUP, elapsed)
			if not cleaved and elapsed >= WINDUP - 0.27:
				cleaved = true
				if not sfx_cleaves.is_empty():
					var clip: AudioStreamMP3 = sfx_cleaves[randi() % sfx_cleaves.size()]
					_play_one(cleave_player, clip, 3.5, randf_range(0.94, 1.05))
			if elapsed >= WINDUP:
				_impact()
		"recover":
			sweep = 1.0 - smoothstep(0.55, RECOVERY, elapsed)
			lift = sweep * sweep
			if elapsed >= RECOVERY:
				state = "walk"
				repath = 0.0
		"dead":
			fall = smoothstep(0.0, 1.15, elapsed)
			if not collapsed and fall >= 0.85:
				collapsed = true
				_play_one(impact_player, sfx_death_collapse, 4.0, randf_range(0.95, 1.02))
			if fall >= 1.0:
				set_physics_process(false)
	walk_weight = move_toward(walk_weight, float(moving), dt * 5.0)
	if state != "dead" and sfx_drag and walk_weight > 0.02:
		if not drag_player.playing:
			drag_player.play(randf() * sfx_drag.get_length())
		var drag_target := (-2.0 if is_enraged else -4.5) + 1.5 * sin(stride)
		drag_player.volume_db = lerpf(-38.0, drag_target, walk_weight)
		drag_player.pitch_scale = (1.07 if is_enraged else 0.96) + 0.04 * sin(stride)
	elif drag_player.playing:
		drag_player.stop()
	if state != "dead" and sfx_breath:
		if not breath_player.playing:
			breath_player.play(randf() * sfx_breath.get_length())
		breath_player.volume_db = move_toward(breath_player.volume_db, -3.5 if is_enraged else -6.0, dt * 6.0)
		breath_player.pitch_scale = move_toward(breath_player.pitch_scale, 1.12 if is_enraged else 1.0, dt * 0.6)
	model.pose(clock, stride, walk_weight, lift, sweep, recoil, fall)


## The navigation surface sits slightly above the road.
func _ground(point: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.35, point + Vector3.DOWN * 0.55, 1)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return floor_hit.get("position", point)


func _can_hit() -> bool:
	return not player.flying and player.stunned <= 0.0 and player.is_processing_unhandled_input() \
		and absf(player.global_position.y - global_position.y) < 1.2 \
		and _clear(global_position + Vector3.UP * 1.25, player.global_position + Vector3.UP)


func _pursue(dt: float) -> bool:
	var to := player.global_position - global_position
	to.y = 0
	if to.length() <= 3.45 and (player.stunned > 0.0 or _can_hit()):
		rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), 5.5 * dt)
		if player.stunned <= 0.0 and -global_basis.z.dot(to.normalized()) > 0.95 and pack.claim_attack(self):
			state = "windup"
			elapsed = 0.0
			cleaved = false
			if not sfx_windups.is_empty():
				var clip: AudioStreamMP3 = sfx_windups[randi() % sfx_windups.size()]
				_play_one(windup_player, clip, 2.5, randf_range(0.95, 1.05))
		return false
	if repath <= 0.0:
		path = pack.nav_path(global_position, player.global_position)
		waypoint = 1
		repath = 0.2
	var dir := Vector3.ZERO
	while waypoint < path.size():
		dir = path[waypoint] - global_position
		dir.y = 0
		if dir.length() >= 0.18:
			break
		waypoint += 1
	if waypoint >= path.size():
		return false
	rotation.y = rotate_toward(rotation.y, atan2(-dir.x, -dir.z), 5.5 * dt)
	var speed := SPEED if hp > HEALTH / 2 else ENRAGED_SPEED
	var step := dt * speed * (1.0 + 0.12 * sin(stride))
	var next := _ground(global_position + dir.limit_length(step))
	var flame: Node3D = pack.lit(next)
	if flame and next.distance_to(flame.global_position) < global_position.distance_to(flame.global_position):
		if candle_groan_cd <= 0.0:
			_play_groan()
			candle_groan_cd = 4.5
		return false
	global_position = next
	stride += step * 4.1 / SIZE
	return true


func _impact() -> void:
	state = "recover"
	elapsed = 0.0
	var to := player.global_position - global_position
	to.y = 0
	var hit: bool = to.length() <= REACH and -global_basis.z.dot(to.normalized()) > 0.71 \
		and _can_hit() and not pack.lit(player.global_position)
	if hit:
		_play_one(impact_player, sfx_hit_player, 4.5, randf_range(0.95, 1.03))
		player.knock_down(0.65)
		get_node("../Atmosphere").flicker(0.45)
		pack.fx_amount = 0.9
	else:
		_play_one(impact_player, sfx_ground_slam, 3.0, randf_range(0.93, 1.04))
	pack.release_attack(self, hit, DAMAGE_MULTIPLIER)


func upon_player() -> bool:
	return state == "windup"


func strike(cam: Camera3D) -> bool:
	if not visible or not can_process() or state == "dead" or player.stunned > 0.0:
		return false
	# The plank can reach the front of the apron even when his centre is farther away.
	var target := global_position + Vector3.UP * 1.65
	target += target.direction_to(cam.global_position) * 0.32 * SIZE
	var to := target - cam.global_position
	if to.length() > 2.95 or -cam.global_basis.z.dot(to.normalized()) < 0.56 or not _clear(cam.global_position, target):
		return false
	var crit := state == "recover"
	hp = maxi(0, hp - (2 if crit else 1))
	recoil = 1.0
	if crit and sfx_hurt_crit:
		_play_one(hurt_player, sfx_hurt_crit, 4.0, randf_range(0.95, 1.04))
	elif not sfx_hurt_metal.is_empty():
		var clip: AudioStreamMP3 = sfx_hurt_metal[randi() % sfx_hurt_metal.size()]
		_play_one(hurt_player, clip, 1.5, randf_range(0.93, 1.07))
	if hp == 0:
		if pack.attacker == self:
			pack.release_attack(self, false)
		state = "dead"
		elapsed = 0.0
		collapsed = false
		drag_player.stop()
		breath_player.stop()
		windup_player.stop()
		cleave_player.stop()
		_play_one(voice_player, sfx_death_groan, 3.5, randf_range(0.95, 1.02))
	elif not enraged and hp <= HEALTH / 2:
		enraged = true
		_play_one(voice_player, sfx_enrage, 4.5, 1.0)
		groan_timer = randf_range(5.0, 9.0)
	return true


func status() -> String:
	if state == "dead":
		return "PYRAMID HEAD POKONANY\n"
	if not visible or global_position.distance_to(player.global_position) > 16.0:
		return ""
	return "PYRAMID HEAD   %d / %d\n" % [hp, HEALTH]
