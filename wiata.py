"""Old brick outbuilding, field and shelter beyond the market gardens."""
existing=set(scene.objects)
farm=coll('Zakole | wiata i stary budynek')
rng=random.Random(9217)
def batch(name,parts,mats):
    bm=bmesh.new()
    for part in parts: box(bm,*part)
    return finish(name,bm,mats,farm)
def beam(bm,a,b,width,index=0):
    a,b=Vector(a),Vector(b)
    vec=b-a
    mat=Matrix.Translation((a+b)*.5)@vec.to_track_quat('Z','Y').to_matrix().to_4x4()
    v=len(bm.verts)
    box(bm,-width/2,width/2,-width/2,width/2,-vec.length/2,vec.length/2,index)
    for p in list(bm.verts)[v:]: p.co=mat@p.co
# Handmade brick courses with a recessed loft opening and a concrete lintel.
timber=[noisy('Stara sosna '+str(i),tuple(.51*c for c in col),col,7,bump=.28) for i,col in enumerate([(.164,.127,.087),(.219,.189,.149),(.12,.096,.073),(.3,.244,.173)])]
burnt=[noisy('Wypał '+str(i),tuple(.55*c for c in col),col,9,bump=.32) for i,col in enumerate([(.130,.036,.022),(.175,.050,.028),(.085,.030,.022),(.178,.072,.046),(.055,.030,.026)])]
mortar=noisy('Stara fuga',(.072,.059,.046),(.203,.17,.13),12)
roofing=[noisy('Karpiowka '+str(i),tuple(.55*c for c in col),col,11,bump=.32) for i,col in enumerate([(.119,.093,.076),(.138,.12,.099),(.083,.068,.061),(.167,.136,.11)])]
X=161
F=-1.42
B=6.1
# Gable runs perpendicular to the street.
gable_body('Spichlerz',158,164,F,B,2.85,6.6,mortar,'y')
bm=bmesh.new()
for j in range(72):
    z=.092*j
    half=min(3,(6.6-z-.04)/1.25)
    for face_id in range(3 if z<2.85 else 1):
        a,b=(X-half,X+half) if not face_id else (F,B)
        u=a
        while u<b-.022:
            w=.14 if u==a and j%2 else rng.uniform(.244,.294)
            t=min(u+w-.012,b)
            mi=rng.choices(range(5),[38,23,19,15,5])[0]
            thick=rng.uniform(.028,.046)
            if not face_id:box(bm,u,t,F-thick,F+.001,z,z+.08,mi)
            elif face_id==1:box(bm,158-thick,158.001,u,t,z,z+.08,mi)
            else:box(bm,163.999,164+thick,u,t,z,z+.08,mi)
            u+=w
finish('Spichlerz | cegły',bm,burnt,farm)
gable_roof('Spichlerz | podkład',158,164,F,B,2.85,6.6,black,.16,.12,'y')
bm=bmesh.new()
for d in (-1,1):
    for j in range(18):
        t=3.16-j*.176
        for k in range(33):
            y=F-.112+k*.236
            z=6.6-t*1.25+.121+rng.uniform(-.011,.011)
            prism(bm,[(X+d*(t-u),z+v) for u,v in [(0,0),(0,.074),(.191,.265),(.191,.21)]],'y',y,y+.232,rng.choice([0,0,1,1,2,3]))
    for j in range(12):
        y=F+.16+j*.64
        box(bm,X+d*3-.15,X+d*3+.15,y,y+.092,2.57,2.71,2)
for k in range(24):
    y=F-.16+k*.331
    cylinder(bm,(X,y,6.723),(X,y+.34,6.723),.132,10,0,.109)
finish('Spichlerz | dachówki i gąsiory',bm,roofing,farm)
batch('Komin i obramienia',[(161.56,162.07,4.14,4.69,5.23,6.34),(161.5,162.12,4.09,4.74,6.34,6.43,1),(159.56,162.38,F-.074,F,0,2.63,2),(159.91,162.03,F-.109,F-.07,0,2.09,1),(160.58,161.43,F-.093,F,2.74,3.94,1),(164,164.07,2.25,3.58,0,2.04,1)],[M['brick_dark'],black,M['concrete']])
bm=bmesh.new()
for i in range(18):
    a=159.958+.113*i
    box(bm,a,a+.104,F-.15,F-.103,.035,2.045-rng.uniform(0,.044),rng.randrange(3))
for i in range(7):
    a=159.66+i*.12
    box(bm,a,a+.112,F-.19,F-.114,2.68+(a-160)*.09,3.91+(a-160)*.09,rng.randrange(1,4))
for i in range(11):
    a=2.27+i*.116
    box(bm,164.06,164.102,a,a+.108,.01,2.02,2)
for z in [2.91,3.26,3.64]:beam(bm,(159.64,F-.216,z),(160.51,F-.216,z+.079),.071,1)
finish('Wrota z desek i otwarta okiennica',bm,timber,farm)
batch('Kute pasy',[(a,a+.8,F-.178,F-.15,z,z+.052) for a in (159.94,161.2) for z in (.42,1.26,1.78)]+[(a,a+.047,F-.103,F-.03,z,z+.46) for a,z in [(159.02,2.29),(160.14,2.45),(161.75,2.48),(162.77,2.32),(159.97,4.28),(161,4.64),(162.01,4.29)]],black)
plumbing('Pęknięcia w murze',[(.014,[(a+rng.uniform(-.053,.053),F-.052,z+j*.079) for j in range(n)]) for a,z,n in [(158.41,.03,22),(163.68,.04,24),(159.22,2.71,15),(161.19,3.98,12)]],black)
for k,c in enumerate([(.062,.053,.044),(.090,.080,.069),(.042,.036,.031)]):
    bpy.data.objects['Wrota z desek i otwarta okiennica'].data.materials[k]=noisy('Poczerniałe wrota %d'%k,tuple(.35*v for v in c),c,9,bump=.4)
batch('Spichlerz | otwór okiennicy',[(160.62,161.4,F-.102,F-.03,2.78,3.9)],[noisy('Ciemne wnętrze',(.003,.003,.003),(.008,.007,.006),3)])
shift(['Spichlerz','Komin i obramienia','Wrota z desek','Kute pasy','Pęknięcia w murze'],15.6,.3)
# Lighting pole at the edge of the sidewalk and the second frame behind it.
bm=bmesh.new()
for x,y,H in [(FIELD_POLE,-3.6,9.12),(164,7.5,10.36)]:
    for d in (-1,1):
        beam(bm,(x+d*1.32,y,-.09),(x+d*.112,y,H),.177)
    for z in [H-.91,H-1.42]: box(bm,x-.38,x+.38,y-.089,y+.089,z,z+.115,1)
    if x==FIELD_POLE:
        beam(bm,(x,-5.75,8.76),(x,-3.23,8.76),.085,1)
        for dy in [-.8,-.3,.3,.8]:
            cylinder(bm,(x,PY+dy,8.76),(x,PY+dy,8.88),.042,8,2)
        cylinder(bm,(x,y,9.01),(x,y,10.09),.041,9,1)
        cylinder(bm,(x,y,10.09),(x,-5.21,10.58),.041,9,1)
        cylinder(bm,(x,-5.08,10.54),(x,-5.76,10.71),.128,12,1,.082)
    else:
        beam(bm,(x-1.7,y,H-.36),(x+1.7,y,H-.36),.093,1)
        for d in (-1,1):
            beam(bm,(x,y,H-1.55),(x+d*1.41,y,H-.39),.057,1)
            for z in (4.11,4.36,5.96):beam(bm,(x-.96,y,z),(x+.96,y,z),.075,1)
        box(bm,x-.45,x+.45,y-.52,y+.27,4.4,5.32,3)
        for k in range(11): box(bm,x-.45+k*.085,x-.41+k*.085,y-.61,y-.51,4.45,5.26,1)
finish('Dwa słupy przy tunelach',bm,[M['pole'],noisy('Stary ocynk',(.055,.054,.052),(.13,.128,.122),6),black,redframe],farm)
batch('Szafka przy latarni',[(152.79,153.51,-3.74,-3.26,.66,1.56),(152.74,153.55,-3.78,-3.22,1.56,1.61,1),(153.14,153.45,-3.757,-3.73,1.37,1.48,2),(153.04,153.08,-3.79,-3.74,.96,1.14,1)],[M['pvc'],steel,blue])
shift(['Szafka przy latarni'],FIELD_POLE-152,-.24)
for k in range(3):
    wire('Przewieszka',sag((FIELD_POLE,-3.6,7.23+k*.25),(164,7.5,6+k*.25),.57))
    wire('Linia nad polem',sag((164+(k-1)*1.47,7.5,10.04),(170+(k-1)*1.47,62,9.17),1.06))
batch('Zjazd i łaty',[(163.8,168.1,-8.1,-4.1,-.045,.061),(183,190.3,-11.95,-11.25,-.08,-.034,1),(169.2,176,-14.42,-12.7,-.09,-.033,1),(193.4,196.3,-8.1,-6.46,-.03,.062)],[M['pavers_red'],M['asphalt_patch']])
# Low orchard tree with multiple overlapping crowns.
for j,(x,y,r) in enumerate([(171.4,1.4,1.72),(171.9,3.9,2.1),(169.9,3.2,1.5),(160.4,1.3,1.17)]):
    shrub('Samosiewy '+str(j),x,y,r,(.125,.24,.043),2800,1280+j)
grass('GrassOrchard',163.6,182,-4.7,-1.1,153,hmul=3.27,seed=188,flowers=lambda x,y:True)
grass('GrassField',163.6,173,-1.1,8,71,hmul=3.1,seed=621)

batch('Słup polny',[(169.9,170.1,61.9,62.1,0,9.42),(168.3,171.7,61.95,62.05,9.08,9.2)],[M['pole']])
# Open shelter and paved apron
pine=noisy('Modrzew',(.123,.045,.019),(.411,.18,.052),6)
honey=noisy('Deski wiaty',(.201,.081,.031),(.47,.213,.09),5)
batch('Plac',[(163.6,190.6,-31,-17.7,-.1,.035)],[M['pavers']])
shelter_start=set(scene.objects)
bm=bmesh.new()
for x in (157,159.65,162.35,165):
    for y in (-24.8,-19.8):
        box(bm,x-.15,x+.15,y-.15,y+.15,0,.24,2)
        box(bm,x-.084,x+.084,y-.084,y+.084,.18,2.77)
        for dx,dy in [(1,0),(-1,0),(0,1 if y<-22 else -1)]:
            if 157<=x+dx<=165: beam(bm,(x,y,1.98),(x+dx*.7,y+dy*.7,2.69),.112)
for y in (-24.8,-19.8):
    box(bm,156.68,165.32,y-.092,y+.092,2.64,2.85)
for i in range(32):
    y=-24.89+i*.162
    box(bm,156.89,165.11,y,y+.155,.22,.316,1)
for i in range(5):
    z=.35+i*.209
    for a,b,y in [(157,159.65,-19.69),(162.35,165,-19.69),(157,165,-24.91)]:
        box(bm,a,b,y-.025,y+.025,z,z+.135,1)
    for x in (156.89,165.11):box(bm,x-.025,x+.025,-24.94,-19.66,z,z+.135,1)
for x in [157,165]:
    box(bm,x-.077,x+.077,-24.9,-19.7,2.6,2.76)
    box(bm,x-.077,x+.077,-22.38,-22.22,.19,3.83)
    for j in range(36):
        y=-24.82+j*.14
        box(bm,x-.093,x+.093,y,y+.136,2.74,3.99-abs(y+22.23)*.45,1)
for j in range(11):
    x=156.72+j*.856
    for d in (-1,1):beam(bm,(x,-22.3,3.94),(x,-22.3+d*2.91,2.61),.117)
for j in range(2):
    box(bm,159.8,162.2,-19.71+.28*j,-19.43+.28*j,.04,.226-.092*j,1)
finish('Wiata | pomost i zastrzały',bm,[pine,honey,M['concrete']],farm)
gable_roof('Wiata dach',157,165,-24.8,-19.8,2.87,4.02,M['metal_brown'],.47,.43)
batch('Rzędy blachy',[(156.56,165.44,-22.3+d*j*.32,-22.25+d*j*.32,4.02-j*.147,4.069-j*.147) for j in range(10) for d in (-1,1)],[roofing[0]])
# The street faces the closed gable. Steps open east onto the paved court.
turn=Matrix.Translation((161,-24.3,0)) @ Matrix.Rotation(-math.pi/2,4,'Z') @ Matrix.Translation((-161,22.3,0))
for piece in set(scene.objects)-shelter_start:
    piece.data.transform(turn)
bm=bmesh.new()
for x in (158.08,163.92):
    cylinder(bm,(x,-28.76,2.61),(x,-19.84,2.61),.065,10)
    cylinder(bm,(x,-19.99,2.61),(x,-19.99,.16),.048,10)
    cylinder(bm,(x,-19.99,.16),(x,-19.73,.08),.048,10)
finish('Rynny wiaty',bm,black,farm)
# Swing, slide tower and roundabout on grass beyond the paving.
yellow=noisy('Żółty lakier',(.54,.31,.019),(.97,.68,.064),7)
bm=bmesh.new()
for x in (174,178.35):
    for y in (-34.4,-32.2):
        cylinder(bm,(x,y,0),(x,-33.3,2.54),.053,10)
cylinder(bm,(174,-33.3,2.54),(178.35,-33.3,2.54),.067,10,1)
for x in (175.1,177.25):
    for dx in (-.32,.32):
        cylinder(bm,(x+dx,-33.3,.51),(x+dx,-33.3,2.53),.012,6,2)
    box(bm,x-.38,x+.38,-33.46,-33.14,.47,.54,2)
for x in (169,170.32):
    for y in (-35.4,-34):
        box(bm,x-.051,x+.051,y-.051,y+.051,0,3.04,3)
    for z in (1.72,2.01,2.3):beam(bm,(x,-35.4,z),(x,-34,z),.075,1)
for i in range(6):beam(bm,(169,-35.42,.23+i*.24),(170.32,-35.42,.23+i*.24),.076,3)
box(bm,164.94,170.38,-35.46,-33.94,1.31,1.43,3)
cylinder(bm,(169.66,-34.7,3.03),(169.66,-34.7,3.74),1.2,8,4,.034)
for i in range(13):
    x=169.24+i*.07
    beam(bm,(x,-34,1.39),(x,-31.54,.18),.074,0 if i not in (0,12) else 4)
cylinder(bm,(172,-37,0),(172,-37,1),.061,10,1)
cylinder(bm,(172,-37,.18),(172,-37,.26),1.06,24)
for d in (-1,1):
    beam(bm,(172+d*.85,-37,.24),(172+d*.85,-37,.94),.045,1)
    beam(bm,(172,-37,.94),(172+d*.85,-37,.94),.045,1)
finish('Plac zabaw',bm,[M['metal_light'],yellow,black,pine,M['flag_red']],farm)
chainlink('Granica placu',(157,-30),(157,-47),1.35,2.4,M['chainlink_green'],False)
for j in range(7):
    tree('Sad za placem '+str(j),158+j*4.8,-49,2.66,2.67,711+j)
chainlink('Tył placu',(157,-47),(180,-47),1.35,2.4,M['chainlink_green'],False)
for j in range(8):
    shrub('Zieleń placu '+str(j),158.35,-31.5-j*1.94,1.25,(.13,.23,.033),1300,803+j,squash=1.42)
shift(['Plac','Wiata','Rzędy blachy','Rynny wiaty','Granica placu','Sad za placem','Tył placu','Zieleń placu'],18,-2)
# Packing shed and stacked orchard bins
batch('Hala',[(133,154.6,-41,-23.9,0,6.52),(132.6,155,-41.4,-23.55,6.52,6.68,1)],[M['metal_light'],steel])
bm=bmesh.new()
for j in range(10):
    x=146.5+j*1.48
    for k in range(7 if j<8 else 5):
        z=.04+k*1.135
        box(bm,x+.05,x+1.4,-30.99,-29.98,z+.13,z+1.09,4)
        for i in range(6):
            h=z+.15+.164*i
            box(bm,x,x+1.453,-29.98,-29.91,h,h+.129,rng.randrange(4))
            box(bm,x+1.4,x+1.45,-31,-29.98,h,h+.129,rng.randrange(4))
        for a in [x+.03,x+1.35]:box(bm,a,a+.075,-31,-29.91,z,z+1.13,2)
finish('Skrzyniopalety',bm,timber+[black],farm).data.transform(Matrix.Translation((-5.1,7.23,0)))
# The second stack turns the corner, facing the playground and the hall entrance.
bm=bmesh.new()
for j in range(10):
    y=-25.54-j*1.48
    for k in range(6 if j in (0,1,7) else 7):
        x=154.66+.017*math.sin(11*j+k)
        z=.032+k*1.126
        box(bm,x,x+1.02,y,y+1.414,z+.143,z+1.094,4)
        for i in range(6):
            h=z+.155+i*.162
            box(bm,x+1.02,x+1.08,y,y+1.44,h,h+.127,(i+j+k)%4)
            box(bm,x,x+1.028,y+1.414,y+1.46,h,h+.127,(2*i+j+k)%4)
        for u in (y+.03,y+.68,y+1.34):
            box(bm,x,x+1.115,u,u+.067,z,z+1.121,2)
finish('Skrzyniopalety od placu',bm,timber+[black],farm)
batch('Obróbka hali',[(154.58,154.66,-41,-23.9,6.21,6.46,1)]+[
    (154.59,154.68,-40.88+j*2.83,-40.74+j*2.83,0,6.5) for j in range(7)], [M['concrete'],redframe])
batch('Drewniany płot',[(142+j*.136,142.13+j*.136,-19.3,-19.22,0,1.62) for j in range(33)],timber)
shift(['Hala','Skrzyniopalety','Obróbka hali'],19.6)
shift(['Drewniany płot'],15.6,-1.6)
# Entrance beside the packing shed
batch('Wjazd do hali',[(131.6,137.6,-38,-14.45,-.08,.017),(130.2,139,-16.2,-14.45,-.08,.012)],[noisy('Jasny tłuczeń',(.215,.185,.142),(.43,.385,.315),26,bump=.6)])
chainlink('Siatka hali',(137.8,-20.6),(157.6,-20.9),1.55,2.5,M['chainlink_green'],False)
chainlink('Brama lewa',(130.6,-16.9),(131.6,-18.9),1.61,2.5,M['chainlink_green'],False)
chainlink('Brama prawa',(137.7,-18.4),(137.2,-20.6),1.61,2.5,M['chainlink_green'],False)
batch('Tablica na bramie',[(-.03,.02,-1.1,1.1,.62,1.72),(.02,.03,-.38,.22,.72,1.62,1),(.02,.03,.36,.98,1.3,1.42,2),(.02,.03,.36,.9,1.1,1.2,2)],[M['pvc'],M['post_green'],M['black_metal']]).data.transform(Matrix.Translation((131.16,-17.9,0)) @ Matrix.Rotation(math.radians(26),4,'Z'))
thuja('Iglak bramy',139.6,-22.2,8.4,1.98,6400,881)
for j in range(5):
    shrub('Bez hali '+str(j),144.6+j*1.9,-21.9,1.7,(.087,.171,.037),1850,721+j,flower=((.45,.12,.43),.12))
birch_tree('Brzoza hali',156.2,-25.4,12.6)
thuja('Świerk hali',167.5,-23.3,14.5,3,15500,883)
for j in range(15):
    shrub('Żywopłot hali '+str(j),163.2+j*.91,-20.3,1.32,(.085,.185,.029),1700,599+j)
for j,x in enumerate((169.7,173.35)):
    bm=bmesh.new()
    lean=1.09 if j else .42
    height=1.93 if j else 1.36
    cylinder(bm,(x,-17.35,0),(x-lean,-17.31,height),.49,12,0,.347)
    for m in range(11):
        a=m*math.tau/11
        dx,dy=math.cos(a),math.sin(a)
        cylinder(bm,(x+.86*dx,-17.35+.59*dy,.01),(x-.19*lean+.32*dx,-17.35+.32*dy,.42),.037,7,0,.144)
        cylinder(bm,(x+.45*dx,-17.35+.45*dy,.04),(x-lean+.31*dx,-17.31+.31*dy,height),.09,7,0,.071)
    for k in range(5):
        a=k*1.26
        tx=x-lean+.88*math.cos(a)
        ty=-17.33+.65*math.sin(a)
        z=height+rng.uniform(.09,.98)
        cylinder(bm,(x-.78*lean,-17.34,.73*height),(tx,ty,z),.23,9,0,.157)
        name='Wierzba %s %s'%(j,k)
        shrub(name,tx,ty,.79,(.151,.276,.046),1150,201+j*10+k)
        for suffix in ['_core','_leaves']:
            bpy.data.objects[name+suffix].data.transform(Matrix.Translation((0,0,z-.47)))
    finish('Pień wierzby',bm,[M['bark']],farm)
shift(['Wierzba','Pień wierzby'],25.5,-.8)
bm=bmesh.new()
cylinder(bm,(168,-17,0),(168,-17,1.1),.072)
cylinder(bm,(168,-17,1.08),(168,-17,1.21),.116,12,0,.03)
cylinder(bm,(167.83,-17,.92),(168.17,-17,.92),.069)
box(bm,167.48,167.61,-17.11,-17,0,.63,1)
finish('Hydrant przy wiacie',bm,[M['flag_red'],blue],farm)
shift(['Hydrant przy wiacie'],24.1,-1)
grass('GrassShelter',138.5,203.6,-19.5,-14.53,85,seed=821,skip=lambda x,y: 160.2<x<167.8 and y<-15.3)
for ob in set(scene.objects)-existing:
    if farm not in ob.users_collection:
        for c in list(ob.users_collection): c.objects.unlink(ob)
        farm.objects.link(ob)
views=[(132.8,-11.6,149,-2,4.35,17),(152,-13.7,148.8,-2,5.1,15),(154,-12.1,158,-1,4.74,16),(166.9,-12,165.4,-1,3.04,18),(174,-11.4,157,-.75,4,17),(174,-11.36,149,-14.5,4.18,17),(149,-11.3,149.5,-23,4.34,17),(179,-11.31,149,-12.5,4.59,17),(169,-11.42,156,-23.18,4,17),
       (161,-10,161,-24,2.06,18),(128,-11,125,-21,3.68,16),(161,-11,153,-23,3.57,16),
       (149,-12,146,-23,3.69,17),(139,-12,132,-21,3.72,16)]
# Views of the barn, the shelter, the hall gate and the hall follow what they show.
moved=[15.6]*6+[17]+[18]*3+[6.5]+[18]*3
for i,(x,y,tx,ty,tz,lens) in enumerate(views,1):
    x+=moved[i-1];tx+=moved[i-1]
    cam=add_cam('CamWiata'+str(i),(x,y,2.28),(tx,ty,tz),lens)
    if i==1:cam_barn=cam

