"""Numbers 13 and 12, east along the pavement. Photo sequence May 2025."""
prior=set(scene.objects)
yard=coll("Wschód | posesje 13 i 12")
rd=random.Random(1312)
red=noisy('Czerwony dach z blachy',(.31,.038,.028),(.55,.093,.069),8)
black=M['dark_trim']
wood=M['frame_brown']
def digits(value,x,y,z,size,mat):
    data=bpy.data.curves.new('Adres '+value,'FONT')
    data.body=value
    data.align_x=data.align_y='CENTER'
    data.size=size
    data.extrude=.004
    data.materials.append(mat)
    ob=bpy.data.objects.new('Nr '+value,data)
    yard.objects.link(ob)
    ob.location=x,y,z
    ob.rotation_euler.x=pi/2

stonework('13 | tabliczka',[(65.42,65.66,front-.05,front,2.1,2.28)],blue)
digits('13',65.54,front-.057,2.19,.15,M['pvc'])
stonework('13 | chodniczek i droga do sadu',[(66,67,-5.9,5,-.05,.029),(67,69.81,-5.9,12,-.05,.015,1),(67.1,69.66,12,17,-.05,.011,1)],[M['cobbles'],M['sand']])
stonework('13 | furtka',[(66,67,-1.37,-1.32,.08,1.58)]+[(66+i*.087,66.042+i*.087,-1.403,-1.36,.1,1.61,1) for i in range(12)]+[(66.97,67.05,-1.44,-1.29,0,1.75)],[black,wood])
# Old shed: west door, rough foundation and overhanging sheet.
wall13=noisy('Wapno ze śladami wilgoci',(.147,.126,.091),(.48,.435,.346),1.85,bump=.43)
stonework('13 | składzik',[(69.8,76.4,-2.62,2.35,0,3.21),(69.77,76.43,-2.65,2.38,0,.19,1),(69.758,69.8,-2.14,-1.18,.03,1.93,2),(72.96,73.125,-2.647,-2.61,2.07,2.175,2)],[wall13,M['stone'],black])
stonework('13 | drzwi z desek',[(69.737,69.758,-2.11+i*.09,-2.032+i*.09,.065,1.9) for i in range(10)]+[(69.72,69.74,-2.11,-1.23,z,z+.048,1) for z in (.23,1.59)],[wood,black])
stonework('13 | okap',[(69.71,76.49,-2.89,2.42,3.21,3.27)]+[(x,x+.091,-2.84,-2.58,3.08,3.21,1) for x in [69.9+j*.78 for j in range(9)]],[M['roof'],wood])
bm=bmesh.new()
for j in range(73):
    x=69.8+j*.089
    prism(bm,[(x,.18),(x+.11,.18),(x+.125,rd.uniform(.27,.53)),(x+.035,rd.uniform(.21,.59))],'y',-2.633,-2.61,rd.randrange(2))
for j in range(48):
    x=69.725+j*.142
    cylinder(bm,(x,-2.89,3.27),(x,2.42,3.27),.027,7,2)
finish('13 | naloty przy cokole i fale pokrycia',bm,[M['stone'],M['concrete'],M['roof']],yard)
plumbing('13 | kotwy',[(.014,[(x,-2.646,1.96),(x,-2.646,2.31)]) for x in (70.16,71.67,73.44,75.96)],black)
# The two feet are across the verge, not along the street.
bm=bmesh.new()
for sign in [-1,1]:
    box(bm,73.89,74.11,PY+sign*.13-.098,PY+sign*.13+.098,-.1,9.12)
    for v in list(bm.verts)[-8:]:
        v.co.y+=sign*1.09*(1-v.co.z/9.12)
box(bm,73.86,74.14,PY-.49,PY+.49,7.88,8.05)
box(bm,73.94,74.06,PY-1.19,PY+1.19,8.62,8.72,1)
for z in [6.94,7.32,7.7,8.36,8.75]:
    cylinder(bm,(73.67,PY+.26,z),(74.33,PY+.26,z),.024,8,1)
    for u in (73.68,74.32):
        cylinder(bm,(u,PY+.26,z),(u,PY+.26,z+.115),.052,8,2)
for dy in [-.8,-.3,.3,.8]:
    cylinder(bm,(74,PY+dy,8.72),(74,PY+dy,8.87),.049,8,2)
cylinder(bm,(74,PY,9.04),(74,PY,10.06),.039,10,1)
cylinder(bm,(74,PY,10.06),(74,PY-1.46,10.6),.04,10,1)
cylinder(bm,(74,PY-1.24,10.51),(74,PY-1.87,10.7),.135,12,1,.075)
box(bm,73.826,73.89,PY-1.22,PY-.91,1.39,1.86,3)
finish('Słup rozkraczny z lampą',bm,[M['pole'],steel,black,M['pvc']],yard)
plumbing('13 | maszt',[(.025,[(69.87,1.57,3.2),(69.87,1.57,4.76)]),(.022,[(69.87,1.31,4.69),(69.87,1.82,4.69)])],black)
wire('13 | napowietrzny',sag((69.87,1.57,4.73),(66.08,1.54,5.35),.55))
wire('13 | odgałęzienie',sag((66.08,1.54,5.35),(73.68,PY+.26,6.99),.63))
# White garage and house. Shallow red roof with dark rafter tails.
for tag,a,b,y,t,h,peak,axis in [('Garaż',78,83.8,-1.3,4.43,2.52,3.2,'x'),('12',90,99,-3.04,6.37,3.45,4.53,'y')]:
    gable_body(tag+' | ściany',a,b,y,t,h,peak,white,axis)
    gable_roof(tag+' | blacha',a,b,y,t,h,peak,red,.34,.31,axis)
    stonework(tag+' | podmurówka',[(a-.026,b+.026,y-.032,t+.03,0,.39 if axis=='y' else .17)],M['frame_grey'])
    bm=bmesh.new()
    for d in (-1,1):
        half=((t-y) if axis=='x' else (b-a))*.5
        for j in range(1+int(((b-a) if axis=='x' else (t-y))/.19)):
            u=(a if axis=='x' else y)+j*.19
            mid=(y+t)/2 if axis=='x' else (a+b)/2
            end=mid+d*(half+.34)
            zm=h-.34*(peak-h)/half
            cylinder(bm,(u,mid,peak+.03) if axis=='x' else (mid,u,peak+.03),(u,end,zm+.03) if axis=='x' else (end,u,zm+.03),.018,6)
            if j%4==0:
                lo,hi=sorted((mid+d*(half-.02),end))
                box(bm,u,u+.078,lo,hi,zm-.15,zm,1) if axis=='x' else box(bm,lo,hi,u,u+.078,zm-.15,zm,1)
        if axis=='y':
            prism(bm,[(mid,peak+.06),(end,zm+.06),(end,zm-.09),(mid,peak-.09)],'y',y-.35,y-.28)
    finish(tag+' | rąbki i belki',bm,[red,wood],yard)
stonework('Garaż | wrota',[(83.8,83.865,-.32,3.51,.02,2.24)]+[(83.865,83.89,-.29+i*.117,-.275+i*.117,.04,2.22,1) for i in range(32)],[wood,black])
digits('12',90.46,-3.063,2.11,.227,black)
casements('12 | front',[(95.82,1.21,1.52,1.37,'brown')],-3.04,-1)
casements('12 | od ogrodu',[(1.9,1.21,1.41,1.28,'lace')],90,-1,'x')
stonework('12 | roleta i komin',[(94.96,96.68,-3.22,-3.04,2.56,2.73),(94.98,96.66,-3.161,-3.13,2.17,2.56),(94.12,94.82,3.17,3.82,4.15,5.12,1),(94.04,94.91,3.1,3.9,5.12,5.21)],[black,M['render_light']])
plumbing('12 | rynny',[(.06,[(x,6.58,3.37),(x,-3.18,3.37),(x,-3.18,3.04),(x+.21*d,-3.18,2.96),(x+.21*d,-3.18,.15)]) for x,d in [(89.65,1),(99.35,-1)]],black)

# Chain-link perimeter, welded gate and braces.
for i,(a,b) in enumerate([((76.55,-4.91),(85.8,-4.91)),((89.5,-4.91),(100,-4.91)),((76.55,-4.91),(76.55,9)),((100,-4.91),(100,7))]):
    tag='12 | siatka '+str(i)
    chainlink(tag,a,b,1.34,2.4,M['chainlink_green'],False)
    bpy.data.objects[tag+'_posts'].data.materials[0]=black
stonework('12 | podjazd',[(85.8,89.5,-5.94,7.36,-.065,.016),(76.6,100,-5.24,-4.82,-.06,.009),(83.81,85.81,-.32,3.54,-.055,.014)],M['sand'])
bm=bmesh.new()
for x in [85.8,87.65,89.5]:
    box(bm,x-.035,x+.035,-4.96,-4.87,0,1.44)
for z in [.08,.32,1.36]:
    box(bm,85.83,89.47,-4.95,-4.89,z,z+.047)
for j in range(1,74):
    x=85.8+j*.05
    box(bm,x,x+.005,-4.93,-4.924,.12,1.36)
for j in range(1,13):
    z=.11+j*.099
    box(bm,85.83,89.47,-4.924,-4.919,z,z+.005)
for x,d in [(85.8,-1),(89.5,1)]:
    cylinder(bm,(x,-4.91,1.28),(x+d*.62,-4.91,.02),.029,8)
box(bm,88.43,88.74,-4.966,-4.92,1.04,1.18,1)
finish('12 | brama dwuskrzydłowa',bm,[black,simple('Mosiężna plakietka',(.66,.36,.065))],yard)
# Dense trimmed hornbeam. Use leaf cards only on the visible shell.
hedges=[(77.08,85.69,-4.35,-3.49),(77.08,77.92,-3.49,3.4)]
stonework('12 | żywopłot',[(a,b,c,d,.17,1.26) for a,b,c,d in hedges],M['thuja_core'],.08)
bm=bmesh.new()
cl=bm.loops.layers.color.new('Col')
for a,b,c,d in hedges:
    for j in range(8200):
        x,y,z=rd.uniform(a,b),rd.uniform(c,d),rd.uniform(.16,1.27)
        if j%3==0: z=1.27
        elif a+1<b: y=rd.choice((c,d))
        else: x=rd.choice((a,b))
        leaf(bm,cl,Vector((x,y,z)),Vector((rd.uniform(-1,1),rd.uniform(-1,1),rd.uniform(.1,1))),rd.uniform(.043,.082),jitter_col((.115,.245,.031),.42,rd),IVY_SHAPE,rd)
foliage_obj('12 | liście grabu',bm)
for j,(x,y,r) in enumerate([(83.73,-2.16,1.91),(71.35,4.62,2.11)]):
    shrub('Biały bez '+str(j),x,y,r,(.067,.14,.026),11800,661+j,squash=1.06,flower=((.87,.81,.61),.155))
for j,(x,y) in enumerate([(81,8.2),(91,12),(71,18),(100,14),(108,11),(117,-21)]):
    tree('Sad przy dwunastce '+str(j),x,y,4.34,3.19,823+j)
thuja('Świerk za garażem',79.34,5.75,9.34,2.3,13600,747)
grass('Grass12',69.85,85.74,-5.88,-2.67,205,seed=316,hmul=.55)
grass('GrassPrairie',66,90,-24,-15.58,98,seed=317,flowers=lambda x,y:True,hmul=4.18)
for j in range(9):
    shrub('Zarośla '+str(j),64+j*2.7,-20.4-rd.uniform(-1,2),rd.uniform(1.34,2.6),(.07,.17,.028),2400,391+j)
# Blue sheet on stacked materials and a small timber deer planter.
bm=bmesh.new()
rows=[]
for j in range(41):
    row=[]
    for k in range(19):
        u=pi*k/18
        row.append(bm.verts.new((80+j*.092,10-1.42*cos(u),.045+(1.33+.075*sin(j*1.41)+.04*rd.random())*sin(u))))
    rows.append(row)
for a,b in zip(rows,rows[1:]):
    for k in range(18): bm.faces.new([a[k],b[k],b[k+1],a[k+1]])
bm.faces.new(rows[0][::-1])
bm.faces.new(rows[-1])
finish('12 | niebieska plandeka',bm,blue,yard)
bm=bmesh.new()
for x in (85.95,86.55):
    for y in (.9,1.14):
        cylinder(bm,(x,y,0),(x+.036,y,.57),.031,8)
cylinder(bm,(85.83,1.02,.66),(86.69,1.02,.66),.186,12)
cylinder(bm,(86.6,1.02,.68),(86.76,1.02,1.19),.064)
cylinder(bm,(86.65,1.02,1.17),(86.94,1.02,1.14),.094,9)
for d in (-1,1):
    cylinder(bm,(86.72,1.02,1.21),(86.69,1.02+d*.14,1.4),.024,7)
for j in range(24):
    x,y=rd.uniform(85.91,86.51),rd.uniform(.93,1.12)
    z=rd.uniform(.87,1.02)
    cylinder(bm,(x,y,.78),(x,y,z),.012,5,1)
    cylinder(bm,(x,y,z),(x,y,z+.04),.038,6,2)
finish('12 | kwietnik sarenka',bm,[wood,M['post_green'],white],yard)
stonework('Naprawy na wysokości słupa',[(a,b,y,y+w,-.065,-.034) for a,b,y,w in [(67,80,-14.42,.51),(73,78.6,-11.42,.52),(86,93,-9.37,.64),(91,96,-14.41,.7)]],M['asphalt_patch'])

# Orchard and a low boundary across the backs of the gardens.
chainlink('Granica sadu',(61,19),(103,19),1.27,2.7,M['chainlink_green'],False)
for j,x in enumerate([58,64,69,75,80,85,91,97,103]):
    tree('Zadrzewienie sadu '+str(j),x,24.5+2*sin(j),4.8+.65*cos(j),4.16,1561+j)
for j,(x,y) in enumerate([(102,-19),(120,8),(126,27),(134,-20)]):
    tree('Korony przy łuku '+str(j),x,y,4.6,3.8,1611+j)
gable_body('Komórka w głębi',64,69.8,14,17,2.14,2.78,wall13)
gable_roof('Komórka dach',64,69.8,14,17,2.14,2.78,M['roof'])
stonework('Komórka | wejście',[(66.33,67.63,13.95,14,0,1.94)],wood)
for j in range(5): shrub('Krzew owocowy '+str(j),80+3.1*j,17,1.24,(.15,.22,.038),1100,1911+j)
# Broken wheel tracks in compacted sand.
bm=bmesh.new()
for x in (67.55,69.12,86.84,88.38):
    for j in range(116):
        y=-5.87+.105*j
        u=x+.09*sin(y*.7)+rd.uniform(-.041,.041)
        w=rd.uniform(.168,.247)
        box(bm,u-w,u+w,y,y+.105,.01,.021)
finish('Ślady opon',bm,noisy('Ubita ziemia',(.082,.066,.049),(.29,.235,.174),16,bump=.32),yard)
for ob in set(scene.objects)-prior:
    if yard not in ob.users_collection:
        for c in list(ob.users_collection): c.objects.unlink(ob)
        yard.objects.link(ob)
for i,(loc,aim,lens) in enumerate([
    ((63.82,-12.56,2.22),(78,-2.36,4.35),16),
    ((67.37,-10.61,2.24),(67.9,-1.5,2.24),18),
    ((90.6,-11.42,2.24),(58,-11.27,6.14),17),
    ((89.65,-11.64,2.25),(85.8,-2.7,3.47),17)],1):
    view=add_cam('CamNr12_'+str(i),loc,aim,lens)
    if i==1: cam_12=view

