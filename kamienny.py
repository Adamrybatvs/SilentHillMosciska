"""Fieldstone facade and growing plots, May 2025, dimensions estimated in metres."""
initial=set(scene.objects)
group=coll('Kamienny dom | ogród i uprawy')
rnd=random.Random(511)
x0,x1,y0,y1=100.5,113.5,-1.62,6.78
h,peak=3.78,7.98
joint=noisy('Jasna spoina',(.32,.288,.233),(.55,.53,.45),22,bump=.18)
brick=noisy('Cegła licowa',(.135,.038,.022),(.33,.112,.055),9,bump=.28)
gable_body('Dom z kamienia',x0,x1,y0,y1,h,peak,joint)
gable_roof('Dom z kamienia | pokrycie',x0,x1,y0,y1,h,peak,M['roof'],.29,.19)
# Clip a convex field to one side of a line. Each piece of stone has its own joints.
def clip(poly,a,b,c):
    out=[]
    for p,q in zip(poly,poly[1:]+poly[:1]):
        d=a*p[0]+b*p[1]-c
        e=a*q[0]+b*q[1]-c
        if d<=0: out.append(p)
        if (d<0<e) or (e<0<d):
            out.append((p[0]+(q[0]-p[0])*d/(d-e),p[1]+(q[1]-p[1])*d/(d-e)))
    return out
palette=[(.084,.081,.072),(.128,.14,.132),(.211,.203,.179),(.234,.185,.146),(.154,.091,.073),(.145,.177,.201),(.065,.083,.101)]
mats=[noisy('Kamień polny '+str(i),tuple(.63*v for v in col),tuple(1.43*v for v in col),12,bump=.34) for i,col in enumerate(palette)]
mats.extend([brick,M['brick_dark'],rust])
bm=bmesh.new()
def piece(side,poly,idx,depth):
    if side:
        poly=clip(clip(poly,-1,1,h-y0-.02),1,1,h+y1-.02)
    if len(poly)<3 or abs(sum(p[0]*q[1]-p[1]*q[0] for p,q in zip(poly,poly[1:]+poly[:1])))<.00015:return
    if side: prism(bm,poly,'x',x1-.006,x1+depth,idx)
    else: prism(bm,poly,'y',y0-depth,y0+.006,idx)
def rect(side,a,b,z,t,idx,d):
    piece(side,[(a,z),(b,z),(b,t),(a,t)],idx,d)
def field(side,a,b,z,t,colors):
    centers=[(rnd.uniform(a,b),rnd.uniform(z,t)) for _ in range(max(4,round(10*(b-a)*(t-z))))]
    for u,v in centers:
        poly=[(a,z),(b,z),(b,t),(a,t)]
        for s,w in centers:
            if (s,w)!=(u,v):
                poly=clip(poly,s-u,w-v,(s*s+w*w-u*u-v*v)/2-.011*math.hypot(s-u,w-v))
        piece(side,poly,rnd.choice(colors),rnd.uniform(.028,.048))
def pier(side,x,z,t,width=.121):
    while z<t-.01:
        rect(side,x-width/2,x+width/2,z,min(t,z+.069),rnd.choice([7,7,8,9]),.053)
        z+=.08
def band(side,a,b,z):
    while a<b-.014:
        rect(side,a,min(a+.223,b),z,z+.063,rnd.choice([7,7,8,9]),.05)
        a+=.235
# The three rows vary from dark foundation stones to warmer red stones under the eaves.
for side,a,b,n in [(False,x0,x1,16),(True,y0,y1,10)]:
    columns=[a+.08+i*(b-a-.16)/n for i in range(n+1)]
    for x in columns: pier(side,x,.41,peak if side else 3.64)
    for z in (.38,1.43,2.51,3.54): band(side,a,b,z)
    for i,(l,r) in enumerate(zip(columns,columns[1:])):
        field(side,l,r,.005,.37,[0,1,2])
        rows=[(.456,1.42,[0,1,6]),(1.508,2.5,[1,2,3]),(2.59,3.53,[2,3,4,4])]
        if side: rows+=[(3.84,5.15,[1,2,5]),(5.24,6.49,[2,3]),(6.58,7.95,[1,3])]
        for j,(z,t,colors) in enumerate(rows):
            if side and i==3 and j in [1,2]:
                for k in range(3):pier(True,l+.18+k*.237,z,t,.223)
            elif z< h+min(r-y0,y1-l) or not side:
                field(side,l+.069,r-.069,z,t,[5,6] if not side and i in (4,5,8,9,10) else colors)
for z in [3.64,3.72,5.17,6.51]:band(True,y0,y1,z)
finish('Kamień łupany | front i szczyt',bm,mats,group)
# Reveal surrounds, window sills and round quatrefoil panel.
xs=[102.94,106.98,111.02]
stonework('Węgarki',[(x-.935,x+.935,y0-.083,y0,1.07,2.93) for x in xs]+[(x-1.04,x+1.04,y0-.138,y0,2.83,3.01) for x in xs],M['concrete'])
casements('Dom kamienny | okna',[(x,1.21,1.56,1.52,'lace' if i!=1 else '') for i,x in enumerate(xs)],y0-.084,-1)
casements('Okno przy wjeździe',[(5.39,1.34,1.09,1.42,'')],x1+.061,1,'x')
stonework('Otwory strychu',[(x1,x1+.105,y-.31,y+.31,4.52,5.72) for y in (2.03,3.17)]+[(x1+.105,x1+.121,y-.214,y+.214,4.6,5.61,1) for y in (2.03,3.17)],[M['brick_dark'],black])
bm=bmesh.new()
box(bm,108.52,109.48,y0-.105,y0,1.53,2.5)
for rr,k in [(.355,0),(.19,4)]:
    pts=[]
    for j in range(57):
        u=j*math.tau/56
        radius=rr if not k else rr+.079*cos(k*u)
        pts.append((109+radius*cos(u),y0-.121,2.016+radius*sin(u)))
    for p,q in zip(pts,pts[1:]): cylinder(bm,p,q,.022,7,1)
finish('Rozeta między oknami',bm,[M['concrete'],joint],group)
bm=bmesh.new()
for j in range(89):
    x=100.36+.151*j
    cylinder(bm,(x,y0-.29,3.54),(x,2.58,8.03),.039,8)
for j in range(1,5):
    y=y0-.29+.91*j
    cylinder(bm,(100.32,y,3.554+.91*j),(113.69,y,3.554+.91*j),.025,7)
cylinder(bm,(100.29,2.58,8.06),(113.72,2.58,8.06),.099,10,1)
finish('Pokrycie faliste i kalenica',bm,[M['roof'],wood],group)
stonework('Kominy murowane',[(x-.31,x+.31,2.29,2.91,7.5,8.39) for x in [104.8,109.77]]+[(x-.35,x+.35,2.24,2.96,8.39,8.46,1) for x in [104.8,109.77]],[M['brick_dark'],black])
plumbing('Rynny i maszt',[(.072,[(100.23,-1.96,3.48),(113.75,-1.96,3.48)]),(.059,[(113.42,-1.96,3.48),(113.42,-1.96,3.23),(113.42,-1.74,3.02),(113.42,-1.74,.22),(113.42,-1.96,.14)]),(.027,[(101.14,.91,6.18),(101.14,.91,8.59)])],steel)
wire('Przewód do kamiennego domu',sag((101.14,.91,8.52),(118.5,-5.97,7.83),1.31))
plumbing('Antena nad oknem',[(.016,[(103.75,y0,3.08),(103.75,-2.36,3.08),(103.11,-2.36,3.08)])]+[(.011,[(103.14,-2.36,3.08+z),(103.74,-2.36,3.08)]) for z in (-.18,0,.18)]+[(.012,[(103.75,-2.36,3.08),(103.6,-2.36,3.08+z)]) for z in [-.24,.24]],M['pvc'])
# Rust-red mesh, flower border and clipped boxwood.
for i,(a,b) in enumerate([((100,-4.91),(113.5,-4.91)),((113.5,-4.91),(113.5,y0))]):
    tag='Bordowe przęsła '+str(i)
    chainlink(tag,a,b,1.04,2.25,M['chainlink_green'],False)
    bpy.data.objects[tag+'_posts'].data.materials[0]=redframe
stonework('Ramy ogrodzenia',[(100+j*2.25+d,100.031+j*2.25+d,-4.95,-4.915,.095,1.06) for j in range(6) for d in (.035,2.18)]+[(100,113.5,-4.95,-4.91,.094,.127)],redframe)
stonework('Czerwona bramka',[(99,100.5,-1.76,-1.68,0,1.94)]+[(99+j*.1,99.014+j*.1,-1.78,-1.76,.03,1.94,1) for j in range(15)],[redframe,rust])
for j,(x,r) in enumerate([(100.84,.77),(101.98,.66),(104.87,1.15),(109.27,1.13),(112.24,.79)]):
    shrub('Formowane krzewy '+str(j),x,-3.39,r,(.072,.152,.053),3400,782+j,squash=.91)
for j in range(24):
    shrub('Bukszpan '+str(j),100.36+j*.547,-4.43,rnd.uniform(.19,.417),(.234,.324,.039),390,971+j)
grass('GrassBorder',100,113.49,-5.64,-4.92,410,seed=308,hmul=.87,flowers=lambda x,y:True)
stonework('12 | skrzynka na kwiaty',[(95.48,96.12,-3.339,-3.14,1.19,1.36)],wood)
bm=bmesh.new()
for i in range(29):
    x=rnd.uniform(95.51,96.1)
    z=rnd.uniform(1.39,1.58)
    cylinder(bm,(x,-3.23,1.31),(x,-3.25,z),.015,6)
    cylinder(bm,(x,-3.25,z),(x,-3.26,z+.049),.038,6,1)
finish('12 | pelargonie',bm,[M['post_green'],simple('Róż kwiatów',(.68,.065,.253))],group)

# Pavement tapers away from the kerb at the greenhouses.
bm=bmesh.new()
for a,b,l,r,w,v in [(89.5,102,-8.1,-7.42,2.2,1.66),(102,113.5,-7.42,-7.21,1.66,1.58),(117.4,129,-7.21,-6.3,1.58,1.64),(129,163.8,-6.3,-6.3,1.64,1.6),(168.1,181.2,-6.3,-6.4,1.6,1.6),(181.2,190.6,-6.4,-8.1,1.6,1.64),(190.6,EAST_END,-8.1,-8.1,1.64,1.64)]:
    prism(bm,[(a,l),(b,r),(b,r+v),(a,l+w)],'z',-.08,.058)
finish('Chodnik przy polu',bm,M['pavers'],group)
stonework('Zjazd z kostki',[(113.5,117.4,-8.1,-4.73,-.05,.06)],M['pavers_red'])
stonework('Pokrywy przy siatce',[(99.12,100.04,-5.64,-5.29,0,.026),(99.18,99.54,-5.6,-5.31,.026,.037,1)],[M['concrete'],redframe])
stonework('Ogródek piaszczysty',[(89.5,99,-4.89,-3.05,-.08,.015)],M['sand'])
aggregate=noisy('Żwir z piaskiem',(.116,.097,.072),(.42,.381,.311),28,bump=.41)
stonework('Wjazd do gospodarstwa',[(113.53,117.41,-4.76,-1.62,-.09,.017),(113.9,114.85,-1.62,21,-.05,.017),(115.67,116.62,-1.62,21,-.05,.017),(113.55,117.38,-1.62,21,-.06,.006,1)],[aggregate,M['sand']])
estate('Auto za domem',115.51,13.43,91,M['frame_grey'])
estate('Białe kombi',145.1,-5.75,2,M['pvc'])
stonework('Dojazd do tuneli',[(137.2,140.7,-8.09,20,-.05,.021),(137.2,140.7,-8.04,-7.9,-.07,.009)],aggregate)
# Hollow clay block courses with mortar and small recessed window.
stonework('Budynek gospodarczy | spoiny',[(123.2,132.5,-.4,6.8,0,3.21)],joint)
bm=bmesh.new()
for j in range(14):
    z=.025+j*.227
    for side in range(3):
        length=9.3 if not side else 7.2
        u=0
        while u<length-.019:
            w=.185 if j%2 and u==0 else .37
            b=min(u+w-.015,length)
            idx=rnd.choice([0,0,0,1,2])
            if not side:box(bm,123.2+u,123.2+b,-.433,-.395,z,z+.209,idx)
            else:
                x=123.168 if side==1 else 132.496
                box(bm,x,x+.037,u-.4,b-.4,z,z+.209,idx)
            u+=w
finish('Pustaki ceramiczne',bm,[brick,rust,noisy('Cegła jasna',(.20,.062,.032),(.33,.135,.082),8)],group)
stonework('Gospodarczy | obróbki',[(122.96,132.74,-.53,7,3.21,3.285),(130.14,131.65,-.498,-.4,1.19,2.15,1),(130.25,131.54,-.523,-.498,1.31,2.04,2)]+[(123.4+j*.99,123.48+j*.99,-.596,-.42,3.09,3.24,3) for j in range(10)],[M['roof'],M['concrete'],smoke,wood])
shift(['Budynek gospodarczy','Pustaki ceramiczne','Gospodarczy |'],4.4,1.2)
# Repeated ribs under milky covers, one uncovered glasshouse.
film=noisy('Folia mleczna',(.48,.594,.56),(.83,.88,.79),4,rough=.34)
for i,(cx,start,end) in enumerate([(121.9,10,27),(128.7,9,26),(135.5,6.1,24),(142.3,5.3,24),(149,5,21)]):
    frame=bmesh.new()
    sheet=bmesh.new()
    pitched=i in [2,3]
    def profile(y):
        return [(cx+x,y,z) for x,z in [(-3,0),(-3,1.24),(0,2.79),(3,1.24),(3,0)]] if pitched else [(cx-3*cos(j*pi/18),y,2.49*sin(j*pi/18)) for j in range(19)]
    for j in range(13):
        pts=profile(start+(end-start)*j/12)
        for a,b in zip(pts,pts[1:]):cylinder(frame,a,b,.035,7)
        if pitched:cylinder(frame,(cx-3,pts[0][1],1.22),(cx+3,pts[0][1],1.22),.025,7)
    for p,q in zip(profile(start),profile(end)):
        cylinder(frame,p,q,.028,7)
    for dx in [-.82,.82]:cylinder(frame,(cx+dx,start,0),(cx+dx,start,2.34),.036,7)
    if i!=3:
        for j in range(12):
            a=start+(end-start)*j/12+.014
            b=start+(end-start)*(j+1)/12-.014
            if pitched:
                pts=profile(a)
                for (u,_,z),(v,_,t) in zip(pts,pts[1:]):
                    dx=.027*(t-z)
                    prism(sheet,[(u,z),(v,t),(v+dx,t+.035),(u+dx,z+.035)],'y',a,b)
            else:
                prism(sheet,[(x,z) for x,y,z in profile(a)],'y',a,b)
        finish('Folia '+str(i),sheet,film,group)
    else:
        grass('GrassTunnel',cx-3,cx+3,start,end,64,seed=421,hmul=4)
    finish('Pałąki '+str(i),frame,steel if i!=3 else wood,group)
parts=[]
for x,y in [(136.67,-1.8),(137.41,-1.64),(138.21,-1.4),(137.14,.28),(136.4,1.35),(135.82,3.01)]:
    for dx in [0,.62]:
        for dy in [0,.42]:parts.append((x+dx,x+dx+.044,y+dy,y+dy+.04,0,.45))
    for k in range(4):
        z=.02+.111*k
        for dy in [0,.43]:parts.append((x,x+.67,y+dy,y+dy+.032,z,z+.081,1))
        for dx in [0,.63]:parts.append((x+dx,x+dx+.03,y,y+.46,z,z+.081,1))
stonework('Skrzynki ogrodnicze',parts,[wood,plaster])
bm=bmesh.new()
for j in range(66):
    u=rnd.uniform(0,2*pi)
    r=rnd.uniform(.04,1.23)
    bmesh.ops.create_icosphere(bm,subdivisions=1,radius=.32,matrix=Matrix.Translation((138+r*cos(u),2+r*sin(u),1.31-r)))
finish('Pryzma słomy',bm,noisy('Słoma',(.22,.123,.039),(.55,.36,.15),32),group)
shift(['Folia ','Pałąki ','GrassTunnel'],5,8)
shift(['Skrzynki ogrodnicze','Pryzma słomy'],5.4,1.5)
grass('GrassPole',117.6,137,-4.5,.6,160,seed=412,hmul=3.12)
grass('GrassFarm',140.9,163.5,-4.5,5.5,110,seed=414,hmul=3.37,flowers=lambda x,y:True)
grass('GrassBank',90,125,-21.5,-15.45,99,seed=417,hmul=3.45)
chainlink('Sad po drugiej stronie',(90,-21.6),(122,-21.6),1.34,2.55,M['chainlink_green'],False)
for j,(x,y,r) in enumerate([(118.27,-2.61,.87),(119.73,-1.56,1.33),(121.5,.87,1.23),(118.29,2.36,1.11),(104,-20.4,1.44),(110,-20.3,1.36),(115,-19.74,1.42),(118,-19.2,1.87),(34.5,-3.5,1.14)]):
    shrub('Zarośla ogrodu '+str(j),x,y,r,(.095,.197,.038),2450,312+j)
thuja('Świerk przy szczycie',103.3,8.35,13.84,2.14,9200,602)
for j,(x,y) in enumerate([(106,-24),(111,-24),(116,-23),(166.5,21),(170,33),(142.6,-22.5),(134,42),(118,23)]):
    tree('Sad przy drodze '+str(j),x,y,4.45,3.51,1780+j)
# Only the reverse of the sign is visible.
bm=bmesh.new()
prism(bm,[(-17.71,1.99),(-16.91,1.99),(-17.31,2.73)],'x',109.98,110.026)
cylinder(bm,(110.23,-17.29,0),(110.04,-17.32,2.72),.037)
cylinder(bm,(110.52,-17.3,0),(110.46,-17.3,.73),.023)
finish('Tył znaku',bm,steel,group)
stonework('Naprawy na skraju',[(96,116,-14.41,-13.94,-.06,-.035),(118,124,-14.39,-13.48,-.06,-.035)],M['asphalt_patch'])
stonework('Pojemnik przy drodze',[(127.8,128.38,-16.05,-15.39,.09,1.02),(127.76,128.42,-16.1,-15.36,1.02,1.1)],black)
# View back to the courtyard by 14.
stonework('14 | boczna droga',[(x,x+.72,8.98,18,-.07,.02) for x in (35.56,37.13)],gravel)
stonework('14 | oficyna',[(30,34.61,8,16,0,4.23),(29.86,34.76,7.88,16.18,4.23,4.34,1),(34.6,34.68,10.2,11.62,.02,2.26,2),(34.61,34.68,13.4,14.61,1.1,2.07,3)],[plaster,M['roof'],wood,smoke])
stonework('14 | stara furtka',[(x,x+.061,-1.68,-1.6,0,1.65) for x in (37.06,37.92)]+[(37.06,37.98,-1.68,-1.6,1.59,1.65)],M['post_green'])
# Ground details and a lighter clearing in front of the plots.
stonework('Murki po stronie pola',[(117.52,120.26,-1.2,-1.09,0,1.08),(117.37,117.57,-1.24,-1.04,0,1.24,1),(117.42,117.72,-1.32,-1.23,.81,1.08,2)],[M['render_light'],wood,M['pvc']])
plumbing('Podpórka siatki',[(.032,[(100,-4.91,1.16),(99.4,-4.91,.02)])],black)
bm=bmesh.new()
for a,b,c,d,z in [(113.6,117.31,-4.6,-1.66,.018),(113.9,114.85,-1.56,10,.018),(115.67,116.62,-1.56,10,.018),(137.3,140.6,-4.25,9,.022)]:
    for _ in range(int((b-a)*(d-c)*34)):
        x,y,r=rnd.uniform(a,b),rnd.uniform(c,d),rnd.uniform(.008,.045)
        f=bm.faces.new([bm.verts.new((x+r*cos(k*pi*.4),y+r*.65*sin(k*pi*.4),z+rnd.uniform(.001,.003))) for k in range(5)])
        f.material_index=rnd.randrange(3)
finish('Loose stones field',bm,[M['stone'],M['sand'],joint],group)
for j in range(15):
    shrub('Kwiaty na skraju '+str(j),102+j*.55,-5.11,.16,(.14,.258,.079),160,171+j,squash=.59,flower=((.96,.79,.27) if j%2 else (.84,.86,.81),.29))
for ob in set(scene.objects)-initial:
    if group not in ob.users_collection:
        for c in list(ob.users_collection): c.objects.unlink(ob)
        group.objects.link(ob)
# First six frames along the road, then the return views and greenhouse yard.
views=[
(90.23,-12.22,104,-1.47,2.86,16),(109.6,-12.1,106.9,-1.6,2.84,20),
(119.24,-11.7,110.72,-1.4,3.52,25),(114.9,-11.3,96,-1.7,3.18,18),
(116,-11.4,103,-23,3.12,17),(121.9,-11.9,128,-1.4,3.58,17),
(35.74,-11.4,38.72,-1.38,2.73,17),(39.5,-11.31,60,-6.8,3.64,17),
(101.62,-12.75,101.69,-1.4,3.41,15.2),(121.23,-12.52,123.67,-1,3.44,16),
(116.7,-11.4,97,-17.4,3.65,17),(136.91,-11.5,133.7,-.4,3.8,16)]
for i,(x,y,u,v,z,lens) in enumerate(views,1):
    if i in (6,10,12):x+=4.4;u+=4.4                      # the hollow-block shed
    cam=add_cam('CamKamienny'+str(i),(x,y,2.31),(u,v,z),lens)
    if i==1:cam_stone=cam

