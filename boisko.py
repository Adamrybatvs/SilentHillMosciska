"""Odcinek od spichlerza do końca boiska, odczytany z nagrania Street View (maj 2025).

Położenia pochodzą z siedmiu panoram: ich współrzędne i kierunki są w adresie strony, a siatka
metryczna nałożona na kadry zgadza się z krawężnikiem i ze spichlerzem. Współrzędne x, y są
w układzie sprzed wygięcia ulicy; krzywiznę dodaje bend() w mosciska.py.
"""
from mathutils import Matrix
field = random.Random(20251)
TAU = math.tau


# ---------------------------------------------------------------- helpers
def lobed(name, x, y, h, r, seed, col=(.21,.40,.055), n=6500, clear=1.0, trunk=.24, lobes=6, leaf_size=(.2,.33), lean=(0,0)):
    """Broadleaf tree of overlapping lobes on visible limbs, instead of one round ball."""
    rnd = random.Random(seed)
    top = Vector((x+lean[0], y+lean[1], h-.40*r))
    balls = [(top, .52*r)]
    for k in range(lobes):
        a = TAU*(k+rnd.uniform(-.35,.35))/lobes*1.62
        rr_ = rnd.uniform(.32,.50)*r
        d = r-rr_*rnd.uniform(.8,1.0)
        z = clear+rr_*.8+(h-clear-1.5*rr_)*rnd.choice((.04,.22,.45,.62))*rnd.uniform(.8,1.2)
        balls.append((Vector((x+lean[0]*.6+d*cos(a), y+lean[1]*.6+d*sin(a), z)), rr_))
    balls.append((Vector((x+lean[0]*.7, y+lean[1]*.7, clear+(h-clear)*.45)), .52*r))
    bm = bmesh.new()
    fork = Vector((x+lean[0]*.3, y+lean[1]*.3, clear+.22*(h-clear)))
    if trunk > .1 or h < 4:                                   # a bough of a larger tree has no stem of its own
        cylinder(bm, (x,y,-.1), (x,y,.35), trunk*1.5, 11, 0, trunk*1.08)
        cylinder(bm, (x,y,.35), fork, trunk*1.08, 11, 0, trunk*.8)
    for c, b in balls:
        mid = fork.lerp(c,.5)+Vector((rnd.uniform(-.2,.2),rnd.uniform(-.2,.2),-.1*b))
        cylinder(bm, fork, mid, trunk*.5, 7, 0, trunk*.33)
        cylinder(bm, mid, c, trunk*.33, 7, 0, trunk*.13)
    make_obj(name+'_trunk', bm, M['bark'], c=route)
    bm = bmesh.new()
    for c, b in balls:
        at = len(bm.verts)
        bmesh.ops.create_icosphere(bm, subdivisions=3 if b > 1.1 else 2, radius=b*.64, matrix=Matrix.Translation(c))
        bm.verts.ensure_lookup_table()
        for v in bm.verts[at:]:
            v.co += (v.co-c)*.42*noise.noise(v.co*(1.5/b))
    make_obj(name+'_core', bm, M['lilac_core'], c=route)
    bm = bmesh.new(); cl = bm.loops.layers.color.new('Col')
    share = [b*b for _, b in balls]
    for _ in range(n):
        c, b = rnd.choices(balls, share)[0]
        d = Vector((rnd.gauss(0,1),rnd.gauss(0,1),rnd.gauss(.12,1))).normalized()
        wob = 1+.42*noise.noise((c+d*b)*(1.5/b))
        p = c+d*b*wob*rnd.uniform(.74,1.12)
        if p.z < .25 or any((p-q).length < .74*s for q, s in balls if q is not c):
            continue
        light = .55+.45*rnd.random()+.16*d.z
        leaf(bm, cl, p, d+Vector((rnd.uniform(-.7,.7),rnd.uniform(-.7,.7),rnd.uniform(0,.8))), rnd.uniform(*leaf_size),
             jitter_col(tuple(light*q for q in col), .2, rnd), IVY_SHAPE, rnd)
    foliage_obj(name+'_leaves', bm)


def blades(name, spots, h, col, seed, width=.008):
    """Single stalks in a given colour: dead weeds and corn. realism.py turns them into tufts."""
    rnd = random.Random(seed)
    bm = bmesh.new(); cl = bm.loops.layers.color.new('Col')
    for x, y in spots:
        t = h*rnd.uniform(.55,1.2)
        a = rnd.uniform(0,TAU)
        dx, dy = cos(a)*width, sin(a)*width
        tip = Vector((rnd.gauss(0,.28),rnd.gauss(0,.28),1)).normalized()*t
        f = bm.faces.new([bm.verts.new(p) for p in [(x-dx,y-dy,0),(x+dx,y+dy,0),(x+tip.x,y+tip.y,tip.z)]])
        c = jitter_col(tuple(rnd.uniform(.6,1)*q for q in col), .22, rnd)
        for lp in f.loops:
            lp[cl] = (*c, 1)
    foliage_obj(name, bm, c=route)


def scatter(poly, density, seed):
    """Random points inside a convex or concave outline."""
    rnd = random.Random(seed)
    xs, ys = [p[0] for p in poly], [p[1] for p in poly]
    out = []
    for _ in range(int((max(xs)-min(xs))*(max(ys)-min(ys))*density)):
        x, y = rnd.uniform(min(xs),max(xs)), rnd.uniform(min(ys),max(ys))
        inside = False
        for (a,b), (c,d) in zip(poly, poly[1:]+poly[:1]):
            if (b > y) != (d > y) and x < (c-a)*(y-b)/(d-b)+a:
                inside = not inside
        if inside:
            out.append((x,y))
    return out


wire_dark = chainlink_mat('Siatka boiska', cell=(.06,.06), wire=.0016, color=(.10,.095,.08), metal=.2)
wire_green = chainlink_mat('Siatka sadu', cell=(.06,.06), wire=.0021, color=(.03,.10,.045), metal=.1)
wire_grey = chainlink_mat('Siatka ocynk', cell=(.06,.06), wire=.0021, color=(.26,.27,.27), metal=.4)


def worn(name, spots, r, mat, seed, z=.003):
    """Bare ground showing through the lawn: overlapping flat patches with uneven edges."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    for k, (x, y) in enumerate(spots):
        s, sq, a = r*rnd.uniform(.35,1.25), rnd.uniform(.45,.9), rnd.uniform(-.3,.3)
        ring = []
        for i in range(13):
            t = i*TAU/13
            q = s*(1+.35*noise.noise(Vector((k*3.1,cos(t)*1.4,sin(t)*1.4))))
            u, v = q*cos(t), q*sq*sin(t)
            ring.append(bm.verts.new((x+u*cos(a)-v*sin(a), y+u*sin(a)+v*cos(a), z+.0009*(k%9))))
        bm.faces.new(ring)
    return part(name, bm, mat)


def fence_run(name, pts, h, every, post, mesh_mat, posts=None, bottom=.08, lift=.09, slim=.035):
    """Fence along a polyline, split at every post so that it follows the bend of the road."""
    bm, net = bmesh.new(), bmesh.new()
    row = []
    for (ax,ay), (bx_,by_) in zip(pts, pts[1:]):
        k = max(1, round(math.hypot(bx_-ax,by_-ay)/every))
        row += [(ax+(bx_-ax)*i/k, ay+(by_-ay)*i/k) for i in range(k)]
    row.append(pts[-1])
    for x, y in row:
        tilt = field.uniform(-.018,.018) if slim > .04 else 0
        if slim > .04:
            v = len(bm.verts)
            box(bm, x-slim, x+slim, y-slim, y+slim, 0, h+lift+field.uniform(-.05,.05))
            bm.verts.ensure_lookup_table()
            for p in bm.verts[v:]:
                p.co.x += tilt*p.co.z
        else:
            cylinder(bm, (x,y,0), (x,y,h+lift), slim, 8)
    for (a,b), (c,d) in zip(row, row[1:]):
        net.faces.new([net.verts.new(p) for p in [(a,b,bottom),(c,d,bottom),(c,d,h),(a,b,h)]])
        cylinder(bm, (a,b,h), (c,d,h), .005, 5, 0)
    part(name+' | słupki', bm, [post, steel])
    make_obj(name+' | siatka', net, mesh_mat, c=route, recalc=False)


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




# ---------------------------------------------------------------- 1. the low hall with the red roof
# Built square to the axes and then placed whole, so that the doors and the gallery inside stay true.
# Local layout: body x 179-194, door at 188.65, facade y -20.6.
DOOR = 188.65
hall_from = set(scene.objects)
render = noisy('Szary tynk przy boisku', (.29,.28,.255), (.47,.455,.415), 7, bump=.62)
iron = noisy('Oksydowana krata', (.042,.018,.012), (.147,.055,.033), 8)
lacquer = noisy('Czerwona blachodachówka', (.225,.029,.019), (.49,.087,.059), 4, rough=.48)
wall = -20.6
gable_body('Budynek przy boisku', 179,194,-27.8,wall,3.35,6.12,render)
gable_roof('Czerwony dach',179,194,-27.8,wall,3.35,6.12,lacquer,.31,.22)
blocks('Przybudówka i komin', [
    (194,196.5,-27.44,-20.62,0,2.64),
    (196.5,196.56,-23.28,-22.16,.06,2.1,1),
    (193.42,193.99,-24.53,-23.95,4.87,6.71,2),
    (193.37,194.05,-24.59,-23.89,6.7,6.8,3),
    (193.5,193.9,-24.5,-24.04,6.8,6.84,1)
], [render,edge,M['concrete'],M['metal']],.009)
bm = bmesh.new()
prism(bm, [(194,0),(196.52,0),(196.52,2.98),(194,2.72)], 'y', -20.65, -20.47)
part('Przybudówka | front', bm, render)
roof_plane('Daszek przybudówki', [(194,-27.6),(196.72,-27.6),(196.72,-20.62),(194,-20.62)],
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

bm = bmesh.new()
for x,w in [(191.6,.98),(185.85,1.6),(181.5,1.5)]:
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
shift(['Wejście | stopnie'], DOOR-187)

# Broken base render, exposed masonry at corners and a band of splash staining.
bm = bmesh.new()
for j in range(137):
    x = 179+j*.127
    h = rr.uniform(.17,.33)+.14*sin(j*.32)
    y = -20.46 if x>=194 else -20.59
    prism(bm,[(x,0),(x+.128,0),(x+.128,h),(x+.03,h+.048)],'y',y-.04,y,0)
for x,z,n in [(196.2,.04,5),(196.26,1.62,11),(194.05,.08,4),(194.9,.02,3),(180.03,.22,2),(192.7,.13,3)]:
    for j in range(n):
        y = -20.446 if x>=194 else -20.581
        box(bm,x,x+rr.uniform(.12,.25),y-.03,y,z+.092*j,z+.092*j+.08,1+j%2)
part('Ubytki na elewacji przy placu',bm,[M['stone'],burnt[0],burnt[3]])
blocks('Opaska przy budynku', [(178,196.6,-20.69,-18.27,-.06,.029),(196.55,197.95,-27.58,-18.27,-.08,.028)], [M['pavers']])
bm = bmesh.new()
box(bm,178.0,178.56,-21.5,-20.91,.1,.98)
box(bm,177.96,178.6,-21.52,-20.86,.98,1.055)
for x in (178.03,178.51):
    cylinder(bm,(x-.04,-21.41,.105),(x+.04,-21.41,.105),.107,12)
part('Pojemnik przy bramie',bm,[edge])
turn = 4.5
site = Matrix.Translation((218.15,-19.5,0)) @ Matrix.Rotation(math.radians(turn),4,'Z') @ Matrix.Translation((-DOOR,20.6,0))
for ob in set(scene.objects)-hall_from:
    ob.matrix_world = site
mast = site @ Vector((193.51,-24.2,8.34))
wire('Przyłącze nad boiskiem',sag(tuple(mast-Vector((0,.7,0))),(PITCH_POLE,POLE_Y[PITCH_POLE],8.79),1.01))

# Paving between the hall, the gate and the road. A worn lawn is left between the two drives.
bm = bmesh.new()
prism(bm,[(203.7,-19.75),(218.9,-18.3),(219.0,-17.3),(216.1,-16.75),(207.6,-17.1),(206.9,-18.4),(203.9,-18.55)],'z',-.08,.02)
prism(bm,[(216.1,-16.85),(219.0,-17.4),(219.7,-14.45),(216.7,-14.45)],'z',-.08,.021)
prism(bm,[(203.9,-18.55),(206.9,-18.4),(209.2,-14.45),(204.2,-14.45)],'z',-.08,.023,1)
part('Dojście od drogi',bm,[M['pavers'],M['pavers_red']])
sandy = noisy('Wydeptany piach',(.175,.140,.088),(.31,.262,.180),9,bump=.3)
island = [(208.2,-16.9),(215.9,-16.6),(216.5,-14.5),(209.5,-14.5)]
lawn = [(219.2,-17.3),(226.5,-18.0),(240,-17.3),(240,-14.5),(219.8,-14.5)]
worn('Piach na wysepce',scatter(island,70,41),.105,sandy,42)
worn('Piach przy opasce',[p for p in scatter(lawn,75,43) if field.random() < 1.0-.27*(-14.4-p[1])**1.3-.045*(p[0]-219)],.10,sandy,44)
for name, poly, k in [('GrassIsland',island,190),('GrassHallLawn',lawn,230)]:
    blades(name,scatter(poly,k,45+k),.075,(.12,.27,.04),46+k)
bm = bmesh.new()
box(bm,220.4,221.05,-16.72,-16.08,-.05,.035,1)
cylinder(bm,(220.72,-16.4,.03),(220.72,-16.4,.046),.16,24)
part('Studzienka przed budynkiem',bm,[black,M['concrete']])

# Green double gate and the mesh fence along the yard.
bm = bmesh.new()
for x in (203.6,205.1,206.65):
    box(bm,x-.045,x+.045,-19.65,-19.56,0,1.62)
for a, b in [(203.7,205.0),(205.2,206.55)]:
    for z in (.12,1.42):
        box(bm,a,b,-19.63,-19.585,z,z+.045)
    for x in (a,b-.045):
        box(bm,x,x+.045,-19.63,-19.585,.12,1.46)
part('Brama na plac',bm,M['post_green'])
fence_run('Brama na plac | skrzydła',[(203.7,-19.6),(206.6,-19.6)],1.42,1.5,M['post_green'],wire_green,bottom=.16)
fence_run('Płot przy placu',[(203.6,-19.6),(194.5,-20.4),(181.7,-20.9)],1.42,2.3,M['post_green'],wire_green)
fence_run('Płot za budynkiem',[(226.6,-26.4),(231.5,-29.5),(246,-31)],1.5,3.2,M['concrete'],wire_grey,slim=.055)

# ---------------------------------------------------------------- 2. barriers and the way onto the pitch
bm = bmesh.new()
for k in range(8):
    x = 203.1+1.96*k
    striped_rail(bm,(x,-6.62),(x+1.82,-6.62))
striped_rail(bm,(221.1,-6.32),(223.05,-6.32))
for a, b in [(218.45,220.25),(220.36,222.3),(222.41,224.35)]:
    striped_rail(bm,(a,-7.86),(b,-7.86))
for x in (218.82,221.02):
    striped_rail(bm,(x,-6.5),(x,-4.75))
part('Barierki przy boisku',bm,[M['pvc'],M['flag_red']])
blocks('Wejście na boisko',[(218.9,220.95,-6.47,-3.6,-.05,.056)],[M['pavers']])
# Rusty channel covers across the pavement, with a comb edge over the kerb.
bm = bmesh.new()
for x in (209.8,216.2,244.6,258.4):
    box(bm,x,x+1.05,-8.24,-6.47,.04,.071)
    for k in range(7):
        box(bm,x+.03+k*.147,x+.09+k*.147,-8.27,-8.23,-.02,.045)
part('Pokrywy odpływów',bm,[noisy('Rdzawa pokrywa',(.075,.041,.030),(.145,.082,.058),14,bump=.3)])
stakes = noisy('Ciemne paliki',(.035,.023,.014),(.115,.075,.045),14,bump=.4)
fence_run('Boisko | siatka przy wejściu',[(206.7,-1.9),(212.8,-3.6),(218.75,-3.55)],1.02,2.95,stakes,wire_dark,slim=.047)
fence_run('Boisko | siatka od wsi',[(221.05,-3.85),(246,-4.25),(258,-4.45),(268.9,-4.5)],1.02,2.95,stakes,wire_dark,slim=.047)
fence_run('Boisko | siatka od pola',[(206.7,-1.9),(205.6,12),(204.6,46)],1.02,3,stakes,wire_dark,slim=.047)
bm = bmesh.new()
beam(bm,(PITCH_POLE-2.8,POLE_Y[PITCH_POLE]-.05,.02),(PITCH_POLE-.12,POLE_Y[PITCH_POLE],8.86),.168)
for z in (6.9,7.54,8.27):
    box(bm,PITCH_POLE-.2-(8.86-z)*.31,PITCH_POLE+.1,POLE_Y[PITCH_POLE]-.05,POLE_Y[PITCH_POLE]+.05,z,z+.1,1)
part('Podpora latarni przy boisku',bm,[M['pole'],steel])
# EU information board on three posts. The print is below the legibility limit in the recording.
bm = bmesh.new()
for x in (216.55,217.35,218.15):
    cylinder(bm,(x,-2.98,0),(x,-2.98,2.24),.034,8)
box(bm,216.4,218.3,-3.05,-3.01,1.12,2.24,1)
box(bm,216.43,218.27,-3.056,-3.045,1.98,2.21,3)
for x, w in [(216.5,.26),(217.15,.34),(217.86,.3)]:
    box(bm,x,x+w,-3.062,-3.054,2.02,2.17,2)
for j in range(8):
    box(bm,216.5,218.2-rr.random()*.55,-3.058,-3.045,1.86-j*.085,1.885-j*.085,0)
part('Tablica boiska',bm,[steel,M['pvc'],white,blue])
# Volleyball: a thin worn patch and a net.
worn('Boisko | piasek',[(223+field.gauss(0,3.1),9.6+field.gauss(0,2.1)) for _ in range(210)],.75,sandy,61)
NET = 9.6
bm = bmesh.new()
for x in (218.4,227.9):
    cylinder(bm,(x,NET,.01),(x,NET,2.57),.048,10)
part('Boisko | słupki',bm,[white])
bm = bmesh.new()
def cord(u, h):
    return (218.4+9.5*u, NET+.05*sin(u*8), 2.42-.30*u*(1-u)-h)
for j in range(10):
    for k in range(14):
        cylinder(bm,cord(k/14,j*.101),cord((k+1)/14,j*.101),.019 if j == 0 else .004,5,int(j > 0))
for j in range(89):
    cylinder(bm,cord(j/88,0),cord(j/88,.909),.004,5,1)
part('Boisko | siatka do siatkówki',bm,[M['pvc'],steel])
bm = bmesh.new()
for x, y, w, h, turn_ in [(208.5,31,6.2,2.2,0),(247.5,13.6,5,2,0),(243,54,5,2.1,0),(236,30,3,1.6,90)]:
    m = Matrix.Translation((x,y,0)) @ Matrix.Rotation(math.radians(turn_),4,'Z')
    def g(u, v, z):
        return tuple(m @ Vector((u,v,z)))
    for d in (-w/2,w/2):
        cylinder(bm,g(0,d,0),g(0,d,h),.055,12)
        cylinder(bm,g(0,d,h),g(1.3,d,.04),.026,8)
        cylinder(bm,g(0,d,.04),g(1.3,d,.04),.026,8)
    cylinder(bm,g(0,-w/2,h),g(0,w/2,h),.056,12)
    cylinder(bm,g(1.3,-w/2,.04),g(1.3,w/2,.04),.028,8)
part('Boisko | bramki',bm,white)
grass('GrassPitch',206,284,-6.4,4,46,skip=lambda x,y: 218.6 < x < 221.1 and y < -3,seed=332,hmul=.62)
worn('Boisko | wydeptane',[(field.uniform(226,250),field.uniform(-1,4)) for _ in range(24)],.5,sandy,63)

# ---------------------------------------------------------------- 3. pumping station and lane at the far end
grey = noisy('Szara skrzynka',(.44,.45,.44),(.60,.61,.60),4)
galv = simple('Ocynk słupka',(.42,.44,.45),.42,.6)
green_line = simple('Zielony pas tablicy',(.05,.30,.14),.5)
bm = bmesh.new()
box(bm,265.42,265.53,-5.46,-5.4,0,.72)
part('Znacznik hydrantu',bm,blue)
bm = bmesh.new()
cylinder(bm,(266.05,-5.4,0),(266.05,-5.4,1.1),.066,14)
cylinder(bm,(266.05,-5.4,1.08),(266.05,-5.4,1.22),.108,14,0,.035)
cylinder(bm,(265.88,-5.4,.93),(266.22,-5.4,.93),.062,12)
part('Hydrant przy boisku',bm,M['flag_red'])
bm = bmesh.new()
for x in (266.95,268.35):
    cylinder(bm,(x,-4.62,0),(x,-4.62,1.5),.026,8)
box(bm,266.85,268.45,-4.69,-4.65,.62,1.5,1)
box(bm,266.85,268.45,-4.695,-4.688,.62,.70,2)
box(bm,266.95,267.12,-4.697,-4.689,1.34,1.44,3)
for j in range(6):
    box(bm,267.0,268.3-rr.random()*.35,-4.697,-4.689,1.24-j*.082,1.262-j*.082)
part('Tablica unijna przy hydroforni',bm,[steel,white,green_line,blue])
blocks('Szafa sterownicza',[(269.1,269.6,-4.85,-4.5,0,1.18),(269.07,269.63,-4.88,-4.47,1.18,1.22),
    (269.14,269.56,-4.86,-4.85,.48,1.13,1),(269.29,269.4,-4.866,-4.859,.85,.95,2),(269.14,269.56,-4.86,-4.85,.07,.44,1)],[grey,M['pvc'],blue],.006)
fence_run('Hydrofornia | ogrodzenie',[(269.9,-4.35),(273.4,-4.35),(276.6,-4.35),(283,-4.2)],1.72,2.3,galv,wire_grey,slim=.03)
fence_run('Hydrofornia | bok',[(269.9,-4.35),(269.9,4.5),(283,4.5)],1.72,2.3,galv,wire_grey,slim=.03)
bm = bmesh.new()
box(bm,274.2,281,-1.6,3,.1,2.62)
box(bm,274.05,281.15,-1.75,3.15,2.62,2.74,1)
for k in range(28):
    box(bm,274.24+k*.241,274.36+k*.241,-1.635,-1.6,.14,2.58)
box(bm,276.1,277.05,-1.66,-1.63,.12,2.15,1)
part('Hydrofornia | kontener',bm,[M['metal_light'],steel])
bm = bmesh.new()
for x in (271.25,274.2):
    box(bm,x-.04,x+.04,-4.84,-4.76,0,1.95,0)
box(bm,271.1,274.35,-4.9,-4.85,.48,1.9,1)
box(bm,272.35,272.95,-4.91,-4.9,1.55,1.75,2)
for j, (a, b, h) in enumerate([(271.3,274.1,.13),(271.6,273.8,.13),(271.9,273.5,.06),(271.7,273.7,.06)]):
    box(bm,a,b,-4.908,-4.9,1.31-j*.2,1.31-j*.2+h,3)
part('Tablica programu inwestycji',bm,[galv,white,M['flag_red'],edge])
shift(['Tablica programu'],-.95,-.15)
bm = bmesh.new()
cylinder(bm,(270.6,-3.7,0),(270.6,-3.7,7.4),.085,14,0,.055)
cylinder(bm,(270.6,-3.7,7.38),(270.6,-4.55,7.52),.035,10)
box(bm,270.42,270.78,-5.15,-4.45,7.49,7.56)
part('Latarnia przy hydroforni',bm,galv)
for k, (x, y, h, r) in enumerate([(272.6,23,14.5,5.4),(269.5,35,15.5,5.8),(268.2,46,15,5.6),(262.5,60,14.5,5.6),(280.5,17,14,5.2),(283,31,15,5.8),(256,72,13.5,5.2),(290,8,13,5.2)]):
    lobed('Kasztany przy boisku %d'%k,x,y,h,r,7100+k,(.115,.27,.035),8200,2.6,.36,8,(.30,.46))
# School building behind the trees.
gable_body('Szkoła',228,252,96,107,6.4,10.4,noisy('Tynk szkoły',(.46,.36,.21),(.62,.50,.31),3))
gable_roof('Szkoła | dach',228,252,96,107,6.4,10.4,noisy('Dachówka szkoły',(.25,.07,.035),(.42,.14,.07),4),.4,.3)
blocks('Szkoła | okna',[(230.2+k*2.7,231.5+k*2.7,95.93,96,z,z+1.7) for k in range(8) for z in (1.1,4.1)],[edge])

# ---------------------------------------------------------------- 4. edges of the pitch
for j in range(25):
    thuja('Świerki za boiskiem %02d'%j,206+j*2.05+field.uniform(-.3,.3),51.5+field.uniform(-.5,.5),field.uniform(4.6,6.6),1.55,1700,7300+j)
for j in range(11):
    thuja('Świerki od pola %02d'%j,204.2+field.uniform(-.4,.4),24+j*2.5,field.uniform(3.6,5.6),1.5,1500,7340+j)
for j, (x, y, r, sq) in enumerate([(204.4,-.6,1.5,1.05),(203.9,2.4,2.1,1.2),(206.2,3.2,1.6,1.1),(204.6,5.9,2.3,1.25),(203.6,9.2,2.2,1.2),
        (205.4,12.4,2.0,1.15),(203.8,15.4,2.4,1.2),(205,18.8,2.1,1.1),(204,21.8,2.0,1.15),(209.6,1.7,1.1,.9),(202.3,-.2,1.0,.9)]):
    shrub('Skraj boiska %02d'%j,x,y,r,(.13,.27,.045),1900,4900+j,squash=sq,flower=((.62,.64,.50),.03) if j == 3 else None)
for j, (x, y, h, r) in enumerate([(200,24,7,3.3),(201,36,8.5,3.8),(212,58,9,4),(224,60,8,3.6),(238,59,8.5,3.8),(196,58,10,4.6)]):
    lobed('Zadrzewienie boiska %d'%j,x,y,h,r,7400+j,(.15,.30,.05),4200,1.2,.2,6,(.24,.38))

# ---------------------------------------------------------------- 4b. dark forest and the Tree of Life, to the right of the pitch
# The dense grove is a story location; a narrow opening leads from the pitch edge to its heart.
life_center = Vector((272.0, 76.0, 0.0))
forest_points = []
for row in range(6):
    for col in range(7):
        x = 255.0 + col * 5.0 + field.uniform(-1.0, 1.0)
        y = 52.0 + row * 8.2 + field.uniform(-1.2, 1.2)
        # Leave a small approach and a clearing around the central tree.
        if math.hypot(x - life_center.x, y - life_center.y) < 11.0:
            continue
        forest_points.append((x, y))
for k, (x, y) in enumerate(forest_points):
    thuja('Las Drzewa Życia | świerk %02d' % k, x, y,
          field.uniform(7.0, 12.0), field.uniform(1.7, 2.25), 1700, 8800 + k)
for k, (x, y, h, r) in enumerate([
        (251, 60, 12.5, 5.2), (251, 82, 13.5, 5.8), (256, 101, 12, 4.7),
        (267, 101, 14, 5.7), (282, 98, 13, 5.4), (287, 79, 12, 4.6),
        (286, 58, 13.5, 5.2), (255, 48, 11.5, 4.8), (286, 48, 12, 4.8)]):
    lobed('Las Drzewa Życia | korona %02d' % k, x, y, h, r, 8900 + k,
          (.055, .105, .045), 2200, 1.1, .22, 7, (.22, .36))
# A distinct, ancient tree rises over the canopy. Its red-violet crown marks the clearing.
lobed('Drzewo Życia', life_center.x, life_center.y, 22.0, 8.5, 8991,
      (.27, .045, .12), 15000, 1.5, .56, 10, (.24, .38), lean=(.45, -.25))
life_trunk = bpy.data.objects.get('Drzewo Życia_trunk')
if life_trunk:
    life_trunk.data.materials[0] = noisy('Kora | Drzewo Życia', (.075, .035, .028),
                                         (.30, .11, .065), 4, bump=.55, bump_scale=34)
life_core = bpy.data.objects.get('Drzewo Życia_core')
if life_core:
    life_core.data.materials[0] = noisy('Sęki | Drzewo Życia', (.12, .035, .075),
                                        (.43, .11, .22), 6, bump=.4, bump_scale=21)
# Exposed roots spread into the clearing so the tree reads as a landmark from the field.
life_roots = bmesh.new()
for k in range(10):
    a = k * TAU / 10
    start = Vector((life_center.x + .55*cos(a), life_center.y + .55*sin(a), .28))
    end = Vector((life_center.x + 4.0*cos(a), life_center.y + 3.2*sin(a), .04))
    mid = start.lerp(end, .55) + Vector((.18*cos(a + .7), .18*sin(a + .7), .28))
    cylinder(life_roots, start, mid, .32, 9, 0, .20)
    cylinder(life_roots, mid, end, .20, 9, 0, .045)
part('Drzewo Życia | korzenie', life_roots,
     noisy('Korzenie | Drzewo Życia', (.08, .035, .028), (.24, .095, .055), 5, bump=.5))
# ---------------------------------------------------------------- 5. barn, walnut and the corn field
# The walnut leans: a high crown over the trunk, a low bough towards the barn and another over the corn.
for j,(x,y,h,r,clear,n) in enumerate([(187.4,2.4,8.0,3.3,3.1,6200),(183.9,1.9,5.4,2.5,1.5,3600),(190.6,2.9,5.9,2.6,1.7,3800),(187.6,5.2,6.4,2.9,2.2,3000),(188.4,.3,5.0,2.0,2.1,2200)]):
    lobed('Orzech przy spichlerzu %d'%j,x,y,h,r,7501+j,(.17,.37,.045),n,clear,.30 if j == 0 else .06,6,(.20,.32))
bm = bmesh.new()
for tip in [(184.2,1.9,3.0),(190.3,2.9,3.2),(187.6,4.8,3.7),(188.3,.7,3.2)]:
    a = Vector((187.4,2.4,1.25)); b = Vector(tip); mid = a.lerp(b,.5)+Vector((0,0,.28))
    cylinder(bm,a,mid,.17,9,0,.12); cylinder(bm,mid,b,.12,8,0,.06)
part('Orzech przy spichlerzu | konary',bm,M['bark'])
lobed('Mirabelka za spichlerzem',168.8,8.2,5.4,3.1,7502,(.165,.27,.06),5200,.7,.16,6,(.15,.24))
lobed('Drzewo za tunelami 1',176,60,8.5,4.6,7503,(.14,.29,.045),4000,1.2,.2,6,(.25,.4))
corn = noisy('Zboże',(.045,.170,.022),(.095,.285,.042),2.2,bump=.7,bump_scale=22)
bm = bmesh.new()
prism(bm,[(183.2,-1.5),(201.8,-1.5),(201.4,22),(198.8,46),(166,46),(176,24),(183,11)],'z',-.02,.006)
prism(bm,[(184.5,9),(200.9,9),(198.6,45),(168,45),(177,25)],'z',.0,.40)
part('Zboże za chodnikiem',bm,corn)
blades('GrassCorn',scatter([(183,-6.0),(202,-5.9),(201,10),(184,10)],150,71),.40,(.085,.32,.03),72,.011)
for j in range(4):
    tunnel('Tunele za polem %d'%j,158+j*9.4,166.6+j*9.4,49+1.2*j,3.6,film)
for j in range(2):
    tunnel('Tunele za drzewem %d'%j,172-6*j,196-6*j,57+9*j,3.4,film)

# ---------------------------------------------------------------- 6. orchard and the view on the field side
fence_run('Sad | siatka przy drodze',[(228.6,-18.35),(255,-18.4),(288,-18.7)],1.38,2.55,M['post_green'],wire_green)
dead = noisy('Uschnięte chwasty',(.105,.066,.036),(.27,.165,.085),9,bump=.6)
strip = [(226.5,-20.9),(252,-20.6),(268,-21),(268,-17.7),(246,-16.6),(229,-16.9)]
worn('Pas uschniętych chwastów',scatter(strip,1.9,81),.62,dead,82,.004)
blades('GrassDead',scatter(strip,46,83),.26,(.40,.19,.12),84,.007)
blades('GrassDeadPale',scatter(strip,30,85),.34,(.40,.29,.21),86,.006)
grass('GrassOrchardEdge',226.5,288,-18.3,-15.2,70,hmul=1.75,seed=182,flowers=lambda x,y: True)
for row in range(5):
    y = -23.4-row*4.1
    for k in range(5):                                       # three trees to one object
        bm = bmesh.new(); core = bmesh.new(); stem = bmesh.new(); cl = bm.loops.layers.color.new('Col')
        for t in range(3):
            x = 232.5+row*.7+(k*3+t)*3.55+field.uniform(-.3,.3)
            yy = y+field.uniform(-.25,.25)
            hh = field.uniform(2.1,3.0)
            cylinder(stem,(x,yy,0),(x+field.uniform(-.1,.1),yy,hh*.72),.055,7,0,.03)
            for _ in range(6 if row < 3 else 4):
                c = Vector((x+field.uniform(-1.05,1.05),yy+field.uniform(-.9,.9),hh*field.uniform(.28,.86)))
                b = field.uniform(.42,.68)
                bmesh.ops.create_icosphere(core,subdivisions=2,radius=b*.55,matrix=Matrix.Translation(c))
                for _ in range(230 if row < 2 else 130):
                    d = Vector((field.gauss(0,1),field.gauss(0,1),field.gauss(.1,1))).normalized()
                    p = c+d*b*field.uniform(.75,1.12)
                    s = field.uniform(.5,1)
                    leaf(bm,cl,p,d+Vector((field.uniform(-.7,.7),field.uniform(-.7,.7),field.uniform(0,.7))),
                         field.uniform(.13,.19)*(1 if row < 2 else 1.35),jitter_col((.23*s,.40*s,.085*s),.2,field),IVY_SHAPE,field)
        name = 'Sad koło boiska %d-%d'%(row,k)
        make_obj(name+'_trunk',stem,M['bark'],c=route)
        make_obj(name+'_core',core,M['lilac_core'],c=route)
        foliage_obj(name+'_leaves',bm)
lobed('Młode drzewo przy drodze',262.6,-19.0,3.3,1.15,7601,(.25,.46,.06),2600,.25,.05,6,(.12,.18))
blocks('Szary parkan',[(226.8+k*1.02,227.8+k*1.02,-32.6,-32.54,.05,2.1) for k in range(7)],[noisy('Blacha parkanu',(.17,.20,.23),(.30,.33,.36),6)])
shrub('Zarośla za przybudówką 0',228.6,-24.6,1.6,(.115,.215,.05),2000,7610,squash=1.2)
shrub('Zarośla za przybudówką 1',230.7,-26.2,1.35,(.13,.23,.05),1600,7611,squash=1.1)
lobed('Czerwone drzewo',211.5,-37.5,6.2,2.7,7602,(.17,.065,.06),4200,.8,.15,6,(.2,.3))
lobed('Lipa za sadem',212,-66,10.5,5.6,7603,(.17,.35,.05),6000,.8,.3,8,(.3,.45))
gable_body('Długi magazyn',0,34,-9,0,5.0,6.4,M['pvc'])
gable_roof('Długi magazyn | dach',0,34,-9,0,5.0,6.4,M['metal_light'],.4,.3)
blocks('Długi magazyn | okna',[(1.5+k*2.7,3.3+k*2.7,.0,.05,2.4,3.4) for k in range(12)],[edge])
store = Matrix.Translation((196,-62,0)) @ Matrix.Rotation(math.radians(-72),4,'Z')
for ob in scene.objects:
    if ob.name.startswith('Długi magazyn'):
        ob.matrix_world = store
for j in range(9):
    p = store @ Vector((2+j*3.6,3.2,0))
    thuja('Tuje przy magazynie %d'%j,p.x,p.y,3.4,.75,1500,7620+j)
for j, (x, y, h, r) in enumerate([(243,-96,15,6.5),(256,-100,17,7),(268,-97,14,6),(232,-104,13,6),(222,-98,10,5),(278,-104,15,6.4)]):
    lobed('Zagajnik za sadem %d'%j,x,y,h,r,7640+j,(.12,.25,.045),4600,1,.3,7,(.34,.5))

# ---------------------------------------------------------------- 7. packing shed, old entry and the far bank
grit = M['sand']
stonework('Stary wjazd przy hali',[(160.3,167.8,-20.7,-15.3,-.06,.013)],aggregate)
worn('Ceglany gruz',[(field.uniform(160.6,167.4),field.uniform(-20.4,-16.2)) for _ in range(70)],.32,noisy('Gruz ceglany',(.20,.085,.045),(.42,.20,.12),20,bump=.5),91,.016)
blocks('Betonowe krawędzie wjazdu',[(159.55,159.8,-17.6,-15.5,0,.17),(160.75,160.95,-17.3,-15.35,0,.09)],[M['concrete']],.02)
blades('GrassOldDrive',scatter([(160,-20.6),(168,-20.6),(168,-15.2),(160,-15.2)],55,92),.22,(.14,.29,.05),93)
for j, (x, y, r, sq) in enumerate([(176.2,-20.9,1.9,1.15),(178.3,-20.6,1.7,1.0),(174.6,-21.2,1.6,1.2)]):
    shrub('Krzew przy żywopłocie %d'%j,x,y,r,(.095,.215,.032),2300,7700+j,squash=sq)
lobed('Klon przy hali',150.8,-23.6,8.6,3.2,7710,(.20,.42,.045),6000,1.6,.14,7,(.22,.34))
lobed('Czerwony klon przy hali',146.2,-22.4,8.2,3.3,7711,(.15,.05,.055),6000,1.2,.15,7,(.2,.3))
lobed('Klon przy wjeździe',141.8,-20.8,7.4,3.0,7712,(.22,.40,.05),5200,1.5,.14,6,(.22,.34))
lobed('Dąb przy bramie 0',122.8,-23.2,9.2,4.2,7713,(.22,.43,.05),7000,2.2,.2,8,(.22,.34))
lobed('Klon bramy',126.8,-24.4,8.2,3.2,861,(.22,.43,.05),5000,2.0,.15,7,(.2,.32))
lobed('Drzewo przy znaku',116.3,-22.6,7.4,3.1,7714,(.22,.42,.05),4600,1.9,.15,7,(.2,.32))
thuja('Iglak bramy 2',142.6,-24.6,10.5,2.4,8000,7715)
bm = bmesh.new()
cylinder(bm,(123.9,-17.6,0),(123.9,-17.6,1.0),.066,12)
cylinder(bm,(123.9,-17.6,.99),(123.9,-17.6,1.12),.105,12,0,.035)
cylinder(bm,(123.73,-17.6,.84),(124.07,-17.6,.84),.06,12)
box(bm,124.5,124.62,-17.65,-17.58,0,.68,1)
part('Hydrant przy bramie hali',bm,[M['flag_red'],blue])
# Shallow ditch behind the verge: a dark wet line in taller grass.
bm = bmesh.new()
last = None
for k in range(140):
    x = 168.8+k*.25
    y = -16.35+.10*sin(k*.31)+.05*sin(k*.83)
    w = .13+.05*sin(k*.57)
    pair = [bm.verts.new((x,y-w,.004)),bm.verts.new((x,y+w,.004))]
    if last:
        bm.faces.new([last[0],pair[0],pair[1],last[1]])
    last = pair
part('Rów | dno',bm,noisy('Mokra ziemia',(.022,.017,.011),(.065,.05,.032),7))
blades('GrassDitch',[(168.8+field.random()*34.8,-16.35+field.gauss(0,.33)) for _ in range(5200)],.21,(.10,.27,.03),95)

grass('GrassVergeEast',117,190,-8.0,-6.35,270,seed=951,hmul=.95,flowers=lambda x,y: True,
      skip=lambda x,y: 163.7 < x < 168.2 or 137 < x < 140.8 or (x > 181.2 and y > -6.4-(x-181.2)*.181) or (x < 129 and y > -7.21+(x-117.4)*.078))
worn('Wytarte pobocze przy garażu',[(field.uniform(127.5,136.8),-7.75+abs(field.gauss(0,.24))) for _ in range(420)],.085,sandy,953)
grass('GrassHallGate',118.5,130.2,-19.8,-14.7,120,seed=954,hmul=2.4,flowers=lambda x,y: True)
gravelly = bpy.data.materials['Jasny tłuczeń']
worn('Brzegi wjazdu do hali',[(130.9+field.gauss(0,.35),field.uniform(-19,-15)) for _ in range(34)]+[(138.1+field.gauss(0,.35),field.uniform(-21,-15)) for _ in range(34)],.42,gravelly,955,.010)
worn('Mokry ślad na wjeździe',[(133.3+.35*k*.12+field.gauss(0,.24),-15.4-k*.28) for k in range(26)]+[(135.6+field.gauss(0,.3),-16.5-k*.4) for k in range(12)],.55,noisy('Mokry tłuczeń',(.045,.036,.026),(.115,.095,.07),9,rough=.35),956,.0185)
grass('GrassPitchEdge',197,284,-6.42,-4.3,120,seed=952,hmul=1.15,flowers=lambda x,y: True,skip=lambda x,y: 218.6 < x < 221.1)

# ---------------------------------------------------------------- 8. blue tunnel by the stone house
# The recording shows low scrub, one old tree and the tunnel here; earlier guesses at the wood go.
for ob in list(scene.objects):
    if ob.name.startswith(('Korony przy łuku 0','Korony przy łuku 3','Sad przy drodze','Sad przy dwunastce 5','Roadside canopy 10','Roadside canopy 08')):
        bpy.data.objects.remove(ob,do_unlink=True)
lobed('Stara jabłoń przy znaku',107.2,-24.5,8.6,4.3,7720,(.20,.36,.055),4200,2.5,.32,8,(.18,.3))
for j,(x,y,h,r) in enumerate([(98,-46,9,4.2),(92,-47.5,10,4.4),(86,-46,8.5,4),(80,-41,8,3.8),(105,-48,9,4.4),(113,-47,8.5,4.2),(120,-41,9,4.3)]):
    lobed('Zadrzewienie za tunelem %d'%j,x,y,h,r,7730+j,(.19,.37,.05),2800,.7,.2,6,(.28,.42))
tunnel('Tunel za sadem',83.5,112.2,-39.6,4.1,
       noisy('Niebieska folia',(.18,.32,.4),(.58,.73,.77),2,rough=.27))
for j in range(6,8):                                         # the meadow by number 13 is open in the second recording
    shrub('Zarośla przed tunelem %d'%j,75+j*2.35,-20.3+.64*sin(j),1.34+.43*cos(j),
          (.095,.187,.024),1600,3301+j,squash=1.22 if j < 4 else .48)
for j,(x,y,rr_,sq) in enumerate([(86.4,-22,2.3,1.2),(89.6,-21.6,1.9,1.1),(92.4,-22.4,1.7,1.0),(96,-23,1.5,.9)]):
    shrub('Zarośla przy tunelu %d'%j,x,y,rr_,(.15,.30,.045),2100,7760+j,squash=sq)
rusty = noisy('Zardzewiała rama',(.05,.024,.016),(.125,.06,.04),12)
for name in ('Brama lewa_posts','Brama prawa_posts'):
    scene.objects[name].data.materials[0] = rusty
for ob in set(scene.objects)-before:
    if route not in ob.users_collection:
        for c in list(ob.users_collection):
            c.objects.unlink(ob)
        route.objects.link(ob)
for ob in scene.objects:                                     # the fence of number 12 is black, not green
    if ob.name.startswith('12 | siatka') and ob.name.endswith('_mesh'):
        ob.data.materials[0] = wire_dark
