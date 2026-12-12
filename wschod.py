"""East street, May 2025. Coordinates before the street deformation, metres."""
before=set(scene.objects)
east=coll("Wschód | nr 14 i zagroda")
er=random.Random(144)
clay=noisy('Brązowa dachówka',(.125,.074,.054),(.29,.176,.124),6,bump=.18)
plaster=noisy('Stary tynk',(.19,.168,.126),(.42,.397,.316),2.3,bump=.34)
steel=M['metal']
dark=M['dark_trim']
front=-1.38
# Joined houses with a step at the roof junction.
for a,b,h,m,roof in [(38,50.5,3.8,plaster,M['roof']),(50.5,66,3.35,M['render_beige'],clay)]:
    tag='Dom '+str(a)
    gable_body(tag,a,b,front,front+8,h,h+4,m)
    gable_roof(tag+' | połacie',a,b,front,front+8,h,h+4,roof,ov=.34,
               gov_lo=.22 if a==38 else 0,gov_hi=.22 if b==66 else .08)
    stonework(tag+' | fundament',[(a-.02,b+.02,front-.035,front+8.03,0,.39)],M['stone'])
    plumbing(tag+' | rynny',[(.076,[(a-.08,front-.38,h-.34),(b+.07,front-.38,h-.34)])]+[
        (.057,[(x,front-.38,h-.34),(x,front-.38,h-.54),(x,front-.09,h-.8),(x,front-.09,.26),(x,front-.25,.12)])
        for x in (a+.12,b-.12)],steel if a==38 else dark)
    x=a+7.35
    stonework(tag+' | komin',[(x-.36,x+.36,2.24,2.98,h+3.46,h+4.66),(x-.41,x+.41,2.2,3.02,h+4.66,h+4.74,1)],[M['brick_dark'],dark])
    casements(tag+' | poddasze',[(2.62,4.35,.95,1.36,'lace')],a if a==38 else b,-1 if a==38 else 1,'x')
casements('14 | okna',[(41.1,1.23,1.69,1.42,'lace'),(45.25,1.18,1.46,1.52,''),(48.56,1.16,1.7,1.58,'blind')],front,-1)
casements('Sąsiedzi | okna',[(x,1.04,w,1.42,sty) for x,w,sty in [(51.45,1.16,''),(54,1.52,'blind'),(59.3,1.65,''),(63.53,1.86,'lace')]],front,-1)
stonework('Kasety rolet',[(x-.91,x+.91,front-.19,front,z,z+.147) for x,z in [(48.56,2.74),(54,2.46)]],dark)
stonework('Numer domu',[(38.31,38.56,front-.039,front,2.85,3.03)],blue)
inscription('14',38.435,front-.043,2.94,.152)
bpy.data.objects['14'].rotation_euler.z=0
for x,z,mat in [(39.11,3,M['pvc']),(39.91,3.02,M['frame_grey']),(53.1,2.35,M['frame_grey']),(61.4,2.42,dark)]:
    bm=bmesh.new()
    dish(bm,x,front,z,.366,.15 if x<40 else -.53)
    finish('Czasza '+str(x),bm,mat,east)
    wire('Przewód antenowy',sag((x,front-.4,z-.15),(x+.31,front-.07,1.07),.13))
wire('Kabel na elewacji',sag((40.24,front-.066,1.1),(44.5,front-.07,1.17),.25))
plumbing('Przyłącze',[(.03,[(x,front-.09,0),(x,front-.09,.92),(x,front,.92)]) for x in (49.51,49.94)]+
         [(.039,[(48.9,2.62,7.79),(48.9,2.62,9.6)]),(.044,[(72,PY,8.35),(70.1,PY,.04)])],steel)
plumbing('Podpora słupa',[(.115,[(72,PY,8.67),(70.1,PY,.04)])],M['pole'])
wire('Zasilanie domu',sag((48.9,2.62,9.52),(72,PY,8.35),1.08))
# Raised corrugations and overlapping courses.
bm=bmesh.new()
for j in range(84):
    x=37.81+j*.153
    cylinder(bm,(x,front-.34,3.51),(x,2.62,7.85),.038,7)
for j in range(1,5):
    y=front-.34+.87*j
    cylinder(bm,(37.8,y,3.52+.87*j),(50.58,y,3.52+.87*j),.025,7)
finish('14 | fale i zakłady',bm,M['roof'],east)
bm=bmesh.new()
for j in range(18):
    y=front-.34+j*.242
    z=3.12+j*.242
    prism(bm,[(y,z),(y,z+.045),(y+.252,z+.253),(y+.252,z+.22)],'x',50.5,66.22)
    for k in range(68):
        x=50.55+k*.231
        cylinder(bm,(x,y,z+.04),(x,y+.252,z+.263),.044,7,r1=.031)
cylinder(bm,(50.5,2.62,7.44),(66.24,2.62,7.44),.111)
for x in (58.87,63.26):
    for w,h,lift,mi in [(.53,.48,.246,1),(.48,.43,.27,2),(.42,.38,.29,3)]:
        prism(bm,[(.45+t,5.18+t+u) for t,u in [(-h,.08),(h,.08),(h,lift),(-h,lift)]],'x',x-w,x+w,mi)
finish('Dachówka i dwa okna połaciowe',bm,[clay,dark,steel,simple('Szyba połaci',(.2,.305,.38),.17)],east)
stonework('Końce krokwi',[(x,x+.095,front-.31,front,2.94,3.1) for x in [50.81+i*.69 for i in range(22)]],M['frame_brown'])
for i,(p,q) in enumerate([((38,-5.78),(66,-5.78)),((38,-5.78),(38,front)),((66,-5.78),(66,front)),((50.5,-5.78),(50.5,front))]):
    chainlink('Siatka 14 '+str(i),p,q,1.08,2.33,M['chainlink_green'],False)
parts=[]
for i in range(12):
    a=38+i*28/12
    b=a+28/12
    for x in (a+.045,b-.045): parts.append((x-.013,x+.013,-5.82,-5.79,.11,1.11))
    for h in (.12,1.068): parts.append((a+.04,b-.04,-5.82,-5.79,h,h+.025))
stonework('Rdzawe ramki przęseł',parts,rust)
stonework('Wjazdy z płyt',[(x,x+.56,-5.94,9,-.08,.025) for x in (35.61,37.14,66.46,68.04)],M['cobbles'])
stonework('Garaż przy słupie',[(69.15,74,-1,5,0,2.67),(69,74.15,-1.15,5.1,2.67,2.78,1),(69.07,69.16,.19,3.6,.02,2.25,2)],[plaster,clay,M['frame_brown']])
# Gable facing the yard, small tiled entry porch.
stonework('Pola szczytu',[(32,32.025,-26.23,-25.17,z,z+1.01) for z in (.54,1.97,3.4)],rust)
casements('Okno szczytu',[(-25.7,4.57,.89,1.54,'lace')],32,1,'x')
bm=bmesh.new()
for d in (-1,1):
    prism(bm,[(-25.7,8.29),(-25.7+d*4.34,3.95),(-25.7+d*4.34,3.72),(-25.7,8.06)],'x',32.19,32.29)
    cylinder(bm,(32.13,-25.7,6.51),(32.13,-25.7+d*.84,7.25),.056,6,1)
box(bm,32,32.2,-26.96,-24.44,6.6,6.73,1)
box(bm,32,32.18,-25.77,-25.63,6.45,8.13,1)
finish('Wiatrownice i ozdobna więźba',bm,[rust,M['frame_brown']],east)
stonework('Drzwi i schody',[(32,32.1,-28.61,-27.38,.36,2.57),(32.1,32.12,-28.1,-27.92,.93,2.28,1)]+[(32,33.48-i*.28,-28.94,-27.05,0,.12*(i+1),2) for i in range(3)],[M['frame_brown'],smoke,M['concrete']])
gable_roof('Daszek',32,33.47,-28.92,-27.08,2.6,3.43,rust,ov=.13,gov_lo=0,gov_hi=.13)
bm=bmesh.new()
dish(bm,32.32,-22.41,3.52,.343,2.13)
cylinder(bm,(32,-22.83,3.52),(32.32,-22.83,3.52),.023)
finish('Biała antena',bm,M['pvc'],east)

# Weathered utility building with low mono-pitch roof.
stonework('Gospodarczy | mur',[(38,52,-27,-21.5,0,2.52),(37.97,52.03,-27.03,-21.47,0,.24,1),(46.55,46.94,-21.5,-21.455,1.52,2.09,2),(46.59,46.9,-21.456,-21.447,1.56,2.05,3)],[plaster,M['stone'],M['concrete'],dark])
bm=bmesh.new()
prism(bm,[(-27,2.51),(-21.5,2.51),(-21.5,2.57),(-27,2.88)],'x',38,52)
finish('Spadek stropu',bm,plaster,east)
bm=bmesh.new()
for j in range(110):
    x=37.84+j*.131
    prism(bm,[(x+dx,2.57+u) for dx,u in [(0,0),(.044,.045),(.088,.045),(.131,0),(.131,-.029),(.088,.016),(.044,.016),(0,-.029)]],'y',-27.18,-21.2)
for v in bm.verts: v.co.z+=(-21.5-v.co.y)*.056
finish('Blacha falista',bm,M['roof'],east)
stonework('Belki pod okapem',[(x,x+.078,-21.55,-21.24,2.38,2.55) for x in range(38,53)],M['frame_brown'])
bm=bmesh.new()
for j in range(105):
    x=38+j*.132
    box(bm,x,x+.138,-21.49,-21.44,0,er.uniform(.13,.33),0)
    if er.random()<.54:
        prism(bm,[(x,.18),(x+.19,.18),(x+.16,er.uniform(.28,.61)),(x+.035,er.uniform(.29,.55))],'y',-21.51,-21.464,1)
for x,z in [(50.43,2.19),(41.1,.42),(51.62,.49)]:
    for dx,dz in [(0,0),(.19,0),(.09,.09)]: box(bm,x+dx,x+dx+.181,-21.5,-21.478,z+dz,z+dz+.08,2)
finish('Ubytki tynku',bm,[M['stone'],M['concrete'],M['brick_dark']],east)
plumbing('Pęknięcia',[(.016,[(52.006,-22.08+er.uniform(-.041,.041),2.56-.15*j) for j in range(16)]),(.009,[(50.48+er.uniform(-.035,.035),-21.497,2.16-.09*j) for j in range(12)])],dark)
# Blue marker and red fire hydrant.
bm=bmesh.new()
x,y=52,-17.42
for z,t,r in [(0,.77,.069),(.7,.89,.11),(.89,.93,.125),(.93,.99,.065)]:
    cylinder(bm,(x,y,z),(x,y,t),r,16)
for d in (-1,1):
    cylinder(bm,(x,y,.8),(x+d*.182,y,.8),.07)
    cylinder(bm,(x+d*.18,y,.8),(x+d*.21,y,.8),.09,12,1)
box(bm,52.76,52.89,y-.059,y+.059,0,.85,2)
box(bm,52.77,52.88,y+.059,y+.065,.37,.79,3)
box(bm,52.77,52.88,y+.065,y+.07,.62,.79)
finish('Hydrant wschodni',bm,[M['flag_red'],steel,blue,M['pvc']],east)
# Paired gravel wheel tracks, widening into the shoulder.
bm=bmesh.new()
chips=bmesh.new()
for path in [[(36,-14.45),(35.2,-19),(34.96,-24),(35.8,-30)],[(56.8,-14.45),(55.5,-18),(54.68,-22),(54.52,-26),(54.76,-28),(56.4,-32.8)]]:
    for sign in (-1,1):
        left,right=[],[]
        for (x,y),(xx,yy) in zip(path,path[1:]):
            for k in range(28):
                t=k/28
                a=x+(xx-x)*t+.74*sign
                b=y+(yy-y)*t
                w=.435+er.uniform(-.062,.062)+max(0,b+18)*.146
                for _ in range(32):
                    xxp=a+er.uniform(-w-.145,w+.145)
                    yp=b+er.uniform(-.135,.135)
                    zp=.014-max(0,yp+15.25)*.054+er.uniform(.001,.004)
                    rad=er.uniform(.009,.042)
                    face_chip=chips.faces.new([chips.verts.new((xxp+rad*cos(j*pi*.4),yp+.7*rad*sin(j*pi*.4),zp)) for j in range(5)])
                    face_chip.material_index=er.randrange(3)
                left.append((a-w,b))
                right.append((a+w,b))
        prism(bm,left+right[::-1],'z',-.085,.012)
for v in bm.verts:
    if v.co.y>-15.25: v.co.z-=.054*(v.co.y+15.25)
finish('Loose stones east',chips,[M['sand'],M['stone'],M['concrete']],east)
finish('Żwirowe koleiny',bm,noisy('Żwir polny',(.107,.085,.057),(.51,.443,.337),28,bump=.33),east)
bm=bmesh.new()
prism(bm,[(31,-14.43),(56.9,-14.43),(56.93,-13.21)]+[(56.8-i*.15,-13.22+er.uniform(-.036,.036)) for i in range(173)],'z',-.07,-.034)
finish('Łata wschodnia',bm,M['asphalt_patch'],east)
stonework('Wrota z blachy',[(49,60,-33,-32.92,0,1.92)]+[(x,x+.036,-32.93,-32.88,.04,1.92) for x in [49.03+i*.136 for i in range(81)]],M['metal_light'])
for x in (45,54):
    gable_body('Szopa',x,x+6,-41,-35,2.54,3.21,M['metal_light'] if x==45 else M['post_green'],'y')
    gable_roof('Szopa dach',x,x+6,-41,-35,2.54,3.21,M['metal_brown'],axis='y')
for i,(x,y,r,col) in enumerate([(40,-3.3,.52,(.13,.27,.03)),(42.4,-3.02,.41,(.1,.22,.038)),(55.8,-4.7,1.13,(.047,.118,.062)),(61,-3,.82,(.44,.43,.039)),(64.94,-3.27,.64,(.1,.23,.041)),(44,-20.64,1.21,(.073,.17,.017)),(33,-23,.49,(.075,.145,.014)),(33,-24,.66,(.06,.14,.014)),(33,-25,.48,(.07,.15,.016)),(59,-21,1.72,(.09,.22,.04))]):
    shrub('Krzewy wschód '+str(i),x,y,r,col,3500,1045+i,flower=((.79,.035,.044),.24) if i==1 else None)
for j in range(4): thuja('Żywotnik '+str(j),45.15+j*.48,-4.98,2.47+.12*sin(j),.565,4800,201+j)
tree('Drzewko przy składziku',44.3,-20.63,2.62,1.54,490,.105)
thuja('Iglak',35.12,1.33,8.4,1.39,11500,930)
grass('GrassEast',38,66,-5.7,-1.46,198,seed=235,hmul=.44)
grass('GrassWild',58.6,66,-23,-16.2,200,seed=547,hmul=4.2,flowers=lambda x,y:True)
for i,x in enumerate((30,36,43,50,57,65)):
    tree('Sad '+str(i),x,-45+sin(i)*2,4.6,4.1,242+i)
for ob in set(scene.objects)-before:
    if ob.type!='CAMERA' and east not in ob.users_collection:
        for c in list(ob.users_collection): c.objects.unlink(ob)
        east.objects.link(ob)
views=[(44,24,-.9),(40,34,-26),(46,46,-22),(42.5,43,-1),(46.6,56,-2),(59,42,-25),(65,47,-2)]
for i,(x,tx,ty) in enumerate(views,1):
    cam=add_cam('CamWschod'+str(i),(x,-12.15 if i==3 else -10.58 if i==4 else -11.4,2.24),(tx,ty,2.55 if i!=3 else 2.03),18.6 if i==3 else 17)
    if i==1: cam_east=cam

