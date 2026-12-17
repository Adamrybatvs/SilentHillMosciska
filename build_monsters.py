"""Blender 5.3: editable night creatures and a shared GLB library of articulated parts.
Coordinates below are metres in Godot (+Y up, -Z forward). The red UV axis
stores jaw travel. Blender displays the open jaw, Godot drives it per individual.
"""
import bpy
import random
from pathlib import Path
from math import sin, cos, exp, sqrt, tau, pi, atan2
from mathutils import Vector as V, Matrix, noise

ROOT = Path(__file__).resolve().parent
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random(7731)
rnd = rng.uniform
X,Y,Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
O = V((0,0,0))
swap = Matrix.Rotation(pi/2,4,'X')
parts = {}
mat = bpy.data.materials.new('Livor')
mat.use_nodes = True
nodes = mat.node_tree.nodes
paint = nodes.new('ShaderNodeVertexColor')
paint.layer_name = 'Tissue'
paint.location = (-500,150)
bsdf = nodes.get('Principled BSDF')
mat.node_tree.links.new(paint.outputs[0],bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value = .46

def clamp(x):
    return min(1,max(0,x))

def bell(x):
    return exp(-x*x)

def mix(a,b,t):
    return a.lerp(b,clamp(t))

skin=V((.34,.235,.174))
ivory=V((.53,.435,.254))
fat=V((.35,.265,.181))
muscle=V((.135,.028,.023))
bruise=V((.092,.043,.04))
black=V((.004,.002,.003))
shell=V((.026,.018,.016))
verts, colors, uv, faces = [],[],[],[]

def finish(name):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    attr=mesh.color_attributes.new(name='Tissue',type='FLOAT_COLOR',domain='POINT')
    attr.data.foreach_set('color',[x for c in colors for x in (*c,1)])
    layer=mesh.uv_layers.new(name='Motion')
    layer.data.foreach_set('uv',[x for loop in mesh.loops for x in uv[loop.vertex_index]])
    mesh.polygons.foreach_set('use_smooth',[True]*len(faces))
    mesh.materials.append(mat)
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    parts[name]=obj
    for data in (verts,colors,uv,faces):
        data.clear()

def ring(points,connect):
    start=len(verts)
    n=len(points)
    for i,(p,c,w,wet) in enumerate(points):
        verts.append((p.x,-p.z,p.y))
        colors.append(c)
        uv.append((w,wet))
        if connect:
            a=start+i
            b=start+(i+1)%n
            faces.append((a-n,b-n,b,a))

def tube(path,radii,c,n=9,w=0,wet=.25,flat=1,axis=None,groove=0):
    path=list(map(V,path))
    for j,(p,r) in enumerate(zip(path,radii)):
        tangent=(path[min(j+1,len(path)-1)]-path[max(0,j-1)]).normalized()
        if axis is None:
            axis=tangent.orthogonal().normalized()
        b=tangent.cross(axis).normalized()
        axis=b.cross(tangent)
        row=[]
        for i in range(n):
            a=tau*i/n
            k=cos(5*a+j*.24)
            point=p+(axis*cos(a)+b*flat*sin(a))*max(.00005,r)*(1+groove*k)
            color=c[j] if isinstance(c,list) else c
            weight=w[j] if isinstance(w,list) else w
            row.append((point,color*(1+groove*k*2),weight,wet))
        ring(row,j)

def bulb(p,r,c,w=0,wet=.25,n=12):
    angles=[pi*(j/8-.5) for j in range(9)]
    tube([p+Y*(r[1]*sin(a)) for a in angles],[r[0]*cos(a) for a in angles],c,n,w,wet,r[2]/r[0],X)

def strand(a,b,bend,width,c,w=0,wet=.4,n=5):
    ts=[i/7 for i in range(8)]
    tube([a.lerp(b,t)+bend*(4*t*(1-t)) for t in ts],
         [width*(1-t*.98) for t in ts],c,n,w,wet)

def portrait(name,kind):
    # A continuous sculpt from the crown down into the folded lip and throat.
    # Three skull profiles plus a narrower, bruised variant for alternate segments.
    width=[.103,.094,.111,.095][kind]
    mouth=[.044,.034,.05,.039][kind]
    drop=[.052,.079,.059,.055][kind]
    top=-.028
    chin=top-2*drop-.036
    def weight(x,y):
        return clamp((top-y-.09*x)/(2*drop))
    for j in range(129):
        h=(j+.03)/128.06
        y=chin+(.147-chin)*h
        row=[]
        for i in range(164):
            a=-tau*i/164
            f=clamp((cos(a)-.15)*1.5)
            r=sqrt(1-(2*h-1)**2)
            x=width*sin(a)*r*(.8+.2*clamp((y+.075)*11))
            u=abs(x)
            z=-cos(a)*r*.121-.006
            socket=bell((u-.037)/.026)*bell((y-.033+.07*x)/.019)
            rim=bell((u-.037)/.029)*bell((y-.055-.08*u)/.009)
            bag=bell((u-.038)/.021)*bell((y-.016-.09*u)/.003)
            cheek=bell((u-.063)/.022)*bell((y-.001)/.017)
            hollow=bell((u-.061)/.016)*bell((y+.043)/.035)
            nose=bell(x/.011)*bell((y-.01)/.034)+.67*bell(x/.016)*bell((y+.006)/.011)
            nostril=bell((u-.01)/.004)*bell((y+.012)/.003)
            fold=bell((u-.016+.47*y+.18*x)/.003)*bell((y+.028)/.028)
            rr=sqrt((x/mouth)**2+((y-top+drop+.09*x)/drop)**2)
            lip=bell((rr-1)/.102)
            throat=clamp((.98-rr)*5)
            wrinkle=bell((y-.076-.003*sin(x*78)-.9*x*x)/.002)+bell((y-.086-.002*cos(x*88)-x*x)/.0019)
            z+=f*(.024*socket-.012*rim+.003*bag-.013*cheek+.013*hollow-.021*nose+.008*nostril+.004*fold+.0016*wrinkle)
            z+=f*clamp((1.57-rr)*2.1)*(-.121+x*x*3.1-.008*lip+.064*throat-z)
            p=V((x,y,z))
            marbling=noise.noise(p*36)
            grain=noise.noise(p*231)
            z+=grain*.00072
            stain=bell((u-.037+.004*sin(y*123+kind)+x*.086)/.005)*bell((y+.002)/.049)
            c=mix(skin*(.98-.064*kind),bruise,.25+.43*marbling+.22*grain)
            c=mix(c,bruise,f*(hollow*.84+fold*.75+bag*.69+wrinkle*.4+1.6*stain))
            c=mix(c,black,f*(socket*1.7+nostril*1.3))
            c=mix(c,muscle*.53,f*clamp((1.28-rr)*5))
            c=mix(c,black*.17,f*clamp(throat*1.8))
            row.append((V((x,y,z)),c,weight(x,y),f*lip))
        ring(row,j)
    for s in (-1,1):
        p=V((s*.037,.033-.002*s,-.102))
        bulb(p,(.017,.012,.014),bruise,wet=.89)
        bulb(p-Z*.008,(.014,.008,.010),ivory*.73,wet=.97,n=18)
        bulb(p-Z*.017-X*s*.001,(.008,.008,.003),shell,wet=1)
        bulb(p-Z*.0195,(.005,.006,.001),black,wet=1)
        bulb(p+V((-.003,.003,-.0205)),(.0012,.0012,.0007),ivory,wet=1,n=7)
        for lid in (-1,1):
            line=[p+V((.017*cos(t*pi/10),lid*.008*sin(t*pi/10),-.005-.009*sin(t*pi/10))) for t in range(11)]
            tube(line,[.0026]*11,bruise,7,wet=.9)
        ear=V((width*s,.003,.003))
        bulb(ear,(.016,.031,.013),skin*.5)
        bulb(ear-Z*.009,(.01,.021,.006),bruise)
        for k in range(-5,6):
            if kind==3 and k in [-3,2,4]:
                continue
            x=k*mouth*.158
            y=top-drop-.09*x+s*drop*sqrt(1-(x/mouth)**2)
            base=V((x,y,-.122+3*x*x))
            tip=base+V((-x*.071+rnd(-.001,.001),-s*rnd(.011,.022),.002))
            enamel=ivory*rnd(.48,.91)
            root_w=weight(x,y)
            tip_w=root_w+s*.76*abs(tip.y-y)/(2*drop)
            tube([base+Y*s*.005,base,base.lerp(tip,.7),tip],[.002,.0038,.0031,.00045 if kind==0 else .002],
                 [bruise,enamel*.52,enamel,enamel*.81],8,[root_w,root_w,.3*root_w+.7*tip_w,tip_w],.64,.74,X)
        for k in range(4):
            x=s*mouth*rnd(.59,.87)
            span=drop*sqrt(1-(x/mouth)**2)
            path=[V((x+.001*sin(t*.4),top-drop-.09*x+span*(1-t/4),-.117+.003*sin(t*pi/8))) for t in range(9)]
            tube(path,[.00052+.001*abs(1-t/4)**5 for t in range(9)],fat*.62,5,[weight(x,v.y) for v in path],1)
    for k in range([144,87,61,163][kind]):
        a=rnd(.86,tau-.86)
        length=rnd(.08,.31)
        path=[]
        for j in range(11):
            t=j/10
            arc=min(1,t*1.8)*1.53
            radial=sin(arc)*(.99+.085*t+.018*sin(13*t+a))
            path.append(V((width*sin(a)*radial,.146*cos(arc)-length*max(0,t-.54)*2,-.009-.123*cos(a)*radial-.04*t*t)))
        tube(path,[rnd(.0006,.00165)*(1-j*.092) for j in range(11)],shell*rnd(.32,1.3),3,wet=.56)
    finish(name)

for idx,title in enumerate(['Widow','Heron','Choir','Mourner']):
    portrait(title,idx)

def longbone(name,profile,color):
    tube([Y*t for t,r in profile],[r for t,r in profile],color,20,axis=X,groove=.055)
    for i in range(9):
        a=tau*i/9
        path=[Y*t+(X*cos(a+t*.3)+Z*sin(a+t*.3))*r*.977 for t,r in profile]
        tube(path,[.005]*len(path),bruise if i%2 else skin,5)
    finish(name)

longbone('Humerus',[(-.11,.002),(-.05,.081),(.06,.109),(.26,.094),(.49,.076),(.76,.054),(.91,.068),(1,.076),(1.1,.005)],skin*.81)
longbone('Radius',[(-.1,.001),(0,.078),(.17,.082),(.37,.067),(.63,.044),(.9,.037),(1,.044),(1.06,.007)],skin*.74)
longbone('Gullet',[(-.2,.03),(0,.13),(.23,.115),(.48,.092),(.71,.095),(.97,.108),(1.11,.01)],bruise*1.65)
longbone('Disc',[(-.1,.03),(0,.15),(.26,.152),(.43,.119),(.53,.152),(.68,.122),(.89,.16),(1.06,.09)],muscle)
for s,label in [(-1,'Left'),(1,'Right')]:
    tube([Z*z for z in [.07,.028,-.048,-.118,-.143]],[.036,.064,.094,.084,.013],skin,18,flat=.52,axis=X)
    for k in range(-2,3):
        length=[.12,.185,.217,.198,.155][k+2]
        path=[V((s*(.035*k+t*k*.023),.012*sin(t*pi)-.051*t**4,-.085-length*t)) for t in (0,.23,.39,.61,.8,.93,1)]
        tube(path,[.022,.017,.02,.014,.016,.013,.008], [skin,skin,bruise*2,skin,bruise*2,skin,bruise],10)
        tube([path[-2]+Y*.01,path[-1]+Y*.012,path[-1]-Z*.023-Y*.008],[.009,.008,.001],ivory*.53,7,flat=.45,axis=X)
        strand(path[1],Z*.025+Y*.031,Y*.022,.006,fat)
    finish(label+'Palm')

# Lobed thorax and paired ribs, with a chain of vertebral processes.
ts=[j/32 for j in range(33)]
tube([Z*(t-.5)*.81 for t in ts],[.22*sin(t*pi)**.48*(1+.07*sin(t*34)) for t in ts],bruise*1.5,26,axis=X,flat=.91,groove=.041)
for i in range(8):
    z=(i-3.5)*.082
    size=.221-.063*(z/.3)**2
    bulb(V((0,size*.9,z)),(.045,.047,.051),fat*.68)
    strand(V((0,size,z)),V((0,size+.073,z+.034)),Z*.017,.025,ivory*.66)
    for s in (-1,1):
        path=[V((s*size*sin(t*2.52),size*.87*cos(t*2.52),z-.066*sin(t*3))) for t in [j/12 for j in range(13)]]
        tube(path,[.024+.009*sin(j*.39) for j in range(13)],fat*.72,9)
        tube([p+Z*.031 for p in path],[.011]*13,muscle,6)
finish('Ribs')

bulb(O,(.168,.116,.196),shell,n=26)
for s in (-1,1):
    for i in range(4):
        p=V((s*.115,0,(i-1.6)*.07))
        bulb(p,(.068,.068,.048),bruise*.53)
        strand(p+Y*.032,p+V((s*.09,.046,-.093)),Y*.028,.014,shell)
finish('Carapace')
ts=[j/44 for j in range(45)]
tube([Z*(t-.5)*.66+Y*.04*sin(pi*t) for t in ts],
     [.265*sin(pi*t)**.54*(1+.035*cos(t*53)) for t in ts],
     [mix(shell,bruise*.9,.4+.4*sin(t*53)) for t in ts],48,flat=.78,axis=X,groove=.04)
for i in range(246):
    t=rnd(.08,.94)
    a=rnd(-.3,pi+.3)
    v=V((cos(a),.78*sin(a),0))
    p=Z*(t-.5)*.66+Y*.04*sin(pi*t)+v*.248*sin(pi*t)**.54
    strand(p,p+v*rnd(.028,.081)+Z*.048,v*.019,rnd(.001,.0035),shell*2,n=3)
finish('Sac')
for name,length,r in [('Femur',.42,.033),('Tibia',.6,.024)]:
    path=[X*t*length+Y*.016*sin(pi*t) for t in ts]
    rad=[r*(1-.63*t+.25*bell((t-.05)/.07)+.055*cos(t*51)) for t in ts]
    tube(path,rad,[mix(shell,bruise,.86*bell((t-.1)/.05)+.37*bell((t-.83)/.057)) for t in ts],12,groove=.055)
    bulb(O,(r*1.22,r*1.14,r*1.21),shell)
    for i in range(22):
        j=rng.randrange(2,42)
        a=rnd(0,tau)
        v=Y*cos(a)+Z*sin(a)
        p=path[j]+v*rad[j]*.93
        strand(p,p+X*.032+v*rnd(.015,.05),v*.006,.0024,shell,n=3)
    finish(name)

# The wing quills grow out of exposed metacarpals.
bulb(V((0,1.77,.04)),(.344,.424,.674),fat*.65,n=32)
for s in (-1,1):
    wrist=V((s*.18,.1,0))
    elbow=V((s*.46,.85,.32))
    tube([wrist-Y*.066,wrist,wrist.lerp(elbow,.44),elbow,elbow+Y*.09,V((s*.229,1.4,.046)),V((s*.15,1.75,0))],
         [.025,.049,.034,.079,.061,.071,.139],bruise,18,groove=.075)
    for i in range(28):
        t=i/28
        p=wrist.lerp(elbow,t)
        bulb(p,(.046-.009*sin(pi*t),.013,.044-.009*sin(pi*t)),bruise*rnd(.84,1.45),n=8)
    for k in range(-2,3):
        tip=wrist+V((k*.079,-.09,-.36+.041*abs(k)))
        tube([wrist,wrist+V((k*.04,-.05,-.094)),tip+Z*.06,tip,tip-Y*.093],[.032,.024,.021,.014,.001],skin*.65,9)
    for i in range(135):
        a=rnd(0,pi)
        t=rnd(-.87,.94)
        p=V((s*.327*sin(a)*sqrt(1-t*t),1.77+.406*t,.651*cos(a)*sqrt(1-t*t)))
        strand(p,p-Y*rnd(.13,.31)+Z*.174,X*s*.038,.042,fat*rnd(.49,.97),n=6)
finish('Roost')
for s,label in [(-1,'Left'),(1,'Right')]:
    joint=V((s*.58,.33,.13))
    tip=V((s*.82,-.57,-.13))
    tube([O,joint*.49,joint,joint.lerp(tip,.5),tip],[.165,.094,.068,.065,.028],skin*.62,18,groove=.09)
    for j in range(38):
        t=j/37
        p=joint.lerp(tip,t)
        v=V((s*(.14+t*1.09),-.92-t*.76+.16*sin(j*7.3),.17-t*.93))
        strand(p,v,Y*.13,.043,shell*rnd(.45,1.5),n=7)
        strand(p,p.lerp(v,rnd(.34,.61)),Z*.046,.054,fat*rnd(.48,.86),n=7)
        for k in range(6):
            root=p.lerp(v,.52+.061*k)+Y*.084
            strand(root,root+V((s*.062,-.25,-.086)),Z*.025,.012,shell,n=3)
    for j in range(5):
        end=tip+V((s*(.16+j*.12),-.98+.31*cos(j*1.3),-.38))
        tube([tip,tip.lerp(end,.39)+X*.054,tip.lerp(end,.76),end,end+V((-s*.05,-.24,.095))],[.028,.019,.021,.011,.0001],bruise,10)
    finish(label+'Wing')
# Straight bind pose. Godot bends this mesh along the animated cervical curve.
ts=[j/72 for j in range(73)]
tube([Y*t for t in ts],[.082+.106*(1-t)**5+.006*sin(91*t) for t in ts],
     [mix(skin,bruise,.52+.32*sin(91*t)) for t in ts],24,axis=X,groove=.074)
finish('Cervical')

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(ROOT/'godot/characters/nocturne.glb'),export_format='GLB',use_selection=True,
    export_vertex_color='ACTIVE',export_texcoords=True,export_yup=True)

# Assemble linked copies for the editable .blend. The GLB above only needs one
# copy of each mesh, at its joint origin, regardless of the number of instances.
for obj in parts.values():
    bpy.context.collection.objects.unlink(obj)

def group(name):
    global collection
    collection=bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)

def place(name,p,rotation=None,scale=(1,1,1)):
    obj=parts[name].copy()
    collection.objects.link(obj)
    R=rotation if rotation is not None else Matrix.Identity(4)
    obj.matrix_world=swap @ Matrix.Translation(p) @ R @ Matrix.Diagonal((*scale,1)) @ swap.inverted()
    return obj

def rot(a,axis):
    return Matrix.Rotation(a,4,axis)

def span(name,p,q):
    d=q-p
    return place(name,p,Y.rotation_difference(d.normalized()).to_matrix().to_4x4(),(1,d.length,1))

group('01 - The Widow')
base=V((-2,0,-1))
place('Carapace',base+V((0,.2,-.02)))
place('Sac',base+V((0,.26,.38)))
span('Gullet',base+V((0,.22,-.17)),base+V((0,.22,-.3)))
place('Widow',base+V((0,.22,-.3)),rot(.37,'Z'))
for s in (-1,1):
    for j,a in enumerate((62,24,-14,-52)):
        hip=base+V((.1*s,.2,-.11+.065*j))
        yaw=a*pi/180
        pivot=rot(yaw if s>0 else pi-yaw,'Y')
        thigh=pivot@rot(.81,'Z')
        place('Femur',hip,thigh)
        place('Tibia',hip+thigh@(X*.42),pivot@rot(-.998,'Z'))

group('02 - The Chorus')
for j in range(10):
    p=V((.28*sin(j*.7),.39,j*.66-2.6))
    place('Ribs',p)
    if j:
        span('Disc',prev,p)
    prev=p
    for s,label in [(-1,'Left'),(1,'Right')]:
        elbow=p+V((s*.57,.17,.25))
        wrist=p+V((s*.72,-.335,-.14))
        span('Humerus',p+V((s*.176,0,-.13)),elbow)
        span('Radius',elbow,wrist)
        place(label+'Palm',wrist)
    sign=(-1)**j
    head=p+(V((0,.32,sign*-.35)) if j in (0,9) else V((sign*.235,.29,0)))
    span('Gullet',p,head)
    place('Choir' if j%3==0 else 'Mourner',head,rot(-sign*.54,'Y')@rot(sign*.74,'Z'),(1.46,1.66,1.46))

group('03 - The Heron')
base=X*3.25
place('Roost',base)
for s,label in [(-1,'Left'),(1,'Right')]:
    place(label+'Wing',base+V((s*.28,1.95,-.27)),rot(s*.54,'Z'))
p=base+V((0,1.96,-.46))
q=base+V((.19,3.2,-1.23))
span('Cervical',p,q)
place('Heron',q,rot(-.41,'Z'),(1.93,2.08,1.96))
for original in parts.values():
    bpy.data.objects.remove(original,do_unlink=True)
for area in bpy.context.screen.areas:
    if area.type=='VIEW_3D':
        view=area.spaces.active
        view.shading.type='SOLID'
        view.shading.color_type='VERTEX'
        view.shading.show_cavity=True
        view.region_3d.view_distance=9
        view.region_3d.view_location=(.35,0,1)
        view.region_3d.view_rotation=V((-.38,1,-.38)).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'Nocturne.blend'),compress=True)
