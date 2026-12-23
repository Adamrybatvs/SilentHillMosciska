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


grass('GrassTunnelBank',70,96.5,-21.44,-15.31,84,hmul=3.63,seed=530)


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
shift(['Przepust koło hali'],25.8,.6)
bm = bmesh.new()
for a,b,y,w in [(145,151,-14.39,.71),(132,137,-14.41,.4),(77,94,-14.28,.58)]:
    n = round((b-a)*6)
    pts = [(a+(b-a)*i/n,y+rr.uniform(-.027,.053)) for i in range(n+1)]
    pts += [(x,y+w+rr.uniform(-.054,.019)) for x,_ in pts[::-1]]
    prism(bm,pts,'z',-.056,-.031)
part('Łaty na trasie',bm,M['asphalt_patch'])
bm = bmesh.new()
for x in [FIELD_POLE,118.5,79.05,31.6,-6.9,-50.4,PITCH_POLE,257.8]:   # 79.05 and 31.6 are final, see srodek.py
    y = {79.05:-4.85,31.6:-5.9}.get(x,POLE_Y.get(x,PY))
    bracket = -3.6 if x==FIELD_POLE else y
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
for j in range(5):
    shrub('Podszyt klonu %d'%j,31.9+j*1.35,-2.95+.23*cos(j),1.08+.22*sin(j),
          (.068,.158,.021),1350,5120+j,squash=1.38)
blocks('Skrzynka koło wjazdu',[(30.87,31.24,-3.76,-3.49,0,.79),
       (30.83,31.28,-3.79,-3.45,.79,.84,1),(30.94,31.16,-3.771,-3.76,.57,.67,2)],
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


for a,b,h in [(HX0-.35,HXW,HB),(HXW,HXM,HA),(HXM,HX1+.35,HB)]:
    sheets(a,b,HY0,h,HYM-HY0,HR,.45,.97)
sheets(HXW,HXM,HY0-.65,HG+.25-.55*.65,.65,HG+.25,0,.98)
part('House17Sheets',bm,[M['roof'],roofing[1],steel])            # turned with the house in zachod_uklad.py
bm = bmesh.new()
for a,b,h in [(ZW-.25,ZB,3.26),(ZB,ZA,5.4),(ZA,ZE+.25,3.26)]:
    sheets(a,b,yf,h,4.6,ZR,.34,.97)
sheets(ZB,ZA,yf-.52,2.9792,.52,3.26,0,.98)
part('Zachodni szereg | fale i wkręty',bm,[M['roof'],roofing[1],steel])
# Clamps and coax runs from the dishes.
for name,x0,y,dishes in [('House17Coax',0,HY0,[(HX1-14.7,2.55),(HX1-12.2,4.25),(HX1-32.9,4.4)]),
                         ('Zachodni szereg | przewody',0,yf,[(ZE-27.2,2.3),(ZE-19.4,2.5),(ZE-15.9,4.1)])]:
    bm = bmesh.new()
    for x,z in dishes:
        w = y-.03 if z<3 else y-.12
        end = 3.32 if z>3 else .47
        beam(bm,(x,y-.36,z),(x+.38,w,z-.32),.013)
        cylinder(bm,(x+.38,w,z-.32),(x+.38,w,end),.012,6)
        box(bm,x+.31,x+.44,w-.024,y+.05,end-.05,end+.105,1)
    part(name,bm,[edge,M['pvc']])
for ob in set(scene.objects)-before:
    if route not in ob.users_collection:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        route.objects.link(ob)

