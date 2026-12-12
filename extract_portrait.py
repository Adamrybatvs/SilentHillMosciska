"""Extract the first-frame portrait texture from the supplied video with Blender's sequencer."""
import bpy,sys,os
s=bpy.context.scene
s.render.resolution_percentage=100
s.render.resolution_x,s.render.resolution_y=784,1168
ed=s.sequence_editor_create()
clip=ed.strips.new_movie("Source",sys.argv[-1],channel=1,frame_start=1)
s.render.resolution_x,s.render.resolution_y=200,250
clip.transform.offset_x=392-225
clip.transform.offset_y=275-584
s.view_settings.view_transform="Standard"
s.render.image_settings.file_format='PNG'
s.render.filepath=os.path.abspath("godot/characters/krzychu/portrait.png")
s.frame_set(1)
bpy.ops.render.render(write_still=True)
