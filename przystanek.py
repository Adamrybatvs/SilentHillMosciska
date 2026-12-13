"""Wjazd między szeregowcami i przystanek. Oś X biegnie wzdłuż drogi."""
west=coll("Mościska | podwórze i przystanek")
pr=random.Random(4379)
tin=M['metal_anthracite']
silver=simple('Srebrny lakier',(.365,.39,.39),.28,.39)
dust=pbr('Ujeżdżona ziemia','rough_concrete',tint=(1.03,.857,.654),scale_mul=.86,dirt=.44) if MANIFEST else M['sand']
clay=noisy('Rdzawa blacha',(.071,.018,.009),(.275,.082,.043),4)
lime=noisy('Kremowa farba',(.47,.37,.183),(.78,.68,.366),6)
wood=M['wood_dark']
def stones(bm,x,y,z,rx,ry,rz,mi=0):
    # Low, uneven fieldstones with a flattened underside
    loops=[]
    for h,s in [(-.42,.77),(.17,1),(.8,.57)]:
        row=[]
        for i in range(7):
            a=math.tau*i/7
            scale=s*pr.uniform(.86,1.14)
            row.append(bm.verts.new((x+rx*scale*sin(a),y+ry*scale*cos(a),z+rz*(h+pr.uniform(-.12,.12)))))
        loops.append(row)
    for a,b in zip(loops,loops[1:]):
        for i in range(7):
            bm.faces.new([a[i-1],a[i],b[i],b[i-1]]).material_index=mi
    for ring in [loops[0],loops[-1]]:bm.faces.new(ring).material_index=mi

# A flared entrance, a worn pair of tyre tracks and a shared turning area.
bm=bmesh.new()
prism(bm,[(-71.81,ROAD_Y1),(-63.52,ROAD_Y1),(-64.59,-2),(-64.2,6),(-63.1,10),(-68.47,10),(-67.9,1),(-68.37,-3.6)],'z',-.1,.017)
prism(bm,[(-68.47,9.95),(-50,9.95),(-50,13.2),(-62,13.2),(-63.35,19.5),(-71.8,19.5)],'z',-.11,.019)
for side in [-1,1]:
    left=[];right=[]
    for j in range(46):
        y=ROAD_Y1+j*.43
        x=-66.25+.32*sin(y*.235)+side*.84
        width=.212+pr.uniform(-.101,.103)
        left.append((x-width,y))
        right.append((x+width,y))
    prism(bm,left+right[::-1],'z',.018,.024,1)
for j in range(390):
    y=pr.uniform(-8,9.9)
    x=pr.uniform(-67.84,-64.66)
    r=pr.uniform(.012,.061)
    stones(bm,x,y,.022,r,r*.79,r*.35,pr.randrange(2,4))
detail('Wjazd | szuter i koleiny',bm,[aggregate,dust,M['stone'],M['sand']])
estate('Srebrne auto na podwórzu',-66.46,15.92,84,silver)
stonework('Garaże w głębi',[(-63.1,-50,13.28,19.75,0,3.54),(-63.29,-49.8,13.02,19.98,3.54,3.69,1),
    (-74.1,-62.2,23.14,23.38,0,2.85),(-74.2,-62.1,19.83,23.62,2.85,3,2)],[worn,edge,clay])
casements('Okienka warsztatu',[(x,1.31,1.02,.68,'') for x in [-61.77,-56.59,-51.32]],13.28,-1)
bm=bmesh.new()
for x in [-59.27,-54.1]:
    box(bm,x-1.42,x+1.42,13.19,13.28,.01,2.55,0)
    for j in range(19):
        u=x-1.36+j*.146
        box(bm,u,u+.026,13.158,13.194,.01,2.55,1)
for x in [-73.9,-71.1,-68.2,-65.38,-62.36]:
    box(bm,x-.073,x+.073,20.04,20.19,0,2.9,2)
box(bm,-74,-62.19,20,20.11,2.61,2.84,2)
for i in range(7):box(bm,-74,-62.19,20.25+i*.52,20.32+i*.52,2.72,2.86,2)
detail('Drzwi i drewniane podpory',bm,[M['metal_brown'],clay,wood])
def logs(name,x,y,n):
    bm=bmesh.new()
    for j in range(n):
        for k in range(n+3-j):
            a=x+.235*(k-(n+2-j)*.5)
            b=y+pr.uniform(-.14,.12)
            h=.116+j*.202
            r=pr.uniform(.087,.121)
            cylinder(bm,(a,b-.88,h),(a,b+.88,h),r,9)
            for d in [-1,1]:
                cylinder(bm,(a,b+.879*d,h),(a,b+.885*d,h),r*.85,9,pr.choice([1,2]))
    detail(name,bm,[M['bark'],dust,M['frame_brown']])
logs('Drewno pod wiatą',-69.54,21.51,6)
logs('Drwa na skraju polany',-63.89,-35.28,6)
logs('Drugi stos',-65.91,-37.4,4)

# Entrance, small vents and plaster details on the opposite end wall.
stonework('Wejście | murki i stopnie',[(HX0-1.12,HX0-.24,3.12,4.62,0,.129),
    (HX0-1.09,HX0,3,3.19,0,1.21),(HX0-1.09,HX0,4.55,4.76,0,1.21),
    (HX0-.82,HX0,3.16,4.56,.14,.29),(HX0-.53,HX0,3.16,4.56,.29,.45),
    (HX0-.18,HX0-.078,3.36,4.32,.45,2.33,1)], [M['concrete'],wood])
casements('Okienka na szczycie',[(y,4.3,.28,.46,'') for y in (1.63,6.17)],HX0-.009,-1,'x')
stonework('Skrzynka przy siedemnastce',[(-61.65,-61.27,-4.71,-4.43,0,.95),(-61.68,-61.24,-4.74,-4.4,.95,1,1),
    (-61.52,-61.42,-4.722,-4.71,.69,.79,1)],[white,edge])
bm=bmesh.new()
box(bm,-50.4,-49.57,-1.03,-.57,3.54,4.11)
cylinder(bm,(-50.12,-1.03,3.83),(-50.12,-1.047,3.83),.211,24,1)
for j in range(-5,6):
    box(bm,-50.33,-49.91,-1.063,-1.047,3.822+j*.035,3.832+j*.035,2)
detail('Chłodzenie siedemnastki',bm,[M['pvc'],edge,M['metal']])
for i,x in enumerate([-60.47,-58.72,-56.26]):
    shrub('Krzewy przy siedemnastce',x,-1.96,.68,(.087,.167,.033),1500,713+i,flower=((.69,.2,.29),.1))

# Garden at the light green end of the row.
casements('Szczyt nad ogrodem',[(1.73,4,.48,.96,''),(4.36,4.08,1.12,1.16,'lace')],-69.8,1,'x')
bm=bmesh.new()
dish(bm,-79.04,-.69,2.64,.407,-.59)
dish(bm,-95.12,-.69,2.32,.315,.21)
detail('Grafitowe anteny',bm,tin)
bm=bmesh.new()
dish(bm,0,0,4.32,.309,-.68)
bmesh.ops.transform(bm,verts=bm.verts[:],matrix=Matrix.Translation((-69.8,5.55,0))@Matrix.Rotation(pi/2,4,'Z'))
detail('Antena od podwórza',bm,white)
for i in range(9):
    x=-80.1+i*1.1
    wire('Girlanda pod okapem',sag((x,-.781,2.891),(x+1.1,-.781,2.891),.158,9))
stonework('Jasny grys w ogródku',[(-77.13,-69.84,-4.14,-.71,-.1,.027)],M['sand'])
chainlink('Powrót siatki',(-68.5,-4.18),(-68.5,8.48),1.04,2.1,kerb=False)
bpy.data.objects['Powrót siatki_posts'].data.materials[0]=redframe
bm=bmesh.new()
box(bm,-103,-68.5,-4.218,-4.15,1,1.054)
box(bm,-68.54,-68.46,-4.19,8.49,1,1.05)
for j in range(13):
    x=-69.78+j*.091
    box(bm,x,x+.074,-3.9,-3.85,.035,.43,1)
    prism(bm,[(x,.43),(x+.037,.519),(x+.074,.43)],'y',-3.9,-3.85,1)
for j in range(95):
    stones(bm,-68.35+pr.uniform(-.056,.055),-4.1+j*.132,.06,.113,.088,pr.uniform(.08,.14),2)
for y in [.18,3.54]:
    box(bm,-68.33,-68.23,y-.051,y+.051,0,2.32,1)
    beam(bm,(-68.28,y,1.76),(-68.93,y,2.43),.076,1)
    beam(bm,(-69.88,y,2.63),(-68.1,y,2.24),.094,1)
box(bm,-68.31,-68.22,.11,3.63,2.26,2.34,1)
detail('Ogródek | kamienie, sztachety i podpory',bm,[redframe,M['frame_brown'],M['stone']])
roof_plane('Daszek z poliwęglanu',[(-69.85,-.13),(-68.04,-.13),(-68.04,3.85),(-69.85,3.85)],lambda x,y:2.72-.217*(x+69.85),M['metal'],c=west)
for j in range(11):
    shrub('Bukszpan',-69.07,-3.14+j*.98,.567,(.115,.219,.019),1350,880+j,squash=1.38 if j%4 else 1.86)
shrub('Złoty krzew',-68.86,4.8,1.14,(.398,.36,.025),4200,551,squash=1.18,flower=((.93,.418,.016),.55))
thuja('Zieleń na narożniku',-69.31,7.47,5.26,1.24,6200,493)
bm=bmesh.new()
for x in [-78.16,-77.04,-73.54,-72.56]:
    box(bm,x-.28,x+.28,-1.03,-.72,.56,.766)
    for j in range(21):
        u=x+pr.uniform(-.268,.268)
        stones(bm,u,-.912+pr.uniform(-.12,.12),pr.uniform(.74,.833),.072,.075,.09,pr.choice([1,1,1,2,4,5]))
detail('Skrzynki z pelargoniami',bm,[wood,M['post_green']]+flower_colors)
bm=bmesh.new()
x=-75.3
cylinder(bm,(x,-2.27,.03),(x,-2.27,1.03),.36,8,0,r1=.223)
cylinder(bm,(x,-2.27,1.03),(x,-2.27,1.36),.31,8,1,r1=.015)
for j in range(4):
    a=j*pi/2+.39
    def vane(r,o=0):return (x+r*cos(a)-o*sin(a),-2.638,1.18+r*sin(a)+o*cos(a))
    beam(bm,vane(0),vane(.63),.042,0)
    for k in range(5):beam(bm,vane(.32+.074*k),vane(.32+.074*k,.172),.035,0)
    beam(bm,vane(.32,.172),vane(.621,.172),.028,0)
cylinder(bm,(x,-2.65,1.18),(x,-2.27,1.18),.062,12,1)
for x in [-76.53,-74.18,-71.46]:
    stones(bm,x,-3.33,.163,.235,.158,.164,2)
    cylinder(bm,(x+.125,-3.33,.18),(x+.245,-3.33,.46),.055,9,2,r1=.036)
    stones(bm,x+.254,-3.33,.482,.084,.063,.078,2)
    cylinder(bm,(x+.29,-3.33,.486),(x+.39,-3.33,.445),.041,8,3,r1=.009)
detail('Wiatraczek i gąski w ogródku',bm,[wood,redframe,white,flower_colors[1]])

# Low apartment block and the red roof beyond the western gable.
# Open grass between the birch and the shelter. Keep the centre unobstructed.
for i,(x,y,h,r) in enumerate([(-70.4,-26.94,3.97,2.02),(-82.3,-28.87,3.97,2.61),(-51.5,-35.89,4.61,2.84),
        (-86.69,-31.25,4.75,4.05),(-94.24,-39.4,5.43,4.28),(-97.1,-41.54,6.11,5.17),
        (-149,-39,6.76,4.72),(-116,43,5.86,5.07),(-126.4,19,6.2,5.65)]):
    tree('Zadrzewienie skraju %d'%i,x,y,h,r,907+i)
birch_tree('Wierzba nad rowem',-72.7,-44.12,10.6)
grass('Kępy w rowie',-78,-70,-25.5,-21.7,140,skip=lambda x,y:y>-23+sin(x*1.7),seed=723,hmul=4.4,flowers=lambda x,y:True)
bm=bmesh.new()
for j in range(250):
    x=pr.uniform(-72.3,-69.6)
    y=pr.uniform(-34.4,-32.84)
    t=max(.05,1-((x+71)/1.61)**2-((y+33.6)/1.1)**2)
    z=pr.uniform(.06,t*.98)
    cylinder(bm,(x-.61,y,z),(x+.65,y+pr.uniform(-.63,.63),z+pr.uniform(.04,.44)),pr.uniform(.013,.055),6,0,r1=.009)
cylinder(bm,(-68.3,-32,.17),(-69,-31.3,.16),.157,10)
cylinder(bm,(-68.3,-32,.17),(-68.29,-32.01,.17),.132,10,1)
detail('Gałęzie i pień',bm,[M['bark'],dust])
bm=bmesh.new()
for j in range(6):box(bm,-55.14,-53.32,-24.39,-23.32,.11+j*.115,.14+j*.115)
for j in range(21):
    x=-55.21+j*.092
    h=pr.uniform(.93,1.023)
    prism(bm,[(-24.51,.79),(-24.51,h),(-23.87,h+.125),(-23.22,h),(-23.22,pr.uniform(.61,.86)),(-23.32,.79)],'x',x,x+.095)
detail('Czarna plandeka',bm,M['black_metal'])
# Concrete distribution poles and the low utility hut in the orchard.
bm=bmesh.new()
beam(bm,(-98.72,PY,0),(-96.7,PY,8.58),.174)
# Both sloping concrete webs have through slots between transverse ribs.
for offset in (0,-1.94):
    def web(t,dy=0):return (orchard_x+offset*(1-t),orchard_y+dy,9*t)
    for dy in (-.078,.078):
        beam(bm,web(0,dy),web(1,dy),.094)
    for k in range(15):beam(bm,web(k/15,-.078),web(k/15,.078),.12)
beam(bm,web(.6),(orchard_x,orchard_y,5.4),.065,1)
for x,y in [(orchard_x,orchard_y),(-96.7,PY)]:
    for d in (-1,1):
        for j in range(3):
            cylinder(bm,(x,y,7.82+j*.325),(x+d*.4,y,7.82+j*.325),.025,7,1)
            cylinder(bm,(x+d*.38,y,7.82+j*.325),(x+d*.38,y,7.96+j*.325),.061,8,2)
detail('Zastrzały i izolatory',bm,[M['pole'],edge,white])
for d in (-.38,.38):
    wire('Przewód za przystankiem',sag((orchard_x+d,orchard_y,8.56),(-75+d,-65,8.57),.88))
plumbing('Słup polny',[(.113,[(-75,-65,0),(-75,-65,8.7)]),(.044,[(-75.48,-65,8.54),(-74.52,-65,8.54)])],M['pole'])
stonework('Budynek pod drzewami',[(-81.25,-75.87,-35.1,-30.36,0,2.92),(-81.37,-75.71,-35.2,-30.14,2.92,3.05,1),
    (-80.88,-79.41,-30.37,-30.3,0,2.25,2)],[M['render_khaki'],edge,wood])
for j in range(5):shrub('Podszyt przy wiacie',-80.1-j*.91,-24.78,.91,(.093,.204,.052),1100,270+j,squash=1.28)

# White limewash over staggered masonry and pale yellow inner faces.
a,b=-84.7,-79.88
back,front=-23.1,-20.3
cream=noisy('Bielona cegła',(.574,.551,.46),(.866,.828,.759),5)
apron=M['concrete']
bm=bmesh.new()
box(bm,a,b,back,back+.24,.06,2.52)
box(bm,a+.22,b-.22,back+.24,back+.252,.06,2.52,1)
for side in [a,b-.23]:
    prism(bm,[(back+.19,.07),(front-.456,.07),(front,2.51),(back+.19,2.51)],'x',side,side+.23)
for j in range(29):
    h=.092+.083*j
    for side in [a,b-.23]:
        y=back-.14*(j%2)
        while y<front-.458+h*.187:
            lo=max(y,back)
            hi=min(y+.266,front-.458+h*.187)
            if hi-lo>.01:
                box(bm,side-.01,side+.241,lo,hi,h,h+.078,2 if pr.random()<.93 else 3)
                ix=side+.241 if side==a else side-.018
                box(bm,ix,ix+.007,lo,hi,h,h+.078,1)
            y+=.272
    for k in range(17):
        x=a+.23+.268*k-.134*(j%2)
        if x+.262>b-.21:continue
        box(bm,x,x+.262,back+.252,back+.261,h,h+.078,1)
detail('Przystanek | murowane boki',bm,[M['render_beige'],lime,cream,white])
# Hand-sprayed graffiti on the inner and outer walls of the bus shelter.
spray_black=noisy('Spray czarny',(.012,.012,.014),(.055,.055,.062),18,rough=.86)
spray_red=noisy('Spray czerwony',(.28,.018,.015),(.58,.048,.038),16,rough=.82)
spray_blue=noisy('Spray niebieski',(.018,.055,.28),(.048,.135,.55),16,rough=.84)
GLYPHS={
    'A':[[(.05,0),(.5,1),(.95,0)],[(.22,.38),(.78,.38)]],
    'B':[[(.1,0),(.1,1),(.68,1),(.85,.82),(.72,.54),(.1,.52)],[(.68,.52),(.9,.32),(.75,0),(.1,0)]],
    'C':[[(.88,.85),(.55,1),(.18,.78),(.12,.32),(.38,0),(.88,.14)]],
    'Ć':[[(.88,.85),(.55,1),(.18,.78),(.12,.32),(.38,0),(.88,.14)],[(.42,1.12),(.72,1.30)]],
    'E':[[(.85,1),(.12,1),(.12,0),(.88,0)],[(.12,.52),(.72,.52)]],
    'H':[[(.12,0),(.12,1)],[(.88,0),(.88,1)],[(.12,.52),(.88,.52)]],
    'I':[[(.5,0),(.5,1)],[(.25,1),(.75,1)],[(.25,0),(.75,0)]],
    'J':[[(.2,1),(.82,1)],[(.68,1),(.68,.24),(.45,0),(.15,.18)]],
    'K':[[(.12,0),(.12,1)],[(.88,1),(.14,.48),(.92,0)]],
    'L':[[(.15,1),(.15,0),(.88,0)]],
    'Ł':[[(.15,1),(.15,0),(.88,0)],[(.02,.42),(.58,.62)]],
    'M':[[(.08,0),(.12,1),(.5,.36),(.88,1),(.92,0)]],
    'O':[[(.5,1),(.14,.76),(.14,.24),(.5,0),(.86,.24),(.86,.76),(.5,1)]],
    'S':[[(.86,.86),(.55,1),(.16,.84),(.22,.56),(.78,.44),(.84,.16),(.48,0),(.12,.16)]],
    'Ś':[[(.86,.86),(.55,1),(.16,.84),(.22,.56),(.78,.44),(.84,.16),(.48,0),(.12,.16)],[(.42,1.12),(.72,1.30)]],
    'T':[[(.06,1),(.94,1)],[(.5,1),(.5,0)]],
    'U':[[(.14,1),(.14,.26),(.42,0),(.68,0),(.86,.26),(.86,1)]],
    'Y':[[(.1,1),(.5,.48),(.9,1)],[(.5,.48),(.5,0)]],
    '+':[[(.5,.18),(.5,.82)],[(.18,.5),(.82,.5)]],
    '0':[[(.5,1),(.18,.78),(.18,.22),(.5,0),(.82,.22),(.82,.78),(.5,1)]],
    '1':[[(.28,.76),(.55,1),(.55,0)],[(.25,0),(.82,0)]],
    '2':[[(.16,.78),(.48,1),(.84,.78),(.78,.52),(.16,0),(.88,0)]],
    '5':[[(.82,1),(.2,1),(.16,.56),(.62,.6),(.86,.36),(.68,0),(.18,.12)]],
    '9':[[(.82,.64),(.52,1),(.18,.78),(.24,.48),(.78,.54),(.82,.64),(.78,.18),(.42,0),(.18,.12)]],
    '♥':[[(.5,.14),(.14,.58),(.24,.88),(.5,.72),(.76,.88),(.86,.58),(.5,.14)]],
}
bm=bmesh.new()
def paint_stroke(p0,p1,normal,w,mi):
    # Flat paint ribbon flush on the masonry wall.
    d=Vector(p1)-Vector(p0)
    L=d.length
    if L<1e-4:return
    n=Vector(normal).normalized()
    side=d.normalized().cross(n).normalized()*(w*.5)
    t=n*.004
    v=[bm.verts.new(Vector(p0)-side),bm.verts.new(Vector(p0)+side),
       bm.verts.new(Vector(p1)+side),bm.verts.new(Vector(p1)-side),
       bm.verts.new(Vector(p0)-side+t),bm.verts.new(Vector(p0)+side+t),
       bm.verts.new(Vector(p1)+side+t),bm.verts.new(Vector(p1)-side+t)]
    for idx in [(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
        bm.faces.new([v[i] for i in idx]).material_index=mi
def spray_text(text,origin,u_dir,normal,h,w_step,stroke_w,mi,tilt=0.0,drips=True):
    o=Vector(origin); ud=Vector(u_dir).normalized(); n=Vector(normal).normalized()
    cursor=0.0
    for ch in text:
        if ch==' ':
            cursor+=w_step*.58
            continue
        strokes=GLYPHS.get(ch,[])
        gw=w_step*.78
        for poly in strokes:
            pts=[]
            for u,v in poly:
                jx=pr.uniform(-.018,.018)*gw
                jz=pr.uniform(-.018,.018)*h
                cu=cursor+u*gw+jx
                cz=v*h+cu*tilt+jz
                pts.append(o+ud*cu+Vector((0,0,cz)))
            for p0,p1 in zip(pts,pts[1:]):
                paint_stroke(p0,p1,n,stroke_w*pr.uniform(.86,1.15),mi)
            if drips and pr.random()<.28:
                dp=pts[pr.randrange(len(pts))]
                paint_stroke(dp,dp-Vector((0,0,pr.uniform(.06,.18))),n,stroke_w*.32,mi)
            if pr.random()<.45:
                sp=pts[pr.randrange(len(pts))]+ud*pr.uniform(-.05,.05)+Vector((0,0,pr.uniform(-.04,.04)))
                paint_stroke(sp,sp+ud*.008+Vector((0,0,.008)),n,stroke_w*.28,mi)
        cursor+=w_step
# 1. Back inner wall (facing +y, left-to-right is -x): bold black "JEBAĆ TUSKA" + red "MOŚCISKA"
spray_text('JEBAĆ TUSKA',(-80.72,back+.267,1.48),(-1,0,0),(0,1,0),.32,.285,.028,0,tilt=.022)
spray_text('MOŚCISKA',(-82.45,back+.267,1.18),(-1,0,0),(0,1,0),.18,.165,.019,1,tilt=-.015)
paint_stroke((-82.42,back+.267,1.14),(-83.82,back+.267,1.16),(0,1,0),.015,1)
# 2. East inner side wall (facing -x, left-to-right is -y): blue "TU BYŁEM" + "2025"
spray_text('TU BYŁEM',(b-.254,-21.12,1.62),(0,-1,0),(-1,0,0),.22,.18,.021,2,tilt=.02)
spray_text('2025',(b-.254,-21.38,1.30),(0,-1,0),(-1,0,0),.20,.17,.020,2,tilt=-.015)
# 3. West inner side wall (facing +x, left-to-right is +y): red "K+A ♥" + black "1999"
spray_text('K+A ♥',(a+.254,-22.42,1.58),(0,1,0),(1,0,0),.23,.20,.022,1,tilt=.015)
spray_text('1999',(a+.254,-22.25,1.22),(0,1,0),(1,0,0),.19,.16,.019,0,tilt=-.01)
# 4. Outer east white-brick wall (facing +x, left-to-right is +y): blue "LECH"
spray_text('LECH',(b+.017,-22.35,1.34),(0,1,0),(1,0,0),.32,.28,.027,2,tilt=.025)
detail('Przystanek | graffiti',bm,[spray_black,spray_red,spray_blue])
brown=noisy('Okap wiaty',(.062,.021,.013),(.158,.058,.031),4)
bm=bmesh.new()
box(bm,a-.22,b+.22,back-.28,front+.51,2.52,2.79)
box(bm,a-.24,b+.24,back-.3,front+.53,2.789,2.83,1)
box(bm,a-.16,b+.16,back-.19,front+.485,2.49,2.52,2)
for j in range(68):
    x=a-.22+j*.078
    box(bm,x,x+.019,front+.51,front+.534,2.51,2.79)
for x in [a-.22,b+.22]:
    for j in range(46):
        y=back-.27+j*.078
        box(bm,x-.013,x+.013,y,y+.021,2.51,2.79)
for x in [a+.105,b-.105]:
    beam(bm,(x,front-.452,.076),(x,front+.012,2.51),.054,1)
    beam(bm,(x,back+.45,2.43),(x,front+.45,2.43),.062,1)
detail('Przystanek | opierzenie i podsufitka',bm,[brown,edge,lime])
bm=bmesh.new()
for x in [a+.67,a+2.42,b-.67]:
    for y in [back+.48,back+.824]:box(bm,x-.032,x+.032,y-.032,y+.032,.068,.51,1)
    beam(bm,(x,back+.48,.19),(x,back+.377,1.09),.059,1)
for j in range(4):
    y=back+.416+j*.121
    box(bm,a+.436,b-.436,y,y+.104,.51,.562)
for j in range(3):
    y=back+.421-.018*j
    box(bm,a+.436,b-.436,y,y+.052,.706+j*.143,.824+j*.143)
detail('Przystanek | ławka',bm,[wood,edge],.007)
bm=bmesh.new()
x,y=b+.06,front+.332
cylinder(bm,(x,y,0),(x,y,1.07),.035,10)
cylinder(bm,(x,y+.17,.426),(x,y+.17,1.005),.175,16,1,r1=.21)
cylinder(bm,(x,y+.17,1.003),(x,y+.17,1.016),.177,16,2)
cylinder(bm,(x,y+.17,.963),(x,y+.17,.992),.219,16,1)
cylinder(bm,(x,y+.17,1.124),(x,y+.17,1.202),.231,16,1,r1=.11)
for d in (-1,1):box(bm,x+d*.19-.012,x+d*.19+.012,y+.149,y+.197,.86,1.15,1)
detail('Przystanek | kosz',bm,[M['post_green'],simple('Pomarańczowy plastik',(.91,.219,.019)),edge])
stonework('Przystanek | dojście',[(a-.16,b+.16,back-.19,-19.45,-.04,.077),
    (-85.84,-79.7,-19.45,-15.58,-.04,.037,1),(-83.15,-81.69,-19.45,SY,-.05,.049,2),
    (-86.1,-84.97,-16.2,SY,-.09,.016)], [apron,dust,M['pavers']])
bm=bmesh.new()
for x,y in [(-84.4,-18.96),(-84.56,-16.11),(-80.1,-18.96),(-80.27,-16.11)]:stones(bm,x,y,.066,.379,.236,.281)
box(bm,-85.91,-84.97,-16.13,SY,.017,.031,1)
for i in range(13):
    y=-16.1+i*.127
    box(bm,-85.88,-85.01,y,y+.076,.029,.052,2)
cylinder(bm,(-85.009,-15.17,.029),(-84.91,-15.17,.029),.095,16,2)
cylinder(bm,(-84.91,-15.17,.029),(-84.9,-15.17,.029),.068,16,1)
detail('Pobielone kamienie i przepust',bm,[white,edge,M['metal']])
estate('Samochód przy zatoce',-93.4,-14.94,1,silver)
estate('Auto za przystankiem',-105,-20.4,29,M['frame_grey'])
# Irregular margins of the gravel pads and a thin scatter of pale chips.
bm=bmesh.new()
for x0,x1,y0,y1 in [(-77.35,-71.8,ROAD_Y1,-4.31),(-63.5,-55.25,ROAD_Y1,-4.4),(-85.84,-79.7,-19.45,-15.58)]:
    for j in range(510):
        u=pr.uniform(x0,x1)
        v=pr.uniform(y0,y1)
        r=pr.uniform(.014,.059)
        stones(bm,u,v,.04 if y0<-10 else .021,r,r*.75,r*.265,pr.randrange(3))
    for j in range(110):
        u=pr.choice([x0,x1])+pr.uniform(-.13,.13)
        v=pr.uniform(y0,y1)
        stones(bm,u,v,.009,pr.uniform(.037,.193),.105,.022,pr.choice([0,2]))
detail('Łaty szutru',bm,[aggregate,M['stone'],dust])
# Short alternating swathes stop before the logs and the roadside ditch.
for j in range(7):
    x=-69.3+j*1.84
    grass('Pokos %d'%j,x,x+.81,-32.8,-16.3,44,seed=130+j,hmul=.34)
for j in range(5):
    shrub('Krzewy przy rowie',-78.24+j*.99,-25.6+sin(j),pr.uniform(.4,.8),(.12,.25,.033),1200,460+j,flower=((.79,.74,.5),.09))
for j in range(6):
    tree('Sad za polaną',-83.4+j*2.7,-54.4+sin(j)*3,4.7+sin(j),3.12+j*.21,324+j)
# Camera order follows the seven reference panoramas.
views=[(-64.72,-13.94,-65.48,1,2.21,15.65),(-64.72,-13.94,-74.1,1,3.12,16.9),
       (-84.72,-14.14,-85.98,0,4.36,11.67),(-77.4,-11.7,-50,-12.1,5.18,16.7),
       (-64,-11.5,-56.7,-29,4.11,15.75),(-64,-11.5,-64.7,-29,4.9,15.5),(-64,-11.5,-78.6,-25.1,4.96,15.35)]
for i,(x,y,tx,ty,tz,lens) in enumerate(views,1):
    cam=add_cam('CamPrzystanek'+str(i),(x,y,2.31),(tx,ty,tz),lens)
    if i==1:cam_stop=cam

