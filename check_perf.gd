# Frame times at the resolution the game is played in (default 2560x1440), vsync off.
# walk:  goes along the whole street, two passes (first = things seen for the first time), logs every frame
# cost:  stands in a few places and switches one effect off at a time to show what it costs
# Run: Godot_console --path godot --script ../check_perf.gd -- --no-story --test=walk [--modes=day,fog,night] [--size=2560x1440] [--quality=0..2] [--leg=3 starts at the house, where the game does]
extends SceneTree

const PATH := [Vector3(274, 1.7, 3.0), Vector3(211.5, 1.7, 11.2), Vector3(60, 1.7, 9.6), Vector3(0, 1.7, 9.6), Vector3(-60, 1.7, 10.4),
	Vector3(-128, 1.7, 9.6), Vector3(-164.4, 1.7, 12.0), Vector3(-161.4, 1.7, 27.0)]
const SPEED := 14.0
const STANDS := {"street_w": [Vector3(5.5, 1.75, 9.6), Vector3(-40.0, 2.0, 11.0)],
	"terrace": [Vector3(-29.5, 1.75, 13.2), Vector3(-45.0, 2.8, 0.0)]}

var game: Node
var player: Node
var env: Environment
var rid: RID


func _initialize() -> void:
	run.call_deferred()


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.trim_prefix("--" + name + "=")
	return fallback


func run() -> void:
	seed(7)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var size := arg("size", "2560x1440").split("x")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.size = Vector2i(int(size[0]), int(size[1]))
	DisplayServer.window_set_position(Vector2i.ZERO)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 30:
		await process_frame
	player = game.get_node("Player")
	player.flying = true
	env = game.env
	rid = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var menu := game.get_node("ControlsMenu")
	menu.quality = int(arg("quality", str(menu.quality)))     # 0 best, 1 balanced, 2 fast; not saved
	menu._apply_quality()
	print("PERF quality ", menu.QUALITY[menu.quality][0], " window ", root.size, " scale ", root.scaling_3d_scale, " adapter ", RenderingServer.get_video_adapter_name())
	for mode in arg("modes", "day,fog,night").split(","):
		game.get_node("Atmosphere").set_mode(mode)
		for i in 60:
			await process_frame
		if arg("test", "walk") == "walk":
			for lap in int(arg("laps", "2")):
				await walk(mode, lap + 1)
		else:
			await cost(mode)
	quit()


func compiled() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))


func walk(mode: String, lap: int) -> void:
	var rows := []
	var leg := int(arg("leg", "0"))
	var at: Vector3 = PATH[leg]
	var last := Time.get_ticks_usec()
	var pipes := compiled()
	while leg < PATH.size() - 1:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		var p := compiled()
		rows.append({"dt": dt, "gpu": RenderingServer.viewport_get_measured_render_time_gpu(rid), "cpu": RenderingServer.viewport_get_measured_render_time_cpu(rid),
			"proc": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, "phys": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			"pipes": p - pipes, "x": at.x, "z": at.z})
		pipes = p
		var to: Vector3 = PATH[leg + 1] - at
		var move := SPEED * minf(dt, 50.0) / 1000.0
		if to.length() <= move:
			at = PATH[leg + 1]
			leg += 1
		else:
			at += to.normalized() * move
			player.place(at, to.normalized())
	rows = rows.slice(3)
	var line := "WALK %-5s lap %d: %4d frames" % [mode, lap, rows.size()]
	for k in ["dt", "gpu", "cpu", "phys"]:
		var v: Array = rows.map(func(r): return r[k])
		v.sort()
		line += "  %s p50 %.1f p95 %.1f p99 %.1f max %.1f" % [k, v[v.size() / 2], v[int(v.size() * 0.95)], v[int(v.size() * 0.99)], v[-1]]
	print(line, "  over 16.7 ms: %d %%  over 33 ms: %d" % [100 * rows.filter(func(r): return r.dt > 16.7).size() / rows.size(), rows.filter(func(r): return r.dt > 33.3).size()],
		"  vram %d MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576))
	rows.sort_custom(func(a, b): return a.dt > b.dt)
	for r in rows.slice(0, 6):
		print("   slow dt %.1f gpu %.1f cpu %.1f process %.1f physics %.1f pipelines %d at x %.0f z %.0f" % [r.dt, r.gpu, r.cpu, r.proc, r.phys, r.pipes, r.x, r.z])


func gpu_time() -> Array:
	for i in 14:
		await process_frame
	var g := []
	var c := 0.0
	for i in 16:
		await process_frame
		g.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		c += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	g.sort()
	return [g[8], c / 16.0]


func cost(mode: String) -> void:
	var sun: DirectionalLight3D = game.sun
	var leaves: Array = root.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree() and m.mesh and range(m.mesh.get_surface_count()).any(func(s):
		var mat: Material = m.get_active_material(s)
		return mat is ShaderMaterial and mat.shader and "leaf" in mat.shader.resource_path))
	var uses := func(m, word): return range(m.mesh.get_surface_count()).any(func(s):
		var mat: Material = m.get_active_material(s)
		return mat is ShaderMaterial and mat.shader and word in mat.shader.resource_path)
	var shown: Array = root.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.is_visible_in_tree() and m.mesh)
	var grass: Array = shown.filter(func(m): return uses.call(m, "grass.gdshader"))
	var solids: Array = shown.filter(func(m): return m.cast_shadow == 1 and not m in leaves)
	var back := env.background_mode
	var smooth := root.msaa_3d
	var tries := {
		"sdfgi": [func(): env.sdfgi_enabled = false, func(): env.sdfgi_enabled = true],
		"ssil": [func(): env.ssil_enabled = false, func(): env.ssil_enabled = true],
		"ssao": [func(): env.ssao_enabled = false, func(): env.ssao_enabled = true],
		"ssr": [func(): env.ssr_enabled = false, func(): env.ssr_enabled = true],
		"volumetric": [func(): env.volumetric_fog_enabled = false, func(): env.volumetric_fog_enabled = true],
		"glow": [func(): env.glow_enabled = false, func(): env.glow_enabled = true],
		"msaa": [func(): root.msaa_3d = Viewport.MSAA_DISABLED, func(): root.msaa_3d = smooth],
		"msaa to 2x": [func(): root.msaa_3d = Viewport.MSAA_2X, func(): root.msaa_3d = smooth],
		"sun shadow": [func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		"shadow 8192->4096": [func(): RenderingServer.directional_shadow_atlas_set_size(4096, true), func(): RenderingServer.directional_shadow_atlas_set_size(8192, true)],
		"shadow filter->low": [func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW), func(): RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)],
		"leaves": [func(): for m in leaves: m.visible = false, func(): for m in leaves: m.visible = true],
		"sky realtime": [func(): env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL, func(): env.sky.process_mode = Sky.PROCESS_MODE_REALTIME],
		"sun size 0 (no pcss)": [func(): sun.set_meta("a", sun.light_angular_distance); sun.light_angular_distance = 0.0, func(): sun.light_angular_distance = sun.get_meta("a")],
		"no pcss + 4096": [func(): sun.set_meta("a", sun.light_angular_distance); sun.light_angular_distance = 0.0; RenderingServer.directional_shadow_atlas_set_size(4096, true), func(): sun.light_angular_distance = sun.get_meta("a"); RenderingServer.directional_shadow_atlas_set_size(8192, true)],
		"leaf shadows": [func(): for m in leaves: m.cast_shadow = 0, func(): for m in leaves: m.cast_shadow = 1],
		"other shadows": [func(): for m in solids: m.cast_shadow = 0, func(): for m in solids: m.cast_shadow = 1],
		"grass": [func(): for m in grass: m.visible = false, func(): for m in grass: m.visible = true],
		"sky shader": [func(): env.background_mode = Environment.BG_COLOR, func(): env.background_mode = back],
		"mist veil": [func(): game.get_node("VillageMist").visible = false, func(): game.get_node("VillageMist").visible = true],
		"all shading": [func(): root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED, func(): root.debug_draw = Viewport.DEBUG_DRAW_DISABLED],
		"aniso": [func(): root.anisotropic_filtering_level = Viewport.ANISOTROPY_DISABLED, func(): root.anisotropic_filtering_level = Viewport.ANISOTROPY_16X],
		"3d scale 0.77 fsr1": [func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = 0.77, func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = 1.0],
	}
	var had := {"ssr": env.ssr_enabled, "volumetric": env.volumetric_fog_enabled, "glow": env.glow_enabled}
	for stand in STANDS:
		player.place(STANDS[stand][0], STANDS[stand][1] - STANDS[stand][0])
		for i in 20:
			await process_frame
		var base: Array = await gpu_time()
		var line := "COST %-5s %-8s all on: gpu %.1f cpu %.1f |" % [mode, stand, base[0], base[1]]
		for t in tries:
			if arg("only", "") != "" and not t in arg("only", "").split(","):
				continue
			if not had.get(t, true):
				continue
			tries[t][0].call()
			var off: Array = await gpu_time()
			tries[t][1].call()
			line += " %s %.1f |" % [t, base[0] - off[0]]
		var again: Array = await gpu_time()
		print(line, " (base again %.1f)" % again[0])
