"""Run Blender -b out/mosciska.blend -P preview.py -- [camera names]."""
import bpy,sys,os
s=bpy.context.scene
missing=[i.filepath for i in bpy.data.images if i.source=='FILE' and i.filepath and not os.path.isfile(bpy.path.abspath(i.filepath))]
print("Missing textures",missing, "Objects",len(s.objects),flush=True)
assert not missing
s.eevee.use_raytracing=False
s.eevee.taa_render_samples=24
s.render.resolution_percentage=100
s.render.use_persistent_data=True
for name in sys.argv[sys.argv.index('--')+1:]:
    s.camera=bpy.data.objects['Cam'+name]
    s.render.resolution_x,s.render.resolution_y=(1800,1200) if name=='Mosciska' else (1530,900)
    s.render.filepath='//'+name.lower()+'.png'
    bpy.ops.render.render(write_still=True)

