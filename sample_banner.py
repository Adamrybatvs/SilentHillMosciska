"""Sample the fence banner from the supplied fourth view into a vertex color grid."""
import numpy as np, bpy, sys, os
ref=bpy.data.images.load(sys.argv[-1])
w,h=ref.size
pixels=np.empty(w*h*4,dtype=np.float32)
ref.pixels.foreach_get(pixels)
pixels=pixels.reshape(h,w,4)[::-1]
u,v=np.meshgrid(np.linspace(0,1,145),np.linspace(0,1,73))
x=(1809+u*187+v*2)*w/2125
y=(725+u*36+v*(82+u*27))*h/1262
np.save(os.path.abspath("textures/banner_vertices.npy"),pixels[y.astype(int),x.astype(int),:3])
