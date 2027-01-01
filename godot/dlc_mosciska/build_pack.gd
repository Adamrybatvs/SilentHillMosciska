extends SceneTree

const FILES := [
	"dlc_mosciska/henas_song_menu.gd",
	"dlc_mosciska/dlc_world.gd",
	"dlc_mosciska/empty_spiders.gd",
	"dlc_mosciska/henas_performance.gd",
	"dlc_mosciska/henas_song.mp3",
	"dlc_mosciska/henas_song_motion.json",
	"dlc_mosciska/entry.gd",
	"dlc_mosciska/entry.tscn",
	"dlc_mosciska/autobus_silnik.wav",
	"dlc_mosciska/forest.gd",
	"dlc_mosciska/life_terrain.gd",
	"dlc_mosciska/fog_boundary.gd",
	"dlc_mosciska/golf.gd",
	"dlc_mosciska/intro_cutscene.gd",
	"dlc_mosciska/lesniczy_actor.gd",
	"dlc_mosciska/lesniczy.scn",
	"dlc_mosciska/loading_screen.gd",
	"dlc_mosciska/presentation.gd",
	"dlc_mosciska/loadingmosciska.png",
	"dlc_mosciska/manifest.json",
	"dlc_mosciska/menu_background.jpg",
	"dlc_mosciska/pine_tree.glb",
	"dlc_mosciska/tree_of_life.gd",
	"dlc_mosciska/world_map.gd",
	"dlc_mosciska/zenon_dialogue.gd",
	"dlc_mosciska/zenon_ambush.gd",
	"dlc_mosciska/zenon_creature_model.bin",
	"dlc_mosciska/ritual_scene.gd",
	"dlc_mosciska/ritual_sky.gdshader",
	"dlc_mosciska/dlc_placeholders.gd",
	"dlc_mosciska/dlc_walker.gd",
	"dlc_mosciska/dlc_hud.gd",
	"dlc_mosciska/story_director.gd",
	"dlc_mosciska/prayer_voice/lines.json",
	"dlc_mosciska/ritual_creature.bin",
	"dlc_mosciska/zbychu_ludka.glb",
	"dlc_mosciska/timi.glb",
	"dlc_mosciska/bezimienny.glb",
	"dlc_mosciska/pokraka_drzewa_zycia.glb",
	"dlc_mosciska/ambush_scream_1.mp3",
	"dlc_mosciska/ambush_scream_2.mp3",
	"dlc_mosciska/ambush_scream_3.mp3",
	"ui/dialogue_box.gd",
	"ui/sanity.gd",
	"story/outbreak.gd",
]
const PACK_NAME := "dlc_mosciska.pck"

func _initialize() -> void:
	var packer := PCKPacker.new()
	var output_path := ProjectSettings.globalize_path("res://dlc/" + PACK_NAME)
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	var start_error := packer.pck_start(output_path)
	if start_error != OK:
		push_error("Nie można utworzyć paczki DLC: %s" % error_string(start_error))
		quit(1)
		return
	var files := FILES.duplicate()
	for line in 7:
		for voice in 3:
			files.append("dlc_mosciska/prayer_voice/line_%d_%d.wav" % [line, voice])
	for i in range(1, 11):
		files.append("dlc_mosciska/zenon_voice/zenek%d.mp3" % i)
	for i in [8, 9, 11]:
		files.append("dlc_mosciska/zenon_voice/%d.zenon.mp3" % i)
	for i in range(1, 13):
		files.append("dlc_mosciska/hero_voice/%d.bohater.mp3" % i)
	if FileAccess.file_exists("res://dlc_mosciska/intro_music.ogg"):
		files.append("dlc_mosciska/intro_music.ogg")
	for relative_path in files:
		var source_path := ProjectSettings.globalize_path("res://" + relative_path)
		var target_path: String = "res://" + relative_path
		var add_error := packer.add_file(target_path, source_path)
		if add_error != OK:
			push_error("Nie można dodać %s do DLC: %s" % [relative_path, error_string(add_error)])
			quit(1)
			return
	var flush_error := packer.flush()
	if flush_error != OK:
		push_error("Nie można zapisać paczki DLC: %s" % error_string(flush_error))
		quit(1)
		return
	print("Gotowe DLC: " + output_path)
	quit(0)




