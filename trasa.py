"""Uzupełnienia z przejazdu przez Mościska. Układ sprzed wygięcia ulicy."""
route = coll('Trasa | boisko, plac i zabudowa')
before = set(scene.objects)
rr = random.Random(261214)


def part(name, bm, mats, bevel=0):
    return finish(name, bm, mats, route, bevel)


def blocks(name, items, mats, bevel=0):
    bm = bmesh.new()
    for item in items:
        box(bm, *item)
    return part(name, bm, mats, bevel)


# 00:05–00:21. Low hall and attached store, on the edge of the paved court.
render = noisy('Szary tynk przy boisku', (.128,.12,.103), (.40,.375,.327), 2.8, bump=.51)
iron = noisy('Oksydowana krata', (.042,.018,.012), (.147,.055,.033), 8)
lacquer = noisy('Czerwona blachodachówka', (.225,.029,.019), (.49,.087,.059), 4, rough=.48)
wall = -20.6
gable_body('Budynek przy boisku', 179,194,-27.8,wall,3.35,6.12,render)
gable_roof('Czerwony dach',179,194,-27.8,wall,3.35,6.12,lacquer,.31,.22)
blocks('Przybudówka i komin', [
    (194,197.66,-27.44,-20.62,0,2.64), (194,197.68,-20.65,-20.47,0,2.86),
    (197.66,197.72,-23.28,-22.16,.06,2.1,1),
    (193.42,193.99,-24.53,-23.95,4.87,6.71,2),
    (193.37,194.05,-24.59,-23.89,6.7,6.8,3),
    (193.5,193.9,-24.5,-24.04,6.8,6.84,1)
], [render,edge,M['concrete'],M['metal']],.009)
roof_plane('Daszek przybudówki', [(194,-27.6),(197.86,-27.6),(197.86,-20.58),(194,-20.58)],
           lambda x,y: 2.65+.08*(x-194), lacquer, c=route)
# Pressed tile pans, staggered lips and rolls. The ridges cast their own shadows.
bm = bmesh.new()
for j in range(16):
    y = -20.29-j*.245
    z = 3.35-(y-wall)*2.77/3.6+.104
    prism(bm, [(y,z),(y,z+.037),(y-.25,z+.208),(y-.25,z+.174)], 'x',178.77,194.23,0)
    for k in range(62):
        x = 178.81+k*.251
        cylinder(bm,(x,y,z+.031),(x,y-.251,z+.201),.038,7,1,.026)
for x in [178.76,194.24]:
    for y in [-28.12,-20.28]:
        beam(bm,(x,y,3.17),(x,-24.2,6.25),.138)
for j in range(45):
    x = 178.7+j*.346
    cylinder(bm,(x,-24.2,6.22),(x+.35,-24.2,6.22),.116,10,0,.104)
part('Przetłoczenia, wiatrownice i gąsiory',bm,[lacquer,tiles[2]])
bm = bmesh.new()
cylinder(bm,(178.75,-20.24,3.09),(194.25,-20.24,3.09),.084,12)
for x in (179.1,193.88):
    path = [(x,-20.24,3.09),(x,-20.24,2.91),(x,-20.49,2.65),(x,-20.49,.24),(x,-20.27,.12)]
    for a,b in zip(path,path[1:]):
        cylinder(bm,a,b,.059,10)
    for z in (.32,1.56,2.5):
        cylinder(bm,(x,-20.49,z),(x,-20.49,z+.048),.074,10,1)
for x in (179.83,193.51):
    cylinder(bm,(x,-24.2,6.2),(x,-24.2,8.36),.033,8,1)
    cylinder(bm,(x-.51,-24.2,8.28),(x+.51,-24.2,8.28),.026,8,1)
    for dx in (-.39,-.15,.15,.39):
        cylinder(bm,(x+dx,-24.2,8.28),(x+dx,-24.2,8.39),.035,8,2)
part('Odwodnienie i maszty',bm,[iron,steel,black])
wire('Przyłącze nad boiskiem',sag((193.51,-24.2,8.34),(PITCH_POLE,PY,8.79),1.01))

bm = bmesh.new()
for x,w in [(191.39,.94),(184.13,1.56),(180.92,1.08)]:
    a,b = x-w/2,x+w/2
    box(bm,a-.055,b+.055,wall,wall+.028,1.04,2.61)
    box(bm,a,b,wall+.026,wall+.069,1.09,2.56,1)
    box(bm,a+.059,b-.059,wall+.068,wall+.08,1.16,2.5,2)
    if w>1:
        box(bm,x-.036,x+.036,wall+.079,wall+.11,1.12,2.54,1)
    box(bm,a-.097,b+.097,wall,wall+.213,1.008,1.067,1)
    for j in range(1,round(w/.14)):
        u = a+w*j/round(w/.14)
        cylinder(bm,(u,-20.47,1.08),(u,-20.47,2.6),.012,7,3)
    for z in (1.34,1.95,2.39):
        box(bm,a-.036,b+.036,-20.48,-20.446,z,z+.025,3)
part('Okna przy placu | kraty i parapety',bm,[edge,M['pvc'],M['glass'],black],.003)
bm = bmesh.new()
box(bm,186.36,187.64,wall,-20.55,.37,2.79,1)
for j in range(10):
    x = 186.44+j*.114
    box(bm,x,x+.11,-20.55,-20.518,.38,2.71,2)
    cylinder(bm,(x,-20.393,.39),(x,-20.393,2.72),.017,8)
for z in [.41,.69,1.93,2.55,2.72]:
    box(bm,186.37,187.64,-20.41,-20.363,z,z+.036)
for x in (186.36,187.59):
    box(bm,x,x+.048,-20.47,-20.37,.38,2.77)
    beam(bm,(x,wall,2.42),(x,-19.52,2.84),.038)
    beam(bm,(x,wall,2.96),(x,-19.35,2.82),.04)
for j in range(21):
    x = 186.05+j*.093
    beam(bm,(x,wall,2.98),(x,-19.31,2.84),.089,3)
for j in range(3):
    box(bm,185.85+.11*j,188.12-.11*j,wall,-18.96-.3*j,.012,.147+.12*j,4)
for x in (188.52,188.95):
    box(bm,x,x+.16,wall,-20.56,2.69,2.87,5)
    for k in range(4):
        box(bm,x+.02,x+.14,-20.553,-20.548,2.71+k*.04,2.73+k*.04,1)
box(bm,187.86,188.09,wall,-20.54,2.52,2.7,6)
box(bm,185.32,185.92,wall,-20.52,2.59,2.85,7)
part('Wejście | stopnie, daszek i krata',bm,[iron,black,M['wood_dark'],lacquer,M['concrete'],white,blue,M['flag_red']],.004)

# Broken base render, exposed masonry at corners and a band of splash staining.
bm = bmesh.new()
for j in range(147):
    x = 179+j*.127
    h = rr.uniform(.17,.33)+.14*sin(j*.32)
    y = -20.46 if x>=194 else -20.59
    prism(bm,[(x,0),(x+.128,0),(x+.128,h),(x+.03,h+.048)],'y',y-.04,y,0)
for x,z,n in [(197.08,.04,4),(197.41,2.42,4),(194.05,.08,4),(180.03,.22,2),(189.9,.13,3)]:
    for j in range(n):
        y = -20.446 if x>=194 else -20.581
        box(bm,x,x+rr.uniform(.12,.25),y-.03,y,z+.092*j,z+.092*j+.08,1+j%2)
part('Ubytki na elewacji przy placu',bm,[M['stone'],burnt[0],burnt[3]])
blocks('Opaska i dojście od drogi', [
    (178,197.93,-20.69,-18.27,-.06,.029),(185.74,188.19,-18.27,-14.45,-.08,.024),
    (174.4,178.97,-20.11,-14.45,-.08,.021),(197.7,198.8,-27.58,-18.27,-.08,.028),
    (174.31,179.1,-15.57,-14.44,-.06,.027,1),
    (190.31,190.87,-17.85,-17.29,0,.032,2)
], [M['pavers'],M['pavers_red'],M['concrete']])
bm = bmesh.new()
for x,y,r in [(190.59,-17.57,.14),(196.73,-16.85,.54)]:
    cylinder(bm,(x,y,0),(x,y,.072),r,32,1)
    cylinder(bm,(x,y,.072),(x,y,.085),r*.82,32)
for x in [174.4,176.63,178.86]:
    box(bm,x-.049,x+.049,-18.53,-18.43,0,1.47,2)
for z in (.09,1.31):
    box(bm,174.4,178.86,-18.52,-18.45,z,z+.064,2)
box(bm,178.35,178.91,-19.78,-19.19,.1,.98)
box(bm,178.31,178.95,-19.8,-19.14,.98,1.055)
for x in (178.38,178.86):
    cylinder(bm,(x-.04,-19.69,.105),(x+.04,-19.69,.105),.107,12)
part('Brama, pojemnik i studzienki',bm,[edge,M['concrete'],M['post_green']])
chainlink('Wjazd na plac',(174.4,-18.48),(178.86,-18.48),1.34,2.23,M['chainlink_green'],False)
chainlink('Sad za przybudówką',(197.65,-20.5),(247,-19.3),1.32,2.55,M['chainlink_green'],False)
for j in range(9):
    tree('Sad koło boiska %d'%j,201+j*4.75,-23.7-1.6*sin(j),2.72,2.09,4220+j,.135)
grass('GrassOrchardEdge',199,244,-19.22,-15.3,36,hmul=1.92,seed=182)


# 00:00–00:25. The pedestrian chicane is open at both ends.
def striped_rail(bm, start, end):
    a,b = Vector((*start,0)),Vector((*end,0))
    u = (b-a).normalized()
    up = Vector((0,0,1))
    for p,d in [(a,u),(b,-u)]:
        for i in range(5):
            cylinder(bm,p+up*i*.18,p+up*(i+1)*.18,.029,9,i%2)
        last = p+up*.9
        for i in range(1,7):
            t = i*pi/12
            q = p+up*(.9+.164*sin(t))+d*(.164-.164*cos(t))
            cylinder(bm,last,q,.029,9)
            last = q
    for z,offset,r in [(1.064,.164,.029),(.54,0,.022)]:
        left,right = a+u*offset+up*z,b-u*offset+up*z
        count = round((right-left).length/.45)*2+1
        for k in range(count):
            cylinder(bm,left.lerp(right,k/count),left.lerp(right,(k+1)/count),r,8,k%2)


bm = bmesh.new()
for x in [173.21,175.71,178.21,180.71,183.21,185.71,188.21,190.71]:
    striped_rail(bm,(x,-6.55),(x+2.42,-6.55))
for x in [193.26,195.76,198.26]:
    striped_rail(bm,(x,-7.98),(x+2.42,-7.98))
for x in (193.04,195.52):
    striped_rail(bm,(x,-6.41),(x,-4.58))
striped_rail(bm,(195.69,-6.55),(198.16,-6.55))
part('Barierki przy boisku',bm,[M['pvc'],M['flag_red']])
blocks('Wejście na boisko',[(193,195.6,-6.48,-4.32,-.05,.061),
    (188.73,189.58,-8.105,-6.45,.05,.067,1),(203.28,204.13,-8.105,-6.45,.05,.067,1)],
    [M['pavers'],M['pavers_red']])
chainlink('Boisko | od sadów',(181.4,-5.75),(192.97,-5.75),1.04,2.9,M['chainlink'],False)
chainlink('Boisko | od wsi',(195.6,-5.75),(249,-5.75),1.04,2.9,M['chainlink'],False)
chainlink('Boisko | poprzecznie',(181.4,-5.75),(181.4,36),1.04,3,M['chainlink'],False)
bm = bmesh.new()
for x in [181.4+2.89*k for k in range(5)]+[195.6+53.4*k/18 for k in range(19)]:
    cylinder(bm,(x,-5.75,0),(x,-5.75,1.17),.043,8)
    cylinder(bm,(x,-5.75,1.17),(x,-5.75,1.2),.047,8,1)
beam(bm,(PITCH_POLE+1.65,PY,.02),(PITCH_POLE,PY,8.86),.168,2)
for z in [7.54,8.27]:
    beam(bm,(PITCH_POLE,PY,z),(PITCH_POLE+.3,PY,z),.107,1)
part('Słupy przy siatce i podpora latarni',bm,[iron,steel,M['pole']])
# The inscriptions are below the legibility limit. Keep the printed layout.
bm = bmesh.new()
for x in (190.09,191.31):
    cylinder(bm,(x,-4.03,0),(x,-4.03,2.12),.037,8)
box(bm,189.86,191.54,-4.113,-4.02,1.29,2.31,1)
box(bm,189.89,191.51,-4.126,-4.11,1.32,2.28,2)
for x,w in [(190,.22),(190.86,.19),(191.18,.21)]:
    box(bm,x,x+w,-4.13,-4.125,2.02,2.19,3)
for j in range(7):
    x = 190+rr.random()*.16
    box(bm,x,191.4-rr.random()*.14,-4.131,-4.125,1.91-j*.059,1.924-j*.059,0)
for x in (190.14,190.77,191.19):
    cylinder(bm,(x,-4.13,1.43),(x,-4.135,1.43),.063,10,4)
part('Tablica boiska',bm,[steel,edge,white,blue,iron])
# Churned sandy volleyball court, net with sag and white binding.
bm = bmesh.new()
rim = [(200.4+9.22*cos(i*pi/40)*rr.uniform(.94,1.04),
        6.8+5.33*sin(i*pi/40)*rr.uniform(.94,1.04)) for i in range(80)]
prism(bm,rim,'z',-.04,.016)
for y in (1.76,11.84):
    cylinder(bm,(200.4,y,.01),(200.4,y,2.57),.048,10,1)
part('Boisko | piasek i słupki',bm,[M['sand'],white])
bm = bmesh.new()
def cord(u,h):
    return (200.4+.065*sin(u*8),1.76+10.08*u,2.38-.36*u*(1-u)-h)
for j in range(10):
    for k in range(14):
        cylinder(bm,cord(k/14,j*.101),cord((k+1)/14,j*.101),.019 if j==0 else .004,5,int(j>0))
for j in range(89):
    cylinder(bm,cord(j/88,0),cord(j/88,.909),.004,5,1)
part('Boisko | siatka do siatkówki',bm,[M['pvc'],steel])
bm = bmesh.new()
for x,d in [(188,-1),(239,1)]:
    for y in (17.5,22.5):
        cylinder(bm,(x,y,0),(x,y,2.04),.055,12)
        cylinder(bm,(x,y,2.04),(x+d*1.41,y,.04),.028,9)
        cylinder(bm,(x,y,.04),(x+d*1.41,y,.04),.028,9)
    cylinder(bm,(x,17.5,2.04),(x,22.5,2.04),.056,12)
    cylinder(bm,(x+d*1.41,17.5,.04),(x+d*1.41,22.5,.04),.03,9)
part('Boisko | dwie bramki',bm,M['pvc'])
grass('GrassPitch',182,244,-5.7,-.33,48,skip=lambda x,y: 192.95<x<195.68,seed=332,hmul=.55)
for j in range(12):
    shrub('Skraj boiska %02d'%j,181.03+sin(j*.8),-2.42+j*3.1,1.46+.33*sin(j),
          (.105,.22,.036),1650,4900+j,squash=1.16)
# Longer line of light greenhouses glimpsed beyond the granary and across the road.
def tunnel(label,x0,x1,y,r,cover):
    sheet,ribs = bmesh.new(),bmesh.new()
    def arch(x):
        return [(x,y+r*cos(j*pi/20),.09+.86*r*sin(j*pi/20)) for j in range(21)]
    last = None
    count = round((x1-x0)/1.66)
    for k in range(count+1):
        row = arch(x0+(x1-x0)*k/count)
        verts = [sheet.verts.new(p) for p in row]
        for j in range(20):
            cylinder(ribs,row[j],row[j+1],.023,6)
            if last:
                sheet.faces.new([last[j],verts[j],verts[j+1],last[j+1]])
        if k in (0,count):
            sheet.faces.new(verts)
            for d in (-1,1):
                u = row[0][0]+(.053 if k else -.053)
                cylinder(ribs,(u,y+d,0),(u,y+d,2.19),.04,7)
                box(ribs,u-.026,u+.026,y+min(d,0),y+max(d,0),.02,2.12,1)
        last = verts
    part(label+' | powłoka',sheet,cover)
    part(label+' | obręcze i wrota',ribs,[M['metal_light'],steel])


tunnel('Tunel za sadem',80.3,103.7,-25.5,3.54,
       noisy('Niebieska folia',(.18,.32,.4),(.58,.73,.77),2,rough=.27))
for j in range(3):
    tunnel('Tunele za drzewem %d'%j,156.3,178.4,14.4+6.46*j,3,film)
for j in range(8):
    shrub('Zarośla przed tunelem %d'%j,75+j*2.35,-20.3+.64*sin(j),1.34+.43*cos(j),
          (.095,.187,.024),1600,3301+j,squash=1.22 if j<4 else .48)
for j in range(8):
    tree('Za bramkami %d'%j,188+j*7.9,37+2*cos(j),4.1+sin(j),3.7+.66*sin(j*2),5510+j)
grass('GrassTunnelBank',70,90,-21.44,-15.31,84,hmul=3.63,seed=530)


# 00:29–01:11. Culvert at the packing shed, apron at the greenhouses,
# long narrow road repairs on the approach to 13.
bm = bmesh.new()
for x in [141.95,142.79]:
    box(bm,x,x+.09,-18.54,-16.32,.004,.19)
for k in range(24):
    a,b = k*pi/12,(k+1)*pi/12
    prism(bm, [(-16.29+r*cos(t),.168+r*sin(t)) for r,t in
               [(.12,a),(.181,a),(.181,b),(.12,b)]], 'x',141.9,142.94)
cylinder(bm,(142.85,-16.29,.168),(142.89,-16.29,.168),.123,24,1)
part('Przepust koło hali',bm,[M['concrete'],edge])
bm = bmesh.new()
for a,b,y,w in [(145,151,-14.39,.71),(132,137,-14.41,.4),(77,94,-14.28,.58),
                (78.7,87.6,-11.86,.61),(61,75,-14.4,.51),(57.1,62,-14.4,.61),
                (-64,-55,-14.33,.75),(-80.4,-77.3,-9.41,1.04)]:
    n = round((b-a)*6)
    pts = [(a+(b-a)*i/n,y+rr.uniform(-.027,.053)) for i in range(n+1)]
    pts += [(x,y+w+rr.uniform(-.054,.019)) for x,_ in pts[::-1]]
    prism(bm,pts,'z',-.056,-.031)
part('Łaty na trasie',bm,M['asphalt_patch'])
bm = bmesh.new()
for x in [152,118.5,74,28.7,-6.9,-55.94,PITCH_POLE]:
    y = -5.97 if x==118.5 else PY
    bracket = -3.36 if x==152 else y
    for d in (-1,1):
        for j in range(3):
            z = 7.24+j*.366
            cylinder(bm,(x,bracket,z),(x+d*.37,bracket,z),.029,7)
            cylinder(bm,(x+d*.33,bracket,z),(x+d*.33,bracket,z+.13),.046,9,1)
            for h in (.06,.11):
                cylinder(bm,(x+d*.33,bracket,z+h),(x+d*.33,bracket,z+h+.023),.068,9,1)
    for k in range(4):
        yy = y+(-.8,-.3,.3,.8)[k]
        loop = sag((x-.54,yy,8.84),(x+.54,yy,8.84),.29,8)
        for a,b in zip(loop,loop[1:]):
            cylinder(bm,a,b,.012,5,2)
part('Izolatory i pętle na słupach',bm,[steel,M['pvc'],black])
# Face of the old shed shows an uneven dark stone foundation and a high vent.
bm = bmesh.new()
for j in range(2):
    x = 38.01
    while x<51.98:
        b = min(52,x+rr.uniform(.24,.56))
        z = .014+j*.16
        top = z+rr.uniform(.137,.17)
        prism(bm,[(x,z),(b-.009,z),(b-.03,top),(x+.03,top+.02)],
              'y',-21.47,rr.uniform(-21.432,-21.407),rr.randrange(3))
        x = b
part('Kamienny fundament przy hydrancie',bm,[M['stone'],roofing[0],roofing[2]])
# The window is near the green cottage, not centred above the tree.
blocks('Ślady odsłoniętej cegły',[(46.18+.184*i+.086*(j%2),46.352+.184*i+.086*(j%2),
       -21.503,-21.475,1.99+.095*j,2.073+.095*j) for j in range(3) for i in range(3-j)],burnt[3])
# 01:15–01:29. Balcony and recessed glazed door on the solar house gable.
casements('Balkon | drzwi i okno',[(1.61,3.54,.9,1.94,'lace'),(2.84,4.21,.86,1.27,'')],
          25,1,'x')
bm = bmesh.new()
box(bm,25,26.14,1.01,3.54,3.33,3.49)
for y in [1.01,3.48]:
    box(bm,25,26.16,y,y+.063,3.49,4.31)
    box(bm,25,26.18,y-.009,y+.072,4.31,4.37,1)
box(bm,26.08,26.16,1.01,3.54,3.49,4.31)
box(bm,26.07,26.18,1,3.55,4.31,4.37,1)
for y in (1.11,3.39):
    beam(bm,(25,y,2.69),(26.06,y,3.34),.091,1)
for y in (-1.9,6.91):
    cylinder(bm,(25.09,y,.03),(25.09,y,3.17),.058,9,1)
    cylinder(bm,(25.09,y,3.17),(25.09,y+(.62 if y>0 else -.62),3.01),.05,9,1)
part('Balkon | płyta, pełna balustrada i wsporniki',bm,[white,edge],.008)
tree('Klon obok numeru 14',31.27,-1.92,4.31,2.72,5019,.148)
for j in range(5):
    shrub('Podszyt klonu %d'%j,29.8+j*.973,-2.62+.23*cos(j),1.08+.22*sin(j),
          (.068,.158,.021),1350,5120+j,squash=1.38)
blocks('Skrzynka koło wjazdu',[(29.17,29.54,-3.76,-3.49,0,.79),
       (29.13,29.58,-3.79,-3.45,.79,.84,1),(29.24,29.46,-3.771,-3.76,.57,.67,2)],
       [M['concrete'],steel,edge],.008)
# Two rows of sloping fibre-cement sheets with overlaps and fixing screws.
bm = bmesh.new()
def sheets(a,b,y,h,run,top,overhang,step):
    pitch = (top-h)/run
    z = h+.021+.06*math.sqrt(1+pitch*pitch)
    for i in range(int((b-a)/.155)):
        x = a+i*.155
        cylinder(bm,(x,y-overhang,z-pitch*overhang),(x,y+run,z+pitch*run),.029,6,0)
    for j in range(1,math.ceil((run+overhang)/step)):
        t = -overhang+j*step
        cylinder(bm,(a,y+t,z+t*pitch),(b,y+t,z+t*pitch),.029,7,1)
        for i in range(int((b-a)/.93)):
            x = a+.93*i
            cylinder(bm,(x,y+t,z+t*pitch),(x,y+t,z+t*pitch+.054),.019,6,2)


for a,b,h in [(-62.91,-55.5,3.2),(-55.5,-21.5,5.2),(-21.5,-14.28,3.2)]:
    sheets(a,b,-.6,h,4.5,8.8,.45,.97)
for a,b,h in [(-103.25,-98.7,3.26),(-98.7,-75.6,5.56),(-75.6,-69.54,3.26)]:
    sheets(a,b,-.63,h,4.6,8.48,.34,.97)
sheets(-55.5,-21.5,-1.25,2.8925,.65,3.25,0,.98)
sheets(-98.7,-75.6,-1.15,2.9792,.52,3.26,0,.98)
part('Szeregowce | fale, zakłady i wkręty',bm,[M['roof'],roofing[1],steel])
# Clamps, coax runs and dark chimney vents break up the two long elevations.
bm = bmesh.new()
for x,z in [(-53.9,4.95),(-38.4,4.9),(-34,2.45),(-24,2.55),
            (-88.62,2.57),(-87.19,2.57),(-84.72,4.24)]:
    y = -.745
    end = 3.32 if z>3 else .47
    wire('Przewód antenowy na szeregowcu',sag((x,-1.04,z),(x+.38,y,z-.32),.14))
    cylinder(bm,(x+.38,y,z-.32),(x+.38,y,end),.012,6)
    box(bm,x+.31,x+.44,y-.024,y+.15,end-.05,end+.105,1)
for x,y in [(-59,3.9),(-51,2.9),(-44.5,3.9),(-37.5,2.9),(-29,3.9),(-22.15,3.9)]:
    for d in (-.144,.144):
        box(bm,x+d-.091,x+d+.091,y-.335,y-.31,9.41,9.63)
    box(bm,x-.38,x+.38,y-.4,y+.4,9.83,9.853,2)
part('Szeregowce | przewody i wyloty kominowe',bm,[edge,M['pvc'],roofing[2]])
for ob in set(scene.objects)-before:
    if route not in ob.users_collection:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        route.objects.link(ob)

