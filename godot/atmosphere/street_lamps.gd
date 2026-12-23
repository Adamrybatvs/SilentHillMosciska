## Night street lighting: sodium lamps on the concrete poles along the near verge.
## The pole heads come from build_house.py (POLES, PY = FENCE_Y - 0.45, head 1.29-1.86 m off the pole
## towards the road, underside at 10.29 m), srodek.py (31.6, 79.05) and wiata.py (163.2);
## srodek.py moves every pole east of number 12 by 6.5 m.
## East of 209.5 the road bends towards Blender +Y: 0.15 m at 218.8, 5.05 m at 264.3.
## One lamp near the house flickers and buzzes, one further east stutters now and then; the rest burn.
## fog_town.gd creates this node and calls set_on() when night starts or ends.
extends Node3D

const SODIUM := Color(1.0, 0.62, 0.30)
# Godot (x, y, z) of the lamp head underside, kind, shadows
const LAMPS := [
	[Vector3(-165.6, 10.2, -4.2), "on", false],
	[Vector3(-147.1, 9.26, 18.77), "on", false],
	[Vector3(-132.7, 10.2, -1.42), "on", false],
	[Vector3(-86.6, 10.2, -0.72), "on", false],
	[Vector3(-50.4, 10.2, 1.28), "on", false],
	[Vector3(-6.9, 10.2, 7.63), "flicker", true],
	[Vector3(31.6, 10.2, 7.63), "on", true],
	[Vector3(79.05, 10.45, 6.55), "on", false],
	[Vector3(125.0, 10.2, 7.55), "stutter", false],
	[Vector3(169.7, 10.45, 5.41), "on", false],
	[Vector3(218.8, 10.2, 2.63), "on", false],
	[Vector3(264.3, 10.2, -4.97), "on", false],
]

var lamps: Array = []          # {light, glow_mat, kind, level, timer, buzz}
var on := false


func _ready() -> void:
	for l in LAMPS:
		var pos: Vector3 = l[0]
		var kind: String = l[1]
		var light := SpotLight3D.new()
		light.position = pos - Vector3(0, 0.08, 0)
		light.rotation.x = -PI / 2.0                   # straight down
		light.light_color = SODIUM
		light.light_energy = 0.0
		light.spot_range = 28.0
		light.spot_angle = 68.0
		light.spot_angle_attenuation = 0.88
		light.spot_attenuation = 1.05
		light.shadow_enabled = l[2]
		light.shadow_blur = 2.0
		light.light_volumetric_fog_energy = 1.55
		light.visible = false
		add_child(light)
		# the lamp's glass: a small bright disc under the head that makes the glow halo
		var glass := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.16
		disc.bottom_radius = 0.13
		disc.height = 0.04
		glass.mesh = disc
		glass.position = pos - Vector3(0, 0.03, 0)
		glass.scale = Vector3(1.0, 1.0, 1.6)
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.albedo_color = Color(0.08, 0.07, 0.06)
		gm.emission_enabled = true
		gm.emission = SODIUM
		gm.emission_energy_multiplier = 0.0
		glass.material_override = gm
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)
		var buzz: AudioStreamPlayer3D = null
		if kind == "flicker":
			buzz = AudioStreamPlayer3D.new()
			buzz.bus = &"SFX"
			buzz.stream = preload("res://audio/lamp_buzz.wav")
			buzz.position = pos
			buzz.volume_db = -6.0
			buzz.unit_size = 3.0
			buzz.max_distance = 30.0
			add_child(buzz)
		lamps.append({"light": light, "glass": gm, "kind": kind, "level": 1.0, "timer": randf_range(1.0, 4.0), "burst": 0.0, "buzz": buzz})


func set_on(v: bool) -> void:
	on = v
	for lp in lamps:
		var lit: bool = v and lp["kind"] != "dead"
		lp["light"].visible = lit
		_set_level(lp, 1.0 if lit else 0.0)
		if lp["buzz"]:
			if lit:
				lp["buzz"].play()
			else:
				lp["buzz"].stop()


func _set_level(lp: Dictionary, level: float) -> void:
	lp["level"] = level
	lp["light"].light_energy = 50.0 * level     # 10 m up: warmer sodium pool reaches the road clearly
	lp["glass"].emission_energy_multiplier = 14.0 * level


func _process(delta: float) -> void:
	if not on:
		return
	for lp in lamps:
		match lp["kind"]:
			"flicker":
				# mostly on, with bursts of rapid on/off every few seconds; the buzz follows the light
				lp["timer"] -= delta
				if lp["burst"] > 0.0:
					lp["burst"] -= delta
					_set_level(lp, 0.0 if randf() < 0.45 else randf_range(0.3, 1.1))
					if lp["burst"] <= 0.0:
						_set_level(lp, 0.0 if randf() < 0.3 else 1.0)    # sometimes it stays dark a while
				elif lp["timer"] <= 0.0:
					lp["burst"] = randf_range(0.3, 1.6)
					lp["timer"] = randf_range(2.0, 7.0)
				elif lp["level"] < 0.05 and randf() < delta * 0.8:
					_set_level(lp, 1.0)
				lp["buzz"].volume_db = lerpf(-30.0, -6.0, lp["level"])
			"stutter":
				lp["timer"] -= delta
				if lp["burst"] > 0.0:
					lp["burst"] -= delta
					_set_level(lp, 0.15 + 0.85 * float(randf() < 0.5))
					if lp["burst"] <= 0.0:
						_set_level(lp, 1.0)
				elif lp["timer"] <= 0.0:
					lp["burst"] = randf_range(0.15, 0.5)
					lp["timer"] = randf_range(8.0, 20.0)
