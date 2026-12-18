"""Build Młody. Blender -b -P build_mlody.py. Local axes X right, -Y front, Z up."""
import bpy, os
from math import sin, cos, pi, exp
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root = os.path.dirname(os.path.abspath(__file__))
palette = dict(tee="242932", trim="12151a", stripe="b83921", print="c8c8bc", skin="bd8269",
               pants="353e49", seam="202732", boot="322e2b", sole="171717", lace="967859")
materials = {}
for key, value in palette.items():
    m = bpy.data.materials.new(key)
    rgb = tuple((v/255)**2.2 for v in bytes.fromhex(value))
    m.diffuse_color = (*rgb,1)
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = (*rgb,1)
    bs.inputs["Roughness"].default_value = .85
    materials[key] = m

def group(name):
    global parent
    parent = bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(parent)

def mesh(mat, verts, faces):
    data = bpy.data.meshes.new(mat)
    data.from_pydata(verts,[],faces)
    data.materials.append(materials[mat])
    for f in data.polygons: f.use_smooth=True
    obj=bpy.data.objects.new(mat+"Surface",data)
    bpy.context.collection.objects.link(obj)
    obj.parent=parent

def loft(mat, rows, warp=None, x=0, n=40):
    verts,faces=[],[]
    for j,row in enumerate(sorted(rows)):
        z,w,d,*offset=row
        for i in range(n):
            t=2*pi*i/n
            p=Vector((x+w*sin(t),-d*cos(t)-sum(offset),z))
            if warp: warp(p,t)
            verts.append(p)
            a=j*n+i
            b=j*n+(i+1)%n
            if j: faces.append((a-n,b-n,b,a))
    faces.extend([tuple(reversed(range(n))),tuple(range(len(verts)-n,len(verts)))])
    mesh(mat,verts,faces)

def line(mat,a,b,r):
    a,b=Vector(a),Vector(b)
    axis=(b-a).normalized()
    u=axis.orthogonal().normalized()*r
    v=axis.cross(u)
    mesh(mat,[p+u*cos(i*pi/4)+v*sin(i*pi/4) for p in (a,b) for i in range(8)],
         [(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)])

def fabric(p,t):
    x,y,z=p
    tension=exp(-((z-.105)/.125)**2)
    p.z+=.009*sin(3*t+z*13)*tension
    p.y+=.005*sin(7*t+z*28)*tension
    if cos(t)>0:
        p.y-=.022*exp(-((abs(x)-.105)/.082)**2-((z-.46)/.08)**2)*cos(t)
        p.y+=.008*exp(-(x/.022)**2-((z-.47)/.11)**2)

group("Jersey")
loft("skin",[(.54,.088,.076),(.61,.078,.073,.006),(.69,.072,.077,.034),(.742,.063,.066,.044)])
loft("tee",[(-.018,.212,.176),(-.005,.211,.176),(.012,.205,.168),(.022,.201,.163),
    (.042,.19,.146),(.067,.193,.15),(.12,.176,.141),(.15,.182,.145),(.173,.179,.14),
    (.235,.185,.146),(.31,.206,.15),(.38,.232,.157),(.416,.245,.164),(.46,.252,.166),
    (.51,.255,.162),(.55,.247,.143),(.583,.217,.117),(.607,.16,.098),(.64,.093,.083,.012)],fabric,n=64)
loft("trim",[(.621,.135,.099,.009),(.635,.112,.096,.011),(.647,.09,.087,.013)])
loft("trim",[(-.022,.214,.18),(-.011,.214,.18)],fabric)
for i in range(3):
    line("print",(.082+.012*i,-.180,.48),(.091+.012*i,-.178,.493+.006*i),.0035)
group("Pelvis")
loft("pants",[(-.15,.095,.082),(-.113,.171,.128),(-.076,.201,.155),(-.02,.2,.16),(.055,.174,.134)])
for side,label in [(-1,"L"),(1,"R")]:
    group("Arm"+label)
    loft("skin",[(-.394,.014,.018),(-.378,.051,.05),(-.35,.061,.063),(-.312,.064,.071),
         (-.26,.074,.085),(-.219,.081,.093,.005),(-.18,.084,.093),(-.12,.083,.089),(-.075,.079,.086)])
    loft("tee",[(-.155,.09,.098),(-.137,.093,.102),(-.115,.091,.101),(-.063,.104,.11),
         (-.015,.109,.119),(.026,.102,.109),(.055,.087,.093),(.078,.06,.069),(.088,.032,.04),(.092,.005,.006)])
    loft("trim",[(-.163,.09,.098),(-.14,.095,.104)])
    loft("stripe",[(-.151,.094,.102),(-.145,.096,.104)])
    group("Wrist"+label)
    loft("skin",[(.043,.014,.019),(.028,.046,.048),(0,.061,.061),(-.055,.071,.072),
        (-.099,.068,.07),(-.158,.057,.058),(-.225,.041,.046),(-.266,.036,.038),(-.293,.039,.037)])
    loft("trim",[(-.272,.04,.043),(-.232,.044,.048)])
    group("Thigh"+label)
    loft("pants",[(.087,.053,.064),(.038,.096,.119),(-.035,.112,.138),(-.102,.115,.137),
        (-.196,.108,.122,.009),(-.31,.089,.098,.009),(-.363,.087,.093),(-.383,.08,.085),
        (-.411,.086,.092),(-.45,.082,.084),(-.49,.066,.067),(-.513,.032,.036)])
    line("seam",(side*.111,-.035,-.083),(side*.09,-.03,-.31),.005)
    group("Calf"+label)
    loft("pants",[(.061,.046,.055),(.03,.076,.077),(-.018,.081,.085),(-.05,.077,.077),
        (-.077,.085,.088,-.007),(-.132,.083,.095,-.011),(-.199,.078,.09,-.012),
        (-.306,.062,.072),(-.325,.069,.076),(-.344,.062,.065),(-.372,.069,.075),(-.406,.053,.061)])
    loft("seam",[(-.417,.057,.064),(-.374,.062,.071)])
    group("Boot"+label)
    loft("sole",[(-.079,.066,.145,.064),(-.068,.071,.154,.064),(-.043,.072,.153,.064)])
    loft("boot",[(-.045,.071,.151,.064),(-.017,.069,.145,.062),(.004,.064,.129,.054),
         (.018,.063,.103,.033),(.049,.062,.078,.008),(.09,.065,.072)])
    for i in range(5):
        line("lace",(-.034,-.138+.015*i,.012+.011*i),(.034,-.132+.015*i,.018+.011*i),.003)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(root,"out","Mlody.blend"))
bpy.ops.export_scene.gltf(filepath=os.path.join(root,"godot","characters","mlody","mlody.glb"),export_format="GLB")
