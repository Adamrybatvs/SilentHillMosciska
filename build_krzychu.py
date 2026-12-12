"""Build the jointed Krzychu character. Run Blender -b --factory-startup -P build_krzychu.py."""
import bpy, math, os, random
from math import sin,cos,pi,exp
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
random.seed(17)
def node(name,loc,parent=None):
    ob=bpy.data.objects.new(name,None)
    scene.collection.objects.link(ob)
    ob.parent=parent
    ob.location=loc
    return ob
base=node("KrzychuModel",(0,0,0))
KNEE=-.45                     # knee pivot below the hip pivot
body=node("Chest",(0,0,.94),base)
head=node("Head",(0,-.021,.605),body)
mats={}
def mat(name,c):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*c,1)
    m.roughness=.83
    shader=m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*c,1)
    shader.inputs["Roughness"].default_value=.79
    mats[name]=m
for n,c in dict(Skin=(.43,.197,.126),Face=(.47,.24,.14),Flannel=(.32,.016,.018),
    Bias=(.26,.012,.013),Navy=(.012,.016,.034),Denim=(.013,.024,.054),Seam=(.055,.052,.045),
    Leather=(.18,.065,.022),Sole=(.04,.022,.013),Laces=(.37,.19,.075),Horn=(.047,.022,.012),
    Hair=(.047,.022,.014),Chestnut=(.093,.045,.023),Honey=(.165,.086,.041)).items(): mat(n,c)
# Assemble a single multi-material mesh at each articulated pivot.
groups={}
def surface(parent,material,verts,faces,uv=None):
    vs,fs,ms,uvs=groups.setdefault(parent,([],[],[],[]))
    n=len(vs)
    vs.extend(verts)
    fs.extend([tuple(i+n for i in f) for f in faces])
    ms.extend([material]*len(faces))
    uvs.extend(uv if uv else [(v[0],v[2]) for v in verts])
def loft(parent,material,profile,n=24,warp=None):
    vs=[]; fs=[];uv=[]
    for j,(z,x,y,w,d) in enumerate(profile):
        for i in range(n+1):
            t=(2*i/n-1)*pi
            v=Vector((x+w*sin(t),y-d*cos(t),z))
            if warp: v=warp(v,t,j)
            vs.append(v)
            uv.append((t*(.072 if parent not in (body,head) else .19),v.z))
            a=j*(n+1)+i
            if i and j: fs.append((a-n-2,a-n-1,a,a-1))
    fs.extend([tuple(range(n-1,-1,-1)),tuple(range(len(vs)-n-1,len(vs)-1))])
    surface(parent,material,vs,fs,uv)
def oval(p,m,c,r,n=16):
    loft(p,m,[(c[2]+r[2]*sin(a),c[0],c[1],r[0]*cos(a),r[1]*cos(a)) for a in [(i/10-.5)*3.10 for i in range(11)]],n)
def cord(p,m,pts,radii,n=8):
    pts=list(map(Vector,pts));vs=[];fs=[]
    u=Vector((0,1,0))
    for j,v in enumerate(pts):
        tangent=(pts[min(j+1,len(pts)-1)]-pts[max(j-1,0)]).normalized()
        if abs(tangent.dot(u))>.97: u=Vector((1,0,0))
        b=tangent.cross(u).normalized()
        u=b.cross(tangent)
        for k in range(n):
            a=2*pi*k/n
            vs.append(v+radii[j]*(u*cos(a)+b*sin(a)))
            if j:
                i=(j-1)*n+k; l=(j-1)*n+(k+1)%n
                fs.append((i,l,l+n,i+n))
    fs.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
    surface(p,m,vs,fs)
def patch(p,m,pts):
    surface(p,m,pts,[(0,i,i+1) for i in range(1,len(pts)-1)])
# Tailored silhouette and small folds around the belt and armpits.
def wrinkle(v,t,j):
    v.y+=.004*sin(t*11+j*.48)+.003*cos(t*17+j*.21)
    v.z+=.007*cos(t*5+j*.4)
    if j<2:v.z+=.027*sin(t)**2
    return v
loft(body,"Flannel",[(z,0,y,w,d) for z,y,w,d in [
    (-.115,0,.209,.159),(-.097,0,.207,.16),(-.05,0,.202,.152),(.022,0,.195,.143),
    (.069,-.006,.178,.13),(.092,-.005,.17,.128),(.127,-.008,.175,.13),(.21,-.006,.174,.133),
    (.285,0,.185,.135),(.36,0,.201,.138),(.435,.004,.215,.126),(.492,0,.229,.107),
    (.53,0,.197,.098),(.567,0,.109,.084),(.582,0,.07,.07)]],48,wrinkle)
loft(body,"Skin",[(.525,0,-.004,.078,.073),(.565,0,-.01,.066,.062),(.618,0,-.012,.052,.054),(.69,0,-.011,.058,.062)])
loft(body,"Navy",[(.515,0,0,.091,.115),(.544,0,0,.084,.112),(.569,0,-.007,.071,.091),(.573,0,-.007,.071,.09)])
patch(body,"Navy",[(-.071,-.116,.545),(0,-.153,.402),(.071,-.116,.545),(0,-.119,.533)])
for i in range(7):
    z=-.072+i*.075
    y=[-.164,-.154,-.148,-.15,-.15,-.148,-.149][i]
    oval(body,"Horn",(0,y,z),(.008,.004,.008),10)
cord(body,"Flannel",[(0,-.16,-.11),(0,-.15,.015),(0,-.144,.20),(0,-.144,.38),(0,-.15,.406)],[.007]*5)
for s in [-1,1]:
    patch(body,"Bias",[(s*.001,-.156,.405),(s*.116,-.127,.473),(s*.09,-.077,.593),(s*.06,-.113,.56)])
    patch(body,"Bias",[(s*.09,-.077,.593),(s*.116,-.127,.473),(s*.148,-.078,.518),(s*.089,.048,.593)])
    def pocket(x,z,dy=0):
        return (s*x,-.151+.34*(x-.043)+dy,z)
    patch(body,"Bias",[pocket(x,z) for x,z in [(.041,.35),(.041,.24),(.098,.215),(.151,.24),(.151,.35)]])
    patch(body,"Bias",[pocket(x,z,-.006) for x,z in [(.038,.36),(.04,.33),(.095,.307),(.152,.33),(.154,.36)]])
    oval(body,"Horn",pocket(.096,.329,-.009),(.007,.005,.007),10)
    arm=node("Arm"+("R" if s<0 else "L"),(s*.205,0,.461),body)
    wrist=node("Elbow"+("R" if s<0 else "L"),(s*.054,.008,-.304),arm)
    loft(arm,"Flannel",[(z,s*x,y,w,d) for z,x,y,w,d in [
        (-.35,.052,.008,.053,.054),(-.306,.054,.008,.068,.071),(-.271,.052,.005,.069,.069),
        (-.24,.046,.006,.064,.067),(-.205,.044,.008,.07,.074),(-.08,.026,0,.073,.082),
        (0,.005,0,.073,.087),(.048,-.008,0,.055,.064),(.067,-.018,0,.024,.033)]])
    loft(wrist,"Flannel",[(z,0,0,w,w*1.1) for z,w in [(-.288,.042),(-.237,.046),(-.226,.06),(-.205,.052),(-.18,.059),(-.14,.055),(-.085,.067),(-.042,.061),(-.015,.067),(.025,.058)]])
    loft(wrist,"Bias",[(-.299,0,0,.045,.049),(-.25,0,0,.048,.055)])
    oval(wrist,"Skin",(0,-.002,-.34),(.029,.044,.065))
    for k in range(4):
        y=(k-1.5)*.019
        cord(wrist,"Skin",[(0,y,-.365),(-s*.003,y,-.409),(-s*.017,y-.005,-.438+.009*abs(k-1))],[.012,.010,.007])
    cord(wrist,"Skin",[(0,-.025,-.327),(-s*.018,-.049,-.353),(-s*.03,-.051,-.38)],[.018,.015,.01])
    # thigh on the hip pivot, shin and boot on a knee pivot so he can walk (krzychu.gd)
    leg=node("Leg"+str(s),(.084*s,0,.91),base)
    knee=node("Knee"+str(s),(0,0,KNEE),leg)
    denim=[(z,s*x,y,w,d) for z,x,y,w,d in [
        (-.849,.064,.003,.075,.081),(-.812,.061,.003,.082,.086),(-.788,.058,.004,.073,.079),
        (-.76,.057,.006,.081,.087),(-.64,.049,.012,.075,.085),(-.54,.046,.01,.078,.09),
        (-.482,.037,-.01,.077,.081),(-.452,.035,-.005,.071,.085),(-.417,.031,-.009,.081,.094),
        (-.39,.03,-.013,.078,.087),(-.29,.02,0,.084,.093),(-.17,.012,0,.086,.111),
        (-.09,0,0,.084,.102),(.04,0,0,.083,.101)]]
    # the two pieces overlap at the knee; each one's end ring is pulled in so it hides inside the other
    tuck=lambda r:(r[0],r[1],r[2],r[3]*.93,r[4]*.93)
    thigh=[p for p in denim if p[0]>=-.482]; shin=[(z-KNEE,x,y,w,d) for z,x,y,w,d in denim if z<=-.417]
    loft(leg,"Denim",[tuck(thigh[0])]+thigh[1:])
    loft(knee,"Denim",shin[:-1]+[tuck(shin[-1])])
    x=s*.066; k0=-KNEE
    loft(knee,"Sole",[(-.91+k0,x,-.055,.066,.148),(-.881+k0,x,-.055,.069,.15)])
    loft(knee,"Leather",[(z+k0,x,y,w,d) for z,x,y,w,d in [(-.882,x,-.055,.068,.15),(-.855,x,-.058,.067,.145),(-.833,x,-.049,.064,.136),(-.816,x,-.008,.061,.094),(-.757,x,0,.055,.066)]])
    for k in range(4):
        y=-.14+k*.014; z=-.824+k*.006+k0
        cord(knee,"Laces",[(x-.029,y,z),(x,y,z+.006),(x+.029,y,z)],[.0024]*3)
# Fit the face to the first-frame portrait. Coordinates run from chin to crown.
profile=[(-.008,.029,-.05,.029),(.006,.041,-.044,.047),(.028,.057,-.026,.067),(.06,.069,-.012,.084),
         (.095,.076,-.006,.094),(.132,.078,0,.098),(.168,.077,.004,.1),(.191,.067,.009,.088),(.211,.046,.01,.061),(.219,.015,.01,.027)]
def dims(z):
    for (a,*lo),(b,*hi) in zip(profile,profile[1:]):
        if z<=b+.00001:return [l+(h-l)*(z-a)/(b-a) for l,h in zip(lo,hi)]
def face(v,t,j):
    x,y,z=v
    def bump(xc,zc,w,h):return exp(-((abs(x)-xc)/w)**2-((z-zc)/h)**2)
    if cos(t)>0:
        v.y+=cos(t)*(.009*bump(.031,.119,.019,.012)-.01*bump(.03,.136,.021,.011)
          -.023*bump(0,.084,.012,.015)-.013*bump(0,.104,.01,.03)
          -.008*bump(.04,.091,.025,.018)-.005*bump(0,.047,.03,.012))
    return v
def skull(z):
    w,y,d=dims(z)
    return (z,0,y,w*1.065,d)
loft(head,"Face",[skull(-.008+i*.227/56) for i in range(57)],72,face)
for s in [-1,1]:
    oval(head,"Skin",(s*.081,0,.091),(.015,.021,.03))
    oval(head,"Hair",(s*.063,.044,.09),(.042,.069,.108))
oval(head,"Hair",(0,.054,.122),(.089,.078,.105))
oval(head,"Hair",(0,.008,.184),(.083,.103,.051))
for s in [-1,1]:
    for k in range(32):
        f=k/31; r=random.uniform(-.007,.007)
        m=random.choices(["Hair","Chestnut","Honey"],[6,5,1])[0]
        cord(head,m,[(-.012,-.079+.092*f,.199+r),(.018*s,-.079+.096*f,.209+r*.44-.012*f),(.038*s,-.067+.102*f,.202+r*.52-.014*f),
            (.073*s,-.047+.12*f,.177+r),(.088*s,-.012+.095*f,.112+r),
            (.087*s,.033+.063*f,.059+r),((.087+r)*s,.065+.031*f,.024+r),(.105*s,.071+.04*f,.026+r)],
            [.01,.016,.017,.015,.012,.014,.008,.001])
    for k in range(10):
        f=k/10
        cord(head,"Chestnut" if k%3 else "Hair",[(-.011,-.078,.202),(.005*s,-.09,.201-.019*f),(.029*s,-.085,.196-.022*f),(.055*s,-.073,.185-.029*f),(.078*s,-.048,.149-.028*f)],[.008,.009,.009,.008,.001])
for parent,(vs,fs,ms,uvs) in groups.items():
    me=bpy.data.meshes.new(parent.name+"Geometry")
    me.from_pydata(vs,[],fs)
    names=list(dict.fromkeys(ms))
    for name in names:me.materials.append(mats[name])
    uv=me.uv_layers.new()
    for poly,m in zip(me.polygons,ms):
        poly.material_index=names.index(m)
        poly.use_smooth=True
        for li in poly.loop_indices:
            i=me.loops[li].vertex_index
            x,y,z=vs[i]
            if m=="Face":
                uv.data[li].uv=((109+747*x+43*(.10-z))/200,1-(221-855*z+46*x)/250)
            else: uv.data[li].uv=uvs[i]
    ob=bpy.data.objects.new(me.name,me)
    scene.collection.objects.link(ob)
    ob.parent=parent
for m in mats.values():m.use_backface_culling=False
bpy.ops.export_scene.gltf(filepath=os.path.abspath('godot/characters/krzychu/krzychu.glb'),export_format='GLB',export_yup=True)

