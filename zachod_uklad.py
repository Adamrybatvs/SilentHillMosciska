"""Zachodnia część wsi, od szeregowca nr 17 do sklepu, według trzeciego nagrania.
Uruchamiany na końcu, po luk.py, w układzie z wygiętą drogą.

The older modules were built from single photographs and packed this part too tightly: the shop stood
23 m too close and both terraces square to the road. This file moves what they built to the places read
off the recording and replaces the ground, the fences and the low house by the bus stop."""
uklad = coll('Mościska | układ zachodni')
start_objects = set(scene.objects)
ur = random.Random(1712)
SHOP = move(-23.4,-3)                                            # shop with its yard and the park behind it
bpy.context.view_layer.update()


def shift_objects(objects, rules, default):
    """First rule whose prefix fits decides; None removes the object."""
    seen, used = set(), set()
    for ob in list(objects):
        m = default
        for k,(names,matrix) in enumerate(rules):
            if ob.name.startswith(tuple(names)):
                m = matrix
                used.add(k)
                break
        if m is None:
            bpy.data.objects.remove(ob,do_unlink=True)
        elif callable(m):
            m(ob)
        elif ob.type in ('MESH','CURVE') and ob.location.length < .001:
            if ob.data.name not in seen:
                seen.add(ob.data.name)
                ob.data.transform(m)
        elif ob.parent is None:
            ob.matrix_basis = m@ob.matrix_basis
    for k,(names,_) in enumerate(rules):
        if k not in used:
            raise RuntimeError('Rule without objects: '+names[0])


def split(test, first, second):
    """One mesh holding two buildings: the vertices go with the building they belong to."""
    def run(ob):
        for v in ob.data.vertices:
            v.co = (first if test(v.co) else second)@v.co
    return run


# ------------------------------------------------------------------ terraces, turned away from the road
place(['House17','W17','cut_W17','Fence17','FlagPole','FlagWhite','FlagRed','Shrub17','Thuja17','Grass17Garden','Boczne wejście nr 17',
       'Okno nad wejściem','Wejście | murki','Okienka na szczycie','Skrzynka przy siedemnastce','Krzewy przy siedemnastce'],
      turn((HX1,HY0),(HX1,.1),-7.4))
GREEN = turn((ZE,yf),(-62.2,3.6),-4.2)
place(['Zachodni szereg','Daszek nad parterem','Ceglaste obramowania','Klimatyzator na piętrze','Siatka zachodnia','Czerwone słupki',
       'Ligustr ','Skrzynki przy płocie','Hydrant w kwietniku','Doniczki i rabaty','Szczyt nad ogrodem','Grafitowe anteny',
       'Antena od podwórza','Girlanda pod okapem','Jasny grys','Powrót siatki','Ogródek | kamienie','Daszek z poliwęglanu','Bukszpan',
       'Złoty krzew','Zieleń na narożniku','Skrzynki z pelargoniami','Wiatraczek i gąski'],GREEN,
      (-120,-50,-60,60))                                         # not the box edging of the stone house or the privet by the tractor
place(['Srebrne auto na podwórzu','Garaże w głębi','Okienka warsztatu','Drzwi i drewniane podpory','Drewno pod wiatą'], move(8.6,3))
place(['Kombi przy fladze'], turn((-60.34,-6.72),(-51,-2.7),-112))
place(['Kombi przy rabacie'], turn((-74.21,-6.72),(-66.4,-2.6),6))

# ------------------------------------------------------------------ meadow side and the bus stop
# Trees that hid the roofs, the factory wall and the shelter; the recording shows open sky there.
drop(['Roadside canopy 00','Roadside canopy 01','Roadside canopy 03','Roadside canopy 04','Zadrzewienie skraju 3',
      'Zadrzewienie skraju 6','Zadrzewienie skraju 8','TreeS6','TreeS7','BgTree0'])
place(['Brzoza przy trawniku'], move(6.7,.9))
place(['Szpaler '], move(-1,-1.4),(-70,-30,-40,0))           # not the row at number 21
STOP = move(-5.5,-1.4)
drop(['Dojazd od szarego segmentu','Wjazd do garaży','Przystanek | dojście','Pobielone kamienie i przepust'])
place(['Przystanek | ','Podszyt przy wiacie','Krzewy przy rowie'], STOP)
place(['Samochód przy zatoce'], turn((-93.4,-14.94),(-102.1,-17.1),9))
place(['Auto za przystankiem'], turn((-105,-20.4),(-121.8,-27.1),-34))

# ------------------------------------------------------------------ what sklep.py built
B_OLD, B_NEW = (-111.12,2.28), (-113.4,8.1)
stonework('Blok | szczyt',[(-111.12,-111.075,2.3,11.65,.55,5.57)],noisy('Beżowy szczyt bloku',(.44,.36,.27),(.60,.51,.39),4))
stonework('Blok | ceglasty cokół',[(-111.12,-111.03,2.24,11.69,0,.56),(-122.46,-111.12,2.2,2.24,0,.56)],
          noisy('Ceglasty cokół bloku',(.36,.13,.075),(.52,.22,.14),5))
block = {ob for ob in scene.objects if ob.name.startswith(('Blok | szczyt','Blok | ceglasty'))}
BLOCK = turn(B_OLD,B_NEW,-3.5,(1.305,.92,1.1))
TWIN = turn((-128.6,6.8),(-139.3,8.3),-2.7,(1.228,1.02,.9))
WALL_C, WALL_N = (-113.6,-35.46), (-142.6,-38.3)                  # corner of the factory wall
LANE = turn((-111.2,-41),(-134.4,-40.6),40)
TREE_AT = {0:(-142.3,-35.4),1:(-155,-35.2),2:(-161.8,-35.6)}
TREE_WAS = {0:(-116,-34),1:(-124,-34),2:(-136,-34)}


def shop_tree(ob):
    k = int(ob.name.split('Drzewa przy sklepie ')[1].split('_')[0].split('.')[0])
    m = turn(TREE_WAS[k],TREE_AT[k],0) if k in TREE_AT else SHOP
    if ob.location.length < .001:
        ob.data.transform(m)
    else:
        ob.matrix_basis = m@ob.matrix_basis


shift_objects(set(shop_objects)|block,[
    (['Dojazd obok przystanku','Płyty na rynsztoku','Kamienie przy posesji','Parterowy bliźniak','Okna niskiego domu','Kominy i cokół',
      'Drewniany płotek','Spust','Ogródek za przystankiem','Wąski podjazd','Wjazd do warsztatów','Ogród bloku','Słupki i beczka',
      'Pod siatką','Słupek przy bliźniaku','Hydranty','Rozwidlenie','Srebrny sedan przy płocie','Pobocze drogi polnej',
      'Siatka czerwonego domu','Siatka boczna czerwonego','Tory do bramy','Żółta skrzynka','Plac przy łuku','Łaty przed łukiem',
      'Zbiorniki za murem','Drzewa przy sklepie 3','Drzewa przy sklepie 4','Drzewa przy sklepie 5','Drzewa przy sklepie 14',
      'Drzewa przy polnej drodze 0','Drzewa przy polnej drodze 1','Drzewa przy polnej drodze 3','Podpory przy łuku','Przewód do sklepu','Przewód za zakręt','Przyłącze sklepu','Głaz i kępy'],None),
    (['Wiata | cokół','Blaszak za przystankiem'],STOP),
    (['Komórka z desek'],move(-6,-9)),
    (['Blok','Cokół bloku','Rynny bloku','Drabina dachowa bloku'],BLOCK),
    (['Tuja przed blokiem','Krzew bordowy bloku','Krzewy bloku'],turn((-116.8,2.28),(-120.8,8.6),-3.5)),
    (['Wejście od szczytu','Zielony balkon','Drzwi balkonowe'],GREEN@move(ZW+103)),
    (['Stare garaże'],move(4.2,6)),
    (['Czerwona hala'],move(6,12)),
    (['Wrota warsztatów'],split(lambda p: p.y < 25,move(4.2,6),move(6,12))),
    (['Stodoła obok wjazdu','Pokrycie stodoły'],move(-.5,9)),
    (['Biały samochód dostawczy'],move(.7,5.2)),
    (['Bliźniak | część','Dach | część','Okna | część','Okienko szczytowe','Kominy bliźniaka','Kalenice, fale','Fotowoltaika',
      'Skrzynki kwiatowe bliźniaka','Girlanda bliźniaka'],TWIN),
    (['Kute przęsła','Baner na bramie bliźniaka','Białe łabędzie','Ogródek kremowego domu'],turn((-124.05,3.85),(-135.8,4.3),-1.8,(.88,1,1))),
    (['Ogródek szarego domu'],turn((-142.2,3.85),(-156.2,3.7),0)),
    (['Jabłoń przy bliźniaku'],move(-18,1.9)),
    # narrower than built: the drive between it and the house keeps 3 m for Młody and the dog
    (['Żywopłot przy bramie'],turn((-123.75,0),(-134.72,.95),0,(.72,1,1))),
    (['Brzoza za bramą bliźniaka'],move(-8,4.2)),
    (['Świerk za bliźniakiem'],move(-10,4)),
    (['Szopka za bliźniakiem'],move(-9,4)),
    (['Drzewko przy bloku'],move(-8.6,3)),
    (['Podjazd za bramą bliźniaka'],move(-11.85,.5)),
    (['Hala za murem','Dach hali'],move(-29,-2.9)),
    (['Mur i brama zakładu'],split(lambda p: p.y > -35.8 and p.x < -113.5 or p.x < -114,turn(WALL_C,WALL_N,0),turn(WALL_C,WALL_N,39.6))),
    (['Płot z poziomych desek','Ciemna szopa','Dach ciemnej szopy','Zarośla przy polnej','Drzewa przy polnej drodze','Auto na bocznej drodze'],LANE),
    (['Świerki za domem'],move(-6,-5.5)),
    (['Furgon przy murze'],move(-33.5,-2.6)),
    (['Brzoza przy sklepie'],move(-40.6,-1.2)),
    (['Drzewa przy sklepie '],shop_tree)],SHOP)

# ------------------------------------------------------------------ what luk.py built stays with the curve
shift_objects(curve_objects,[
    (['Wjazd między 20 i 21','Podpora latarni na łuku'],None),
    (['Srebrne auto przy przyczepie'],turn((-145.08,10.5),(-163.3,7.3),-14)),
    (['Przyczepa kempingowa'],move(-17.6,-3.0)),
    (['Blaszany garaż','Brama garażu'],move(-17.5,-1))],move(-23.4))


# ------------------------------------------------------------------ helpers for the new ground
def edge_s(x):
    """Southern edge of the asphalt."""
    return ROAD_Y0-float(south_widening(x))


def inside(poly, x, y):
    hit = False
    for (ax,ay),(bx,by) in zip(poly,poly[1:]+poly[:1]):
        if (ay > y) != (by > y) and x < (bx-ax)*(y-ay)/(by-ay)+ax:
            hit = not hit
    return hit


def ragged(poly, amp=.13, step=.7):
    """Breaks long edges of a drive into an uneven line."""
    out = []
    for (ax,ay),(bx,by) in zip(poly,poly[1:]+poly[:1]):
        d = math.hypot(bx-ax,by-ay)
        n = max(1,round(d/step))
        nx, ny = -(by-ay)/d, (bx-ax)/d
        for k in range(n):
            t, o = k/n, (ur.uniform(-amp,amp) if k else 0)
            out.append((ax+(bx-ax)*t+nx*o,ay+(by-ay)*t+ny*o))
    return out


dark = pbr('Ciemny szuter','rough_concrete',tint=(.47,.42,.38),scale_mul=.8,dirt=.5) if MANIFEST else M['sand']
trodden = pbr('Ubity szuter placu','rough_concrete',tint=(.66,.575,.495),scale_mul=.8,dirt=.6) if MANIFEST else M['sand']
drive = pbr('Szuter dojazdów','rough_concrete',tint=(.58,.515,.44),scale_mul=.75,dirt=.5) if MANIFEST else M['sand']
ground = []


def surface(name, poly, mat, z=.018, amp=.13, chips=0):
    ground.append(poly)
    outline = ragged(poly,amp) if amp else poly
    pad(name,outline,mat,z)
    if amp:                                                       # loose edge running out under the grass and over the asphalt
        turning = sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(outline,outline[1:]+outline[:1]))
        side = 1 if turning > 0 else -1
        bm, inner, outer = bmesh.new(), [], []
        for before_,here,after in zip(outline[-1:]+outline[:-1],outline,outline[1:]+outline[:1]):
            u, v = after[0]-before_[0], after[1]-before_[1]
            d = math.hypot(u,v)
            w = ur.uniform(.24,.42)
            inner.append(bm.verts.new((*here,z)))
            outer.append(bm.verts.new((here[0]+side*v/d*w,here[1]-side*u/d*w,-.052)))
        n = len(outline)
        for k in range(n):
            quad = [inner[k],outer[k],outer[(k+1)%n],inner[(k+1)%n]]
            bm.faces.new(quad if side > 0 else quad[::-1])
        make_obj(name+' | brzeg',bm,mat,c=uklad,recalc=False)     # an open strip: keep its own facing
    if chips:
        bm = bmesh.new()
        x0, x1 = min(p[0] for p in poly), max(p[0] for p in poly)
        y0, y1 = min(p[1] for p in poly), max(p[1] for p in poly)
        while chips:
            x, y = ur.uniform(x0,x1), ur.uniform(y0,y1)
            if inside(poly,x,y):
                s = ur.uniform(.008,.03)
                stones(bm,x,y,z+.003,s,s*.75,s*.3,ur.randrange(3))
                chips -= 1
        detail(name+' | kamyki',bm,[dark,M['stone'],trodden])


def sow(name, poly, density, hmul, seed, flowers=None):
    grass(name,min(p[0] for p in poly),max(p[0] for p in poly),min(p[1] for p in poly),max(p[1] for p in poly),density,
          skip=lambda x,y: not inside(poly,x,y) or any(inside(g,x,y) for g in ground),seed=seed,hmul=hmul,flowers=flowers)


def on_line(pts, step):
    """Points every `step` metres along a broken line, with the direction there."""
    for (ax,ay),(bx,by) in zip(pts,pts[1:]):
        d = math.hypot(bx-ax,by-ay)
        n = max(1,round(d/step))
        for k in range(n):
            yield ax+(bx-ax)*k/n, ay+(by-ay)*k/n, (bx-ax)/d, (by-ay)/d, d/n


def pickets(name, pts, mats, h=.92):
    bm = bmesh.new()
    for x,y,u,v,_ in on_line(pts,.155):
        w, t = .043, .011
        low = [(x-u*w-v*t,y-v*w+u*t),(x+u*w-v*t,y+v*w+u*t),(x+u*w+v*t,y+v*w-u*t),(x-u*w+v*t,y-v*w-u*t)]
        prism(bm,low,'z',.06,h+ur.uniform(-.02,.02))
    for (ax,ay),(bx,by) in zip(pts,pts[1:]):
        for z in (.26,.70):
            beam(bm,(ax,ay-.035,z),(bx,by-.035,z),.05)
    for x,y,_,_,_ in list(on_line(pts,2.2))+[(*pts[-1],0,0,0)]:
        box(bm,x-.045,x+.045,y-.1,y-.01,0,h+.04,1)
    detail(name,bm,mats)


def mesh_fence(name, pts, h, posts=None, every=2.4):
    for k,(a,b) in enumerate(zip(pts,pts[1:])):
        n = f'{name} {k}'
        chainlink(n,a,b,h,every,mesh_mat=M['chainlink_green'],kerb=False)
        if posts:
            bpy.data.objects[n+'_posts'].data.materials[0] = posts



# ------------------------------------------------------------------ drives and yards, north side
house17 = [(-17.6,.1),(-54.6,4.9),(-53.4,13.9),(-16.4,9.1)]
house_z = [(-62.2,3.6),(-99.4,6.4),(-98.7,15.6),(-61.5,12.8)]
houses = [house17,house_z]
ground += houses
surface('Zjazd obok zaułka',[(-21.5,-8.4),(-19.6,-6.4),(-17.9,-4.7),(-14.5,-5.1),(-12.55,-5.4),(-12.55,-8.4)],drive,.016,chips=420)
surface('Podwórze | wjazd',[(-44.5,-8.4),(-46.8,-5.8),(-49.6,-4.3),(-52.6,-1.9),(-54.9,2.2),(-55.7,5.2),(-54.6,13.4),(-41,15.6),(-41,17.2),
         (-54.7,17.2),(-54.7,22.7),(-65.4,22.7),(-65.4,14.1),(-59.4,14.1),(-59.9,7.5),(-60.5,.4),(-60.4,-3.2),(-61.6,-8.4)],dark,.016,chips=900)
surface('Podwórze | koleiny',[(-55.9,-8.35),(-58.9,-8.35),(-59.1,-2),(-58.3,6),(-57.6,13.6),(-55.9,13.6),(-56.6,6),(-56.9,-2)],dust,.021,.16)
surface('Zatoka przy szeregowcu',[(-61.5,-8.4),(-63.2,-5.3),(-63.4,-3.2),(-64.6,-.5),(-70,-.15),(-72.6,-.6),(-74.2,-2.6),(-73.2,-5.9),(-77.5,-8.4)],
        dark,.017,.22,chips=700)
surface('Wjazd do warsztatów',[(-95.9,-8.4),(-98.2,-6.9),(-102.9,-5.0),(-104.1,-2.5),(-103.7,3.7),(-103.4,10.6),(-103.4,18),(-96,20.6),(-92,21),(-92,25),
         (-103,31),(-106.6,26.4),(-118.5,26.4),(-114.5,19),(-110.7,9.5),(-110.2,1.0),(-111.3,-4.2),(-113.2,-6.4),(-115.3,-7.1),(-120.5,-7.6),(-122,-8.4)],
        dark,.018,chips=900)
surface('Podjazd do bliźniaka',[(-141.3,-8.4),(-135.2,-8.4),(-136.3,-5.6),(-136.7,-3.4),(-139.2,-3.4),(-139.7,-5.4)],drive,.018,.18,chips=260)
for k,(a,b) in enumerate([(-136.7,-136.3),(-138.6,-138.2)]):
    surface('Tory do bramy bliźniaka %d'%k,[(a-.35,-3.6),(a+.33,-3.6),(b+.33,4.4),(b-.35,4.4)],drive,.017,.07)
lip = [(-s/2,road_y(s/2,3.13)) for s in range(325,336)]
surface('Wjazd między 20 i 21',lip+[(-167.6,8.4),(-167,17.3),(-160.2,17.3),(-160.6,8),(-161.9,5.2)],drive,.014,0,chips=420)

# ------------------------------------------------------------------ south side
surface('Dojazd do garaży',[(-44.6,-14.45),(-52.1,edge_s(-52)),(-52.0,-19.8),(-53.7,-22.3),(-55.9,-27),(-56.4,-33.8),(-61.3,-34.4),(-61.3,-39),(-46,-39),
         (-46,-36.9),(-52.6,-36.6),(-52.9,-27),(-51.3,-22.2),(-47.6,-20.6),(-45.6,-17.6)],dark,.016,.17,chips=700)
path = [(-84.9,-21.3),(-87.4,-21.3),(-87.8,-17.3),(-90.7,-17.3),(-90.8,edge_s(-90.8)),(-83.2,edge_s(-83.2)),(-84.6,-17.4)]
ground.append([(-90.4,-24.7),(-85.2,-24.7),(-85.2,-21.2),(-90.4,-21.2)])
stonework('Przystanek | płyta',[(-90.36,-85.22,-24.69,-21.2,-.04,.077)],[apron])
surface('Przystanek | chodnik z kostki',path,M['pavers'],.043,0)
surface('Dojazd przy wiacie',[(-90.9,edge_s(-90.9)),(-96.4,edge_s(-96.4)),(-96.5,-18.6),(-96.1,-22.4),(-95.4,-27.4),(-94.3,-29.2),(-93.0,-38.6),(-90.9,-39),
         (-91.6,-25.2),(-90.45,-21.15),(-87.5,-21.15),(-87.85,-17.35),(-90.8,-17.35)],drive,.034,.1,chips=700)
curve_s = [(-s,road_y(s,-3.12)) for s in range(139,171,2)]
surface('Plac przy sklepie',[(-104.5,edge_s(-104.5)+.3),(-108,-15.6),(-113,-14.5),(-125,-14.47),(-137,-14.47)]+curve_s+[
         (-177.4,2.2),(-181.9,1.2),(-180.9,-6.6),(-180,-8.4),(-169.3,-8.7),(-169.2,-14),(-161,-13.4),(-158.5,-12.9),(-151.2,-12.9),(-144,-14.3),
         (-141.4,-15.8),(-139.9,-18.2),(-141.7,-21.6),(-148.2,-23.4),(-154.5,-26.2),(-162,-28.8),(-172,-29.6),(-184.5,-30),(-184.5,-33.6),(-172,-33.4),
         (-160,-33.2),(-147,-33),(-141.2,-34.2),(-137.6,-37.9),(-126.5,-51.2),(-112,-68.5),(-101,-82),(-96.5,-79),(-107.6,-65),(-122.3,-47),
         (-131.9,-35),(-132.8,-29),(-131.9,-26.4),(-128,-23.7),(-123.1,-22),(-121.3,-22.3),(-115.7,-21.8),(-109.5,-20.2),(-104.8,-19.2)],
        trodden,.02,.16,chips=2600)
for k,poly in enumerate([[(-112,-15.6),(-121,-15.2),(-131,-15.3),(-139,-16.6),(-135,-18.3),(-124,-17.4),(-114,-17.6)],
                         [(-136,-22),(-141,-24.5),(-146,-28),(-141,-31),(-136.5,-34),(-134.8,-29)],
                         [(-152,-28.8),(-165,-31),(-176,-31.4),(-176,-32.6),(-160,-32),(-150,-31)]]):
    surface('Ciemniejszy szuter na placu %d'%k,poly,dark,.0215,.35)

# ------------------------------------------------------------------ repairs in the asphalt
bm = bmesh.new()
def repair(outline, amp=.045):
    prism(bm,ragged(outline,amp,.3),'z',-.075,-.033)
repair([(-50,-14.4),(-56.6,-14.4),(-70.5,-14.42),(-70.4,-12.3),(-63.4,-12.25),(-63.4,-13.0),(-50.3,-13.05)])
repair([(-77,-9.95),(-81.6,-9.85),(-81.4,-8.7),(-76.9,-8.75)])
repair([(-91,-12.1),(-96.2,-11.9),(-96,-11.45),(-101,-11.5),(-101,-10.9),(-106.4,-10.9),(-107.4,-9.0),(-98.3,-9.0),(-98.2,-10.1),(-91,-10.3)])
repair([(-134,-8.95),(-138.2,-8.9),(-138,-8.2),(-134.2,-8.2)])
detail('Łaty na zachodzie',bm,M['asphalt_patch'])

# Low edge of paving bricks on the south side, broken where drives cross it.
bm = bmesh.new()
line_s = lambda a,b: [(a+(b-a)*k/24,edge_s(a+(b-a)*k/24)-.09) for k in range(25)]
for pts in (line_s(-10,-32),line_s(-37.6,-44.4),line_s(-52.3,-82.9),line_s(-90.9,-93.1),line_s(-96.3,-104.5)+[(-109.5,-20.25),(-115.4,-21.75)]):
    for x,y,u,v,d in on_line(pts,.45):
        a, w = d*.47, .085
        o = ur.uniform(-.012,.012)
        prism(bm,[(x-v*w,y+u*w+o),(x+u*2*a-v*w,y+v*2*a+u*w+o),(x+u*2*a+v*w,y+v*2*a-u*w+o),(x+v*w,y-u*w+o)],'z',-.09,.012+ur.random()*.012)
detail('Obrzeża trawnika',bm,M['concrete'])
bm = bmesh.new()
for x in (-93.7,-95.4):
    y = edge_s(x)-.1
    box(bm,x-.36,x+.36,y-.42,y+.5,-.03,.026)
detail('Płyty na rynsztoku',bm,noisy('Zardzewiała krata',(.06,.045,.036),(.16,.105,.07),7,rough=.85))
bm = bmesh.new()
for x,y in [(-91.2,-21.9),(-91.4,-18.3),(-96.1,-22.5),(-96.5,-19.2)]:
    ball = bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1)['verts']
    a = ur.uniform(0,pi)
    for v in ball:
        k = 1+.13*sin(v.co.x*3.1+x)+.1*cos(v.co.y*4.3+y)+ur.uniform(-.035,.035)
        px, py = v.co.x*.42*k, v.co.y*.27*k
        v.co = (x+px*cos(a)-py*sin(a),y+px*sin(a)+py*cos(a),max(-.03,.13+v.co.z*.22*k))
make_obj('Pobielone kamienie',bm,white,c=uklad,recalc=False)

# ------------------------------------------------------------------ low house behind the bus stop
pink = noisy('Różowawy tynk',(.56,.47,.45),(.80,.71,.68),2.6,rough=.9,bump=.2)
before = set(scene.objects)
flat('Parterowiec | część różowa',-8.25,0,-8.9,0,3.42,pink)
flat('Parterowiec | część szara',-16.5,-8.25,-8.9,0,3.42,M['render_grey'])
casements('Parterowiec | okna',[(-1.75,.95,1.65,1.35,'lace'),(-6.95,.95,1.5,1.35,'lace'),(-10.1,.95,1.65,1.35,'brown'),(-14.6,.95,1.65,1.35,'brown')],0)
stonework('Parterowiec | cokół, opierzenie i kominy',[(-16.52,.02,-8.92,.03,0,.24,0),(-16.72,.22,.12,.2,3.38,3.62,1),(.16,.22,-9,.2,3.38,3.62,1),
    (-3.5,-2.7,-5.1,-4.4,3.4,4.85,2),(-3.58,-2.62,-5.18,-4.32,4.85,4.93,2),(-12.4,-11.6,-5.1,-4.4,3.4,4.45,0),
    (-6.9,-2.5,.42,.72,.37,.43,3),(-6.6,-6.5,.46,.68,0,.37,3),(-2.9,-2.8,.46,.68,0,.37,3)],[M['stone'],brown,M['metal'],M['wood_dark']])
plumbing('Parterowiec | rura spustowa',[(.055,[(-.1,.2,3.4),(-.1,.08,3.2),(-.1,.08,.12),(-.1,.3,.05)])],brown)
bm = bmesh.new()
dish(bm,0,0,2.95,.42,-.5)
bmesh.ops.transform(bm,verts=bm.verts[:],matrix=Matrix.Translation((.02,-1.6,0))@Matrix.Rotation(pi/2,4,'Z'))
detail('Parterowiec | antena',bm,tin)
bpy.context.view_layer.update()
shift_objects(set(scene.objects)-before,[],turn((0,0),(-95,-28.7),8.4))
houses.append([(-95,-28.7),(-111.3,-31.1),(-110,-39.9),(-93.7,-37.5)])
ground.append(houses[-1])
fence_paint = [M['frame_brown'],wood]
pickets('Sztachety przy krzewach',[(-98.9,-27.5),(-100.4,-27.0)],fence_paint,1.02)
pickets('Sztachety przed parterowcem',[(-103.4,-27.2),(-114.4,-28.1),(-114.3,-33.5)],fence_paint)
pickets('Sztachety za podjazdem',[(-118.7,-28.1),(-120.5,-28.8)],fence_paint)
for j,(x,y,r,sq) in enumerate([(-100.9,-25.7,1.25,1.05),(-102.3,-25.0,1.12,1.2),(-100.2,-24.8,.95,.95),
                              (-104.3,-25.7,1.08,1.12),(-103.7,-24.8,.85,1.0)]):
    shrub('Duży krzew przed parterowcem %d'%j,x,y,r,(.17,.36,.045),2300,5300+j,squash=sq)
for j,(x,r,fl) in enumerate([(-105.4,.62,None),(-107.6,.5,((.62,.55,.22),.2)),(-110.1,.62,((.55,.08,.13),.3)),(-112.8,.6,((.6,.1,.2),.35))]):
    shrub('Ogródek przed parterowcem %d'%j,x,-28.9,r,(.13,.27,.045),1200,5310+j,flower=fl)
for k,x in enumerate((-116.3,-117.9)):
    surface('Wąski podjazd %d'%k,[(x-.3,-21.95),(x+.3,-21.95),(x+.45,-30),(x+.2,-42),(x-.3,-42),(x-.15,-30)],drive,.015,.08)
surface('Wydeptana ścieżka',[(-109.4,-20.3),(-109.8,-20.4),(-106,-24.4),(-104.2,-27),(-103.9,-26.8),(-105.6,-24.2)],dust,.012,.05)
for j,(x,y,h,r) in enumerate([(-124.5,-38.5,8.6,3.6),(-118.8,-45.5,8.2,3.4)]):
    lobed('Klon za parterowcem %d'%j,x,y,h,r,5320+j,(.20,.38,.05),5200,1.4,.2,6,(.18,.3))

# ------------------------------------------------------------------ meadow between the birch and the bus stop
mesh_fence('Siatka przy szpalerze',[(-53.9,-22.3),(-62.6,-25.0)],1.3,redframe)
bm = bmesh.new()
for x,y in [(-50.9,-22.25),(-52.0,-22.2),(-53.9,-22.3)]:
    box(bm,x-.045,x+.045,y-.045,y+.045,0,1.75)
box(bm,-52,-50.9,-22.26,-22.2,1.66,1.72)
detail('Zardzewiałe słupki furtki',bm,redframe)
for j,(x,y,h,r) in enumerate([(-69.5,-37,7.2,2.3),(-73.2,-31.5,6.6,2.1),(-79.8,-29.6,7.4,2.3),(-83.4,-31.0,6.8,2.2),(-65.8,-40.5,7.8,2.5),(-88.9,-31.2,7.0,2.6)]):
    lobed('Olcha przy łące %d'%j,x,y,h,r,5340+j,(.15,.31,.05),3900,.7,.12,6,(.15,.25))

# ------------------------------------------------------------------ poles, wires, hydrants
drop(['Wire%d_'%k for k in range(4)])
top = lambda x: (x,POLE_Y.get(x,PY)+float(bend(x,POLE_Y.get(x,PY))))
west_poles = [top(x) for x in POLES[:5]]
for si,((xa,ya),(xb,yb)) in enumerate(zip(west_poles,west_poles[1:])):
    for k,oy in enumerate((-.8,-.3,.3,.8)):
        wire(f'Wire{si}_{k}',sag((xa,ya+oy,8.85),(xb,yb+oy,8.85),.012*math.hypot(xb-xa,yb-ya)))
bm = bmesh.new()
beam(bm,(-131.3,4.9,0),(-132.7,3.0,8.78),.17)
for x,y in west_poles[:4]:
    beam(bm,(x+.9,y+2.0,0),(x,y,8.8),.16)
fx, fly = -147.8, -19.6
beam(bm,(fx,fly,0),(fx,fly,9),.17)
beam(bm,(fx+.9,fly+2.6,0),(fx,fly,8.78),.17)
beam(bm,(fx,fly,8.91),(fx+.6,fly+.8,9.43),.061)
box(bm,fx+.45,fx+.95,fly+.72,fly+.94,9.34,9.51,1)
box(bm,fx+.62,fx+.9,fly+2.36,fly+2.38,1.1,1.5,1)
detail('Podpory słupów na zachodzie',bm,[M['pole'],white])
wire('Przewód do sklepu',sag((-132.7,3.0,8.74),(fx,fly,8.83),.54))
wire('Przyłącze sklepu',sag((fx,fly,8.83),(-174.68,-9.33,5.82),.62))
bm = bmesh.new()
x, y = -127.4, -2.7
box(bm,x-.33,x+.33,y-.3,y+.3,0,.04,3)
cylinder(bm,(x,y,0),(x,y,1.1),.085,14,0)
cylinder(bm,(x-.2,y,.93),(x+.2,y,.93),.066,10,0)
cylinder(bm,(x,y,1.1),(x,y,1.22),.12,14,0,r1=.04)
for x,y in [(-127.6,-1.4),(-158,2.7)]:                             # blue and white marker posts
    box(bm,x-.06,x+.06,y-.05,y+.05,0,.66,2)
    box(bm,x-.065,x+.065,y-.055,y+.055,.42,.6,4)
x, y = -144.5, -18.6                                                # green street pump
cylinder(bm,(x,y,0),(x,y,.05),.42,16,3)
cylinder(bm,(x,y,.05),(x,y,1.12),.09,14,1)
cylinder(bm,(x,y,1.12),(x,y,1.3),.115,14,1,r1=.05)
cylinder(bm,(x,y,.86),(x+.27,y+.05,.78),.04,9,1)
beam(bm,(x,y,1.25),(x-.42,y,1.12),.035,1)
detail('Hydranty i pompa',bm,[M['flag_red'],M['post_green'],blue,M['concrete'],white])

# ------------------------------------------------------------------ gardens and trees north of the road
posts = [(-135.4,4.3),(-132.3,3.7),(-128.8,3.9),(-125.4,4.0),(-122,4.6),(-118.4,5.1),(-114,5.6),(-111.3,5.5),(-111.2,8.0)]
mesh_fence('Ogród bloku',posts[1:],1.1)
bm = bmesh.new()
for x,y,_,_,_ in list(on_line(posts,2.6))+[(*posts[-1],0,0,0)]:
    box(bm,x-.06,x+.06,y-.06,y+.06,0,1.34+ur.uniform(-.06,.06))
x, y = -128.6, 5.3
cylinder(bm,(x,y,0),(x,y,.82),.26,16,1)
cylinder(bm,(x,y,.28),(x,y,.54),.266,16,2)
detail('Betonowe słupki i beczka przy bloku',bm,[M['pole'],slate,white])
shrub('Bez przy narożniku bloku',-116.2,6.6,1.15,(.22,.42,.05),2300,5360,squash=1.3)
mesh_fence('Siatka czerwonego domu',[(-156.6,3.7),(-148.0,3.9)],1.15)
mesh_fence('Siatka boczna czerwonego',[(-156.6,3.7),(-157.4,14.5)],1.15)
lobed('Kasztan przy zakręcie',-148.4,-2.7,6.3,2.25,5370,(.21,.40,.05),5600,1.35,.13,6,(.2,.32))
bm = bmesh.new()
stones(bm,-95.3,1.1,.24,.62,.4,.42)
stones(bm,-95.9,-1.9,.08,.27,.2,.18)
for x,y in [(-161.1,1.9),(-160.6,2.2),(-160.9,1.5),(-161.6,1.7)]:
    stones(bm,x,y,.07,.24,.17,.15)
detail('Kamienie na trawnikach',bm,M['stone'])
for j,(x,y,r,col,sq) in enumerate([(-100.3,-6.0,.62,(.30,.36,.21),.8),(-99.5,-5.4,.42,(.30,.36,.21),.8),(-95.0,.1,.4,(.27,.33,.2),1.1),
                                    (-99.0,3.0,.62,(.08,.2,.035),.8),(-98.0,3.7,.78,(.2,.24,.04),1.05)]):
    shrub('Kępy przy szeregowcu %d'%j,x,y,r,col,1300,5380+j,squash=sq)
lobed('Kulista wierzba',-85.4,2.6,2.05,.85,5390,(.2,.38,.05),2300,.75,.07,5,(.08,.13))
for s in range(170,177):                                            # the hedge starts right behind the pole
    x, y = road_point(s,6.7)
    thuja('Żywopłot przy łuku %d'%s,x,y,2.1+.15*sin(s*4),.75,1300,5400+s)
rail = [road_point(169.6+j*.75,5.9) for j in range(10)]
bm = bmesh.new()
for a,b in zip(rail,rail[1:]):
    box(bm,a[0]-.06,a[0]+.06,a[1]-.06,a[1]+.06,0,1.02)
    for z in (.19,.48,.8):
        beam(bm,(*a,z),(*b,z),.12)
detail('Ciemne deski za wjazdem',bm,edge)

# ------------------------------------------------------------------ factory: two silver silos behind the hall
bm = bmesh.new()
for x,y in [(-172.5,-71),(-167.8,-74.5)]:
    cylinder(bm,(x,y,1.5),(x,y,15.5),2.15,40)
    cylinder(bm,(x,y,15.5),(x,y,17.2),2.2,40,r1=.3)
    cylinder(bm,(x,y,0),(x,y,1.5),1.6,24,1)
    for j in range(12):
        cylinder(bm,(x,y,1.6+j*1.2),(x,y,1.66+j*1.2),2.18,40,1)
    for z in (15.6,16.4):
        cylinder(bm,(x,y,z),(x,y,z+.05),2.5,28,1)
detail('Silosy zakładu',bm,[silver,M['metal']])
stonework('Żółta skrzynka przy murze',[(-132.0,-131.6,-49.6,-49.1,0,.72)],simple('Skrzynka żółta',(.92,.68,.06),.4))

# ------------------------------------------------------------------ lawns
daisies = lambda x,y: True
sow('Trawa przed nr 17',[(-21.6,-7.4),(-18.6,-3.6),(-53.4,.95),(-50,-3.6),(-46.5,-6.2),(-45.3,-7.4)],230,.62,1701,daisies)
sow('Trawa przed szeregowcem',[(-74,-7.4),(-96.6,-7.4),(-103.2,-4.6),(-103.8,-2),(-103.4,5.6),(-99.6,5.6),(-97.4,2.6),(-62,-.3),(-61.6,-6.8)],150,.62,1702,daisies)
sow('Ogródek przed szeregowcem',[(-64,0.4),(-97,2.8),(-97,6),(-64,3.5)],150,.6,1703)
sow('Trawa przed blokiem',[(-111.5,-3.6),(-113.4,-5.8),(-120.5,-7.1),(-134.6,-7.4),(-136.2,-4),(-135.6,4.2),(-111.4,5.4)],130,.75,1704,daisies)
sow('Ogród przed blokiem',[(-111.4,5.6),(-132,3.9),(-135,8),(-113.4,8.0)],120,1.5,1705,daisies)
sow('Trawa przed bliźniakiem',[(-139.6,-7.2)]+[(-s,road_y(s,3.9)) for s in range(142,161,3)]+[(-159.4,3.3),(-135.6,4.0)],130,.7,1706,daisies)
sow('Trójkąt przy pompie',[(-140.3,-18.2),(-141.7,-16.1),(-144.2,-14.6),(-151.3,-13.2),(-158.5,-13.2),(-165,-13.8),(-166,-28.6),(-162,-28.4),(-154.5,-25.8),(-148.2,-23),(-142,-21.3)],110,.85,1707,daisies)
sow('Trawa przed parterowcem',[(-97,-18.4),(-101.6,-18.6),(-109.5,-20.6),(-121.2,-22.4),(-128,-24.1),(-132,-27),(-131.5,-33),(-118,-32),(-114,-28.3),(-97,-28)],110,.65,1708,daisies)
sow('Trawa na łące',[(-52.5,-15.4),(-84.4,-16.4),(-84.6,-22.4),(-54,-22)],150,.6,1709,daisies)
sow('Trawa pod murem',[(-184,-37.6),(-143,-37.8),(-123,-61),(-118,-61),(-140.5,-35),(-146,-33.6),(-184,-34)],35,1.3,1710)
for ob in set(scene.objects)-start_objects:
    if uklad not in ob.users_collection:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        uklad.objects.link(ob)
