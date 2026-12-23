"""Środek wsi, od nr 12 do domu naprzeciwko szeregowca, według drugiego nagrania.
Uruchamiany po boisko.py, przed wygięciem ulicy.

The middle of the model was 6.5 m too short. Everything from number 12 eastwards moves
away by that much; the houses in between are placed on the positions read off the frames."""
CUT, GAP = 74.5, 6.5
fresh = set(scene.objects)
FINAL = {'RoadPatches','13 | odgałęzienie','Zasilanie domu'}         # already built at the new positions
RIBBONS = {'Lawn','LawnFarSide','Road','Shoulder','Curb'}
SPLIT = {'Sidewalk':CUT,'SidewalkRed':CUT,'Granica sadu_posts':CUT,'Granica sadu_mesh':CUT,
         'Ślady opon':CUT,'Łaty na trasie':CUT,'Izolatory i pętle na słupach':100}


def extent(ob):
    p = [ob.matrix_basis@Vector(c) for c in ob.bound_box]
    return min(q.x for q in p), max(q.x for q in p), min(q.y for q in p), max(q.y for q in p)


def place(names, m, box_=None):
    """Applies a matrix to finished objects, found by the beginning of their names."""
    seen, found = set(), 0
    for ob in scene.objects:
        if not ob.name.startswith(tuple(names)):
            continue
        if box_:
            a, b, c, d = extent(ob)
            if not (box_[0] < (a+b)/2 < box_[1] and box_[2] < (c+d)/2 < box_[3]):
                continue
        found += 1
        if ob.type in ('MESH','CURVE') and ob.location.length < .001:
            if ob.data.name not in seen:
                seen.add(ob.data.name)
                ob.data.transform(m)
        elif ob.parent is None:
            ob.matrix_basis = m@ob.matrix_basis
    if not found:
        raise RuntimeError('Nothing to place: '+names[0])


def drop(names):
    for ob in list(scene.objects):
        if ob.name.startswith(tuple(names)):
            bpy.data.objects.remove(ob,do_unlink=True)


def move(dx, dy=0):
    return Matrix.Translation((dx,dy,0))


def turn(old, new, degrees, scale=(1,1,1)):
    """The point `old` lands on `new`, the rest follows, scaled and turned about it."""
    return (Matrix.Translation((*new,0))@Matrix.Rotation(math.radians(degrees),4,'Z')
            @Matrix.Diagonal((*scale,1))@Matrix.Translation((-old[0],-old[1],0)))


# --- east of number 13
drop(['Wire7_','Wire8_','Wire9_','PV service','Cottage service','Roadside canopy 06','14 | boczna droga','14 | stara furtka',
      'Balkon | ','PV house | balcony','Krzewy wschód 5','Krzewy wschód 9','TreeS0'])
SHED = ['13 | składzik','13 | drzwi z desek','13 | okap','13 | naloty','13 | kotwy','13 | maszt']
POLE_A = 'Słup rozkraczny z lampą'
bpy.context.view_layer.update()
seen = set()
for ob in list(scene.objects):
    if ob.name in FINAL|RIBBONS or ob.name == POLE_A or ob.name.startswith(tuple(SHED)) or ob.parent:
        continue
    if ob.type in ('MESH','CURVE') and ob.location.length < .001:
        if ob.data.name in seen:
            continue
        seen.add(ob.data.name)
        if ob.name in SPLIT:
            for v in ob.data.vertices:
                if v.co.x > SPLIT[ob.name]:
                    v.co.x += GAP
        else:
            a, b, _, _ = extent(ob)
            if ob.name.startswith(('GrassPrairie','GrassTunnelBank')):
                continue                                            # sown at full length
            if (a+b)/2 > CUT:
                ob.data.transform(move(GAP))
    elif ob.location.x > CUT:
        ob.location.x += GAP
place(SHED, turn((69.8,-2.62),(73.3,-2.9),0,(1.09,1,1.1)))
place([POLE_A], turn((74,PY),(79.05,-4.85),0))
place(['Biały bez 1'], move(6))
grass('Grass13',73.4,81.4,-6.2,-2.95,205,seed=1316,hmul=.55)

# --- poles and wires
place(['Pole8','Service brackets','Pole loop'], move(2.9,-1.3))
line = [(PX,PY),(31.6,-5.9),(79.05,-4.85),(118.5+GAP,POLE_Y[118.5])]
for si,((xa,ya),(xb,yb)) in enumerate(zip(line,line[1:]),7):
    for k,oy in enumerate((-.8,-.3,.3,.8)):
        wire(f'Wire{si}_{k}',sag((xa,ya+oy,8.85),(xb,yb+oy,8.85),.012*(xb-xa)))
wire('PV service',sag((31.6,-5.9,8),(25.47,-.7,5.75),.33))
wire('Cottage service',sag((31.27,-24.35,9.96),(31.6,-5.9,8.25),1.16))

# --- white house with the solar roof: porch with a terrace on two pillars, arched gate, standing ribs on the roof
fresh_white = M['fresh_white']
rail_glass = simple('Szklana balustrada',(.42,.50,.52),.08)
xa, xb, ya, yb = 25.35, 28.05, -2.55, 1.75
porch = [(xa,xb,ya,yb,3.02,3.32),(xa,xb,ya,yb,0,.12)]
for x in (xb-.36,):
    for y in (ya,yb-.36):
        porch += [(x,x+.36,y,y+.36,.12,3.02),(x,x+.36,y,y+.36,3.32,4.5)]
porch += [(xa,xb-.36,ya,ya+.14,3.32,3.62),(xb-.14,xb,ya+.36,yb-.36,3.32,3.62),(xa,xb-.36,yb-.14,yb,3.32,3.62),
          (xa,xb,ya,yb,2.72,3.02),(xa,xa+.3,ya,ya+.3,3.32,4.5)]
blocks('Weranda | płyta i słupy',porch,fresh_white,.008)
blocks('Weranda | szkło',[(xa+.3,xb-.4,ya+.05,ya+.08,3.66,4.4),(xb-.08,xb-.05,ya+.4,yb-.4,3.66,4.4),
                          (xa+.05,xb-.4,yb-.08,yb-.05,3.66,4.4)],rail_glass)
casements('Weranda | drzwi',[(-.25,3.4,.95,2.0,''),(-.3,.15,.95,2.1,'')],NX1,1,'x')
bm = bmesh.new()
slope = (NRZ-NH)/((NY1-NY0)/2)
for k in range(int((NX1-NX0+.7)/.32)):
    x = NX0-.33+k*.32
    for d in (-1,1):
        end = NYM+d*((NY1-NY0)/2+.45)
        z = NRZ-slope*((NY1-NY0)/2+.45)
        prism(bm,[(NYM,NRZ+.02),(end,z+.02),(end,z+.085),(NYM,NRZ+.085)],'x',x,x+.055)
part('Dach z blachy | żebra',bm,M['black_metal'])
bm = bmesh.new()
for a,b,rise in [(24.75,26.0,1),(26.03,27.28,-1)]:
    n = 11
    tops = [1.55+.42*math.sin(math.pi*(.08+.84*i/n)) for i in range(n+1)]
    for i in range(n+1):
        x = a+(b-a)*i/n
        cylinder(bm,(x,-5.45,.08),(x,-5.45,tops[i]),.011 if 0<i<n else .024,6)
        if i:
            cylinder(bm,(a+(b-a)*(i-1)/n,-5.45,tops[i-1]),(x,-5.45,tops[i]),.02,6)
    for z in (.12,.62,1.4):
        cylinder(bm,(a,-5.45,z),(b,-5.45,z),.018,6)
for x in (24.62,27.41,30.5):
    y = -5.45 if x < 30 else -2.6
    box(bm,x-.09,x+.09,y-.09,y+.09,0,1.75)
    prism(bm,[(x-.12,1.75),(x+.12,1.75),(x,1.93)],'y',y-.12,y+.12)
part('Brama łukowa i czarne słupki',bm,M['black_metal'])

# --- drive between 14 and the maple
place(['14 | oficyna'], move(6.2))
lobed('Klon obok numeru 14',34.9,-2.2,5.3,2.5,5019,(.17,.34,.05),5200,.9,.15,6,(.16,.27))
blocks('Betonowy bloczek przy żywopłocie',[(33.95,34.45,-4.35,-3.95,0,.42)],M['concrete'],.012)
bm = bmesh.new()
for x,y in [(38.1,-2.5),(41.7,-2.0)]:
    cylinder(bm,(x,y,0),(x,y,1.45),.035,9)
part('14 | zielone słupki',bm,M['post_green'])
for j,(a,b) in enumerate([(39.27,39.99),(38.0,38.46),(40.8,41.75)]):
    grass('Trawa między koleinami %d'%j,a,b,-5.7,7.8,190,seed=1520+j,hmul=.7)

# --- left side: long shed, gravel yard, green house, garden
place(['Składzik | mur','Spadek stropu','Blacha falista','Belki pod okapem','Ubytki tynku','Pęknięcia',
       'Kamienny fundament przy hydrancie','Ślady odsłoniętej cegły'],
      turn((38,-21.5),(42.3,-19.1),-12.8,(1.193,.936,1.17)))
lobed('Krzew przy składziku',48.7,-19.0,3.0,1.55,5201,(.16,.33,.045),3600,.25,.08,6,(.12,.2))
place(['Hydrant wschodni'], move(5.25,-.68))
bm = bmesh.new()
prism(bm,[(61.0,-15.2),(68.0,-15.2),(65.6,-19),(64.2,-25),(64.6,-33.2),(58.9,-33.2),(59.4,-24.5),(60.6,-19)],'z',-.085,.006)
part('Plac żwirowy za składzikiem',bm,field_gravel)
place(['TreeS4'], move(9,-14))
thuja('Świerk za składzikiem',43.5,-30.5,5.4,1.15,5200,5202)
lobed('Drzewo przy placu',70.6,-27.6,7.4,2.5,5203,(.17,.35,.05),5200,1.2,.16,6,(.17,.28))
for j,(x,y,r,sq) in enumerate([(68.6,-25.9,1.7,1.15),(71.6,-25.6,2.0,1.05),(74.2,-27.8,1.9,1.1),(67.9,-29.2,1.8,1.2),(76.6,-30.6,1.6,.95)]):
    shrub('Kępa przy placu %d'%j,x,y,r,(.15,.32,.045),2600,5210+j,squash=sq)
garden = turn((32,-21.7),(37.2,-20.4),8.8)
house = ['HouseS1','Plinth and painted','PVC casements','Pantiles','Capped stacks','Rainwater goods','Rooflight and',
         'Side vestibule','Vine over cottage','Okno szczytu','Pola szczytu','Wiatrownice','Biała antena','Drzwi i schody',
         'Daszek','Krzewy wschód 6','Krzewy wschód 7','Krzewy wschód 8','Garden east','Garden front','Garden west',
         'Garden division','Garden gate','Golden cypress','Clipped garden','Boundary privet']
place(house, garden, (9,37,-32,-15.9))
place(['Boundary privet'], move(2.9,.4))
place(['Golden cypress'], move(.6,.5))
place(['Willow garden','Wicket'], turn((11.9,-18.3),(12.1,-21.3),8.8))
place(['Blue post boxes','P O C Z T A'], move(.57,-.76))
for j,(x,y,r) in enumerate([(38.2,-19.5,.62),(38.45,-20.6,.8),(38.7,-21.8,.72)]):
    shrub('Jałowce przy zielonym domu %d'%j,x,y,r,(.07,.16,.05),1900,5230+j)

# --- field track, meadow and the house opposite the terrace
place(['Field drive','Loose aggregate'], turn((5.3,0),(2.6,0),0,(1.3,1,1)))
place(['Hydrant and twin'], move(-6.2,-1.4))
for j in range(5):                                                  # scrub hides the edge of the rising field
    shrub('Krzaki przy drodze polnej %d'%j,-.4-.35*(j%2),-26.5-2.7*j,1.35+.25*(j%3),(.13,.28,.04),1700,5250+j,squash=1.1)
shrub('Krzak na łące',-13.9,-31.2,2.3,(.11,.24,.035),4200,5240)
stay = ('Sad przy altanie 0','Sad przy altanie 1','Rabata przed domem 6','Rabata przed domem 7','GrassMeadow','GrassEntry',
        'Trawnik przy hydrancie','Krawędź przy wjeździe')
for ob in farm.objects:
    if ob.type == 'CAMERA':
        ob.location.x -= 10.5
names = [ob.name for ob in farm.objects if ob.type != 'CAMERA' and not ob.name.startswith(stay)]
for prefix in ('Iglak przy zjeździe','Sad przy altanie 2','Sad przy altanie 3','Sad przy altanie 4','Rabata przed domem 0',
               'Rabata przed domem 1','Rabata przed domem 2','Rabata przed domem 3','Rabata przed domem 4',
               'Rabata przed domem 5','GrassDaisies','Granica z łąką','Biały segment','Szary segment','Podkład dachu bliźniaka',
               'Bliźniak | ','Lampka na szczycie','Tabliczka przy rynnie','Siatka przy szarym','Siatka boczna',
               'Dojazd od szarego','Ogródek bliźniaka','Brzoza przy trawniku','Żywopłot przy brzozie','Szpaler ',
               'Pojemnik i włazy','Czarna plandeka','Zadrzewienie skraju 2'):
    names += [ob.name for ob in scene.objects if ob.name.startswith(prefix)]
for name in sorted(set(names)):
    ob = scene.objects[name]
    if ob.type in ('MESH','CURVE') and ob.location.length < .001:
        ob.data.transform(move(-10.5))
    else:
        ob.location.x -= 10.5
for ob in set(scene.objects)-fresh:
    if route not in ob.users_collection:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        route.objects.link(ob)
