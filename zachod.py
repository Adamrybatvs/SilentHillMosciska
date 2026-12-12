"""Western section, based on the six May 2025 street photographs.
Executed before the road deformation in mosciska.py. All dimensions in metres.
"""
from math import sin, cos, pi
west=coll("Zachód | zabudowa i ogródki")
wr=random.Random(517)
def detail(name,bm,mats,bevel=0):
    return finish(name,bm,mats,west,bevel)

def stonework(name,parts,materials,bevel=.004):
    bm=bmesh.new()
    for part in parts: box(bm,*part)
    return detail(name,bm,materials,bevel)

def plumbing(name,lines,mat):
    bm=bmesh.new()
    for r,pts in lines:
        for a,b in zip(pts,pts[1:]): cylinder(bm,a,b,r,10)
    detail(name,bm,mat)

# Pairs of casements with a recessed dark reveal, rubber gaskets and curtains.
curtain=noisy("Firanka",(.21,.20,.175),(.47,.46,.42),32)
smoke=simple("Odbicie nieba",(.035,.052,.066),.18)
def casements(name,specs,y,sign=1,axis='y'):
    bm=bmesh.new()
    def pane(x0,x1,z0,z1,a,b,i):
        lo,hi=sorted((y+sign*a,y+sign*b))
        if axis=='y': box(bm,x0,x1,lo,hi,z0,z1,i)
        else: box(bm,lo,hi,x0,x1,z0,z1,i)
    for k,(x,z,w,h,style) in enumerate(specs):
        a,b=x-w/2,x+w/2
        f=4 if style=='brown' else 1
        pane(a-.035,b+.035,z-.04,z+h+.044,-.006,.018,0)
        pane(a,b,z,z+h,.018,.052,f)
        pane(a+.057,b-.057,z+.06,z+h-.06,.052,.057,0)
        pane(a+.076,b-.076,z+.078,z+h-.078,.057,.063,2)
        pane(a-.082,b+.082,z-.065,z,.01,.21,0)
        if w>.86:
            m=x+(.13*w if k%3==0 else 0)
            pane(m-.038,m+.038,z,z+h,.06,.085,f)
        if style=='blind':
            for j in range(14):
                top=z+h-.067-j*.063
                pane(a+.067,b-.067,top-.058,top,.09,.112,5)
        elif style=='lace':
            for j in range(24):
                u=(w-.16)/24
                pane(a+.08+j*u,a+.08+(j+.85)*u,z+h*.38+.02*math.sin(j),z+h-.08,.063,.066,3)
    detail(name,bm,[M['dark_trim'],M['pvc'],smoke,curtain,M['frame_brown'],M['frame_grey']],.003)

# White and slate-grey semi-detached house. The ridge runs parallel to the street.
white=M['render_white']
slate=noisy('Szary tynk',(.175,.198,.225),(.31,.345,.39),2.6,bump=.18)
tile=noisy('Grafitowa dachówka',(.028,.032,.039),(.072,.081,.099),6,rough=.76)
setin(tile.node_tree.nodes.get("Principled BSDF"),"Specular IOR Level",.13)
edge=M['dark_trim']
wall=-26.9
ridge_y=wall-4.45
e=3.33
peak=e+4.45
for tag,a,b,m in [('Biały',-31.4,-21.05,white),('Szary',-40.9,-31.4,slate)]:
    gable_body(tag+' segment',a,b,wall-8.9,wall,e,peak,m)
gable_roof('Podkład dachu bliźniaka',-40.9,-21.05,wall-8.9,wall,e,peak,edge,ov=.33,gov=.22)
stonework('Bliźniak | cokół',[(-40.94,-21.01,wall-8.94,wall+.045,0,.255)],M['stone'])
casements('Bliźniak | okna frontowe',[(x,.91,w,1.36,style) for x,w,style in [
    (-38.8,1.6,'lace'),(-34.15,1.82,'lace'),(-29,1.72,''),(-24.4,1.89,'lace')]],wall)
for side,x in [(1,-21.05),(-1,-40.9)]:
    casements('Bliźniak | okna szczytowe',[(ridge_y,4.27,1.26,1.31,'lace'),(ridge_y,.97,.48,.72,'')],x,side,'x')
# Interlocking rolled profiles. Each course has a projecting nose and separate side laps.
bm=bmesh.new()
for direction in [-1,1]:
    for j in range(20):
        run=4.78-j*.239
        rows=[]
        for offset,lift in [(0,.157),(.025,.176),(.249,.125)]:
            y=ridge_y+direction*(run-offset)
            row=[]
            for col in range(88):
                for u,h in [(0,.007),(.045,0),(.125,.003),(.16,.039),(.185,.047),(.208,.039)]:
                    row.append(bm.verts.new((-41.12+.231*col+u,y,peak-run+offset+lift+h)))
            rows.append(row)
        for aa,bb in zip(rows,rows[1:]):
            for k in range(len(aa)-1):
                verts=[aa[k],aa[k+1],bb[k+1],bb[k]]
                bm.faces.new(verts if direction<0 else verts[::-1])
roof_tiles=make_obj('Bliźniak | dachówki faliste',bm,tile,c=west,recalc=False)
roof_tiles.modifiers.new("Krawędzie dachówek","SOLIDIFY").thickness=.021
bm=bmesh.new()
for j in range(59):
    x=-41.16+j*.346
    cylinder(bm,(x,ridge_y,peak+.158),(x+.36,ridge_y,peak+.158),.136,12,r1=.122)
for x in [-41.12,-20.82]:
    for d in [-1,1]:
        cylinder(bm,(x,ridge_y,peak+.109),(x,ridge_y+d*4.8,peak-4.7),.106,8)
for x in [-38.5,-35.15,-28.82,-24.12]:
    for w,h,lift,mi in [(.51,.452,.22,0),(.454,.405,.265,1),(.39,.349,.294,2)]:
        points=[(ridge_y+2.42+t,peak-2.42-t+dh) for t,dh in [(-h,.128),(h,.128),(h,lift),(-h,lift)]]
        prism(bm,points,'x',x-w,x+w,mi)
detail('Bliźniak | cztery świetliki i gąsiory',bm,[tile,M['metal'],simple('Szkło dachowe',(.15,.23,.33),.16)])
parts=[]
for x in (-37.65,-24.35):
    parts.extend([(x-.44,x+.44,ridge_y-.37,ridge_y+.34,peak-.8,peak+.71),
                  (x-.52,x+.52,ridge_y-.45,ridge_y+.42,peak+.71,peak+.79,1)])
    for i in [-.23,0,.23]:
        parts.append((x+i-.062,x+i+.062,ridge_y+.34,ridge_y+.352,peak+.42,peak+.61,1))
stonework("Bliźniak | kominy z klinkieru",parts,[M["brick_dark"],edge])
pipes=[(.085,[(-41.15,wall+.38,3.06),(-20.78,wall+.38,3.06)])]
for x in [-40.82,-21.14]:
    pipes.append((.061,[(x,wall+.37,3.06),(x,wall+.37,2.88),(x,wall+.09,2.65),(x,wall+.09,.24),(x,wall+.22,.09)]))
for y in [ridge_y-1.42,ridge_y+1.42]:
    pipes.append((.019,[(-21.0,y,.1),(-21.0,y,5.1)]))
    stonework('Lampka na szczycie',[(-21.05,-20.92,y-.058,y+.058,1.83,2.04)],edge)
plumbing('Bliźniak | rynny i przewody',pipes,edge)
stonework('Tabliczka przy rynnie',[(-40.64,-40.34,wall,wall+.06,2.06,2.31)],M['flag_red'])
chainlink('Siatka przy szarym segmencie',(-41.9,FY_S),(-31.4,FY_S),1.06,mesh_mat=M['chainlink_green'],kerb=False)
chainlink('Siatka boczna',(-41.9,FY_S),(-41.9,-32),1.06,mesh_mat=M['chainlink_green'],kerb=False)
stonework('Dojazd od szarego segmentu',[(-45.3,-42,-37,SY,-.05,.014),(-42,-39.9,wall-2.8,wall-1.9,-.04,.012)],gravel)
for i,x in enumerate([-23.2,-26.85,-29.97,-32.16,-40]):
    shrub('Ogródek bliźniaka %d'%i,x,-25.5,wr.uniform(.54,.91),(.24,.39,.066),n=1700,seed=510+i)
# A separate line of houses west of the existing number 17.
pea=noisy('Zielony tynk',(.36,.456,.15),(.596,.657,.315),1.4,bump=.24)
worn=noisy('Stary tynk',(.134,.112,.076),(.31,.263,.176),3.7,bump=.38)
# Raise the colour contrast locally to produce scattered exposed patches of limewash.
nt=worn.node_tree
mix=next(n for n in nt.nodes if n.type=='MIX')
ramp=nt.nodes.new('ShaderNodeValToRGB')
ramp.color_ramp.elements[0].position=.476
ramp.color_ramp.elements[1].position=.602
nt.links.new(mix.inputs[0].links[0].from_socket,ramp.inputs[0])
nt.links.new(ramp.outputs[0],mix.inputs[0])
yf=-.63
for index,(a,b,ht) in enumerate([(-116,-109,3.26),(-109,-77,5.56),(-77,-69.8,3.26)]):
    name="Zachodni szereg "+str(index)
    gable_body(name,a,b,yf,yf+9.2,ht,8.48,worn if index==1 else M['render_beige'])
    gable_roof(name+' dach',a,b,yf,yf+9.2,ht,8.48,M['roof'],ov=.34,gov_lo=.28 if index==0 else 0,gov_hi=.28 if index==2 else 0)
roof_plane('Daszek nad parterem',[(-109,yf-.52),(-77,yf-.52),(-77,yf),(-109,yf)],lambda x,y:3.26+.54*(y-yf),M['roof'],c=west)
stonework('Zachodni szereg | podział kolorów',[(-116,-94.5,yf-.054,yf+.01,.33,3.028),(-94.5,-69.8,yf-.054,yf+.01,.33,3.028,1),(-116,-69.8,yf-.085,yf+.02,0,.33,2)],[M['render_khaki'],pea,M['stone']])
ground=[-114.1,-110.9,-106.5,-101,-96.8,-91.7,-86.85,-81.64,-75.12,-71.69]
casements('Zachodni szereg | parter',[(x,.91,1.77,1.38,'brown' if j in [5,6] else ('blind' if j==4 else 'lace')) for j,x in enumerate(ground)],yf-.054,-1)
casements('Zachodni szereg | piętro',[(x,3.64,1.47,1.24,'lace' if j%2 else '') for j,x in enumerate([-106.9,-102.3,-97.5,-92.1,-86.55,-82.3,-79.24])],yf,-1)
parts=[]
for x in ground[-2:]:
    for d in [-1,1]:
        for j in range(19):
            u=x+d*(1.025+.027*(j%2))
            parts.append((u-.099,u+.099,yf-.102,yf-.055,.834+j*.084,.915+j*.084))
    for j in range(25):
        a=x-1.1+j*.088
        parts.append((a,a+.085,yf-.104,yf-.055,2.38,2.523))
    parts.append((x-1.04,x+1.04,yf-.26,yf-.054,.803,.86))
stonework('Ceglaste obramowania okien',parts,M['brick_dark'],.002)
parts=[]
for x in [-111.7,-104.3,-96.25,-88.5,-83.3,-78.2]:
    y=yf+wr.choice([3.42,4.45])
    parts.extend([(x-.34,x+.34,y-.28,y+.28,6.45,9.12),(x-.4,x+.4,y-.34,y+.34,9.12,9.21,1)])
stonework('Zachodni szereg | kominy',parts,[M['render_khaki_dark'],edge])
lines=[(.094,[(-116.3,yf+4.6,8.55),(-69.5,yf+4.6,8.55)])]
for a,b,h in [(-116,-109,2.91),(-109,-77,5.39),(-77,-69.8,2.91)]:
    lines.append((.075,[(a,yf-.39,h),(b,yf-.39,h)]))
    for x in [a+.24,b-.24]+([-99,-89.44] if h>4 else []):
        lines.append((.05,[(x,yf-.39,h),(x,yf-.39,h-.21),(x,yf-.13,h-.48),(x,yf-.13,.26),(x,yf-.28,.12)]))
plumbing('Zachodni szereg | opierzenia i rynny',lines,M['dark_trim'])
bm=bmesh.new()
for x,z,r in [(-100,2.55,.32),(-90.22,2.57,.38),(-88.58,2.57,.239),(-85.22,4.24,.249)]:
    dish(bm,x,yf,z,r,-.46)
detail("Zachodni szereg | czasze",bm,M['metal'])
bm=bmesh.new()
box(bm,-78.18,-77.4,yf-.36,yf-.014,3.57,4.12)
cylinder(bm,(-77.91,yf-.37,3.85),(-77.91,yf-.39,3.85),.218,28,1)
for j in range(-6,7):
    h=.031*j
    r=math.sqrt(.213**2-h*h)
    box(bm,-77.91-r,-77.91+r,yf-.409,yf-.391,3.844+h,3.856+h,2)
detail("Klimatyzator na piętrze",bm,[M['pvc'],edge,M['metal']])
# Side elevation on the older grey row seen across the gap.
stonework('Boczne wejście nr 17',[(HX0-.08,HX0-.02,3.23,4.46,.13,2.36),(HX0-.84,HX0,2.91,4.85,2.4,2.51,1),(HX0-.79,HX0,3.14,4.6,0,.145,2)],[M['frame_brown'],edge,M['concrete']])
casements('Okno nad wejściem',[(3.63,4.02,1.29,1.42,'lace')],HX0-.05,-1,'x')

# Open lawn opposite the old terrace, birch by the wire fence and a farm yard.
birch=noisy('Kora brzozowa',(.32,.29,.232),(.74,.714,.61),12,bump=.26)
def birch_tree(name,x,y,h):
    bm=bmesh.new()
    for dx in [-.67,.43]:
        for j in range(13):
            def center(t): return (x+dx*t*t,y+.35*t,h*t)
            t=j/13
            cylinder(bm,center(t),center(t+1/13),.128*(1-t)+.014,9,0,r1=.128*(1-t-1/13)+.014)
            cylinder(bm,center(t),center(t+.006),.13*(1-t)+.015,9,1)
            if j<4:continue
            a=j*2.39+dx
            end=Vector(center(t))+Vector((2.3*math.sin(a),2.1*math.cos(a),1.46))
            cylinder(bm,center(t),end,.052,7,0,r1=.009)
    detail(name+' | konary',bm,[birch,M['bark']])
    bm=bmesh.new(); cl=bm.loops.layers.color.new('Col')
    for strand in range(820):
        a=wr.random()*math.tau
        height=wr.uniform(.44,1.08)
        radius=wr.uniform(.5,4.1)*min(1,(1.13-height)*3.25)
        tip=Vector((x+radius*sin(a),y+radius*cos(a),h*height))
        for j in range(wr.randint(12,40)):
            p=tip+Vector((wr.gauss(0,.195),wr.gauss(0,.188),-.078*j))
            leaf(bm,cl,p,(wr.random()-.5,wr.random()-.5,wr.uniform(-.45,1)),wr.uniform(.16,.29),jitter_col((.21,.39,.054),.39,wr),LEAF_SHAPE,wr)
    foliage_obj(name+' | korona',bm)
birch_tree('Brzoza przy trawniku',-52,-26.4,12.35)
chainlink('Granica łąki',(-60,-29.6),(-45.55,-29.6),1.42,kerb=False)
chainlink('Ogrodzenie zagrody',(-60,-29.6),(-60,-45),1.45,kerb=False)
for i in range(6):
    thuja('Szpaler %d'%i,-51+i*1.04,-24.19,1.71+wr.uniform(-.14,.14),.44,1800,680+i)
for i in range(9):
    shrub('Żywopłot przy brzozie %d'%i,-56+i*1.05,-28.53,.81,(.17,.27,.04),n=1200,seed=589+i)
# Dark container with a slightly crowned cover and two concrete lids in the grass.
bm=bmesh.new()
box(bm,-55.14,-53.32,-24.43,-23.32,0,.81)
box(bm,-55.21,-53.25,-24.49,-23.26,.81,.92)
for x in [-55,-53.43]:
    cylinder(bm,(x,-24.21,.12),(x,-24.04,.12),.125,12,1)
for x in [-56.06,-52.27]:
    cylinder(bm,(x,-23.45,0),(x,-23.45,.065),.397,28,2)
detail('Pojemnik i włazy',bm,[M['black_metal'],M['tyre'],M['concrete']],.025)
for i,(a,b,wallmat) in enumerate([(-58.3,-49.8,M['brick_dark']),(-68.1,-61.1,M['metal_anthracite'])]):
    gable_body('Garaż zachodni '+str(i),a,b,-45,-39,2.77,3.61,wallmat)
    gable_roof('Pokrycie garażu '+str(i),a,b,-45,-39,2.77,3.61,M['metal_anthracite'],ov=.23)
    parts=[]
    for j in range(2):
        x=(a+b)/2-1.79+1.79*j
        parts.extend([(x,x+1.77,-39,-38.92,.1,2.44),(x+.08,x+1.69,-38.92,-38.89,.2,2.35,1)])
    stonework('Dwuskrzydłowa brama',parts,[edge,white if i==0 else M['frame_grey']])
stonework('Wjazd do garaży',[(-67.4,-64.4,-39,SY,-.12,.017),(-64.41,-46,-38.97,-34.2,-.12,.016)],gravel)
for i,x in enumerate([-77,-73,-69.4]):
    shrub('Zarośla %d'%i,x,-26.7,2.45,(.14,.31,.043),n=4100,seed=817+i)
grass('Łąka przy słupie',-83,-69,-31,-23,95,seed=623,hmul=5.1,flowers=lambda x,y:True)
plumbing('Podwójny słup',[(.10,[(x,-29,0),(x,-29,9)]) for x in [-75,-74.55]]+[(.055,[(-75.48,-29,8.52),(-74,-29,8.52)])],M['pole'])
for dx in [-.21,.63]:
    wire('Przyłącze garaży',sag((-75+dx,-29,8.57),(-94,PY+dx,8.85),.72))
# Low red mesh fence, clipped hedges, service cabinets, hand-pump flower bed.
redframe=noisy('Bordowa emalia',(.13,.027,.014),(.34,.075,.033),6)
chainlink('Siatka zachodnia',(-115.6,-4.18),(-70,-4.18),1.04,2.4,kerb=False)
bpy.data.objects['Siatka zachodnia_posts'].data.materials[0]=redframe
bm=bmesh.new()
for j in range(20):
    x=-115.6+j*2.4
    box(bm,x-.024,x+.024,-4.22,-4.155,0,1.08)
box(bm,-115.6,-70,-4.22,-4.155,.055,.098)
for x in [-90.8,-89.82,-74.91,-73.93]:
    box(bm,x-.032,x+.032,-4.24,-4.14,0,1.14)
    for k in range(4):box(bm,x+.012+k*.03,x+.023+k*.03,-4.226,-4.21,.14,1.02)
detail('Czerwone słupki i furtki',bm,redframe)
for j in range(6):
    shrub('Ligustr '+str(j),-79.8+.43*j,-3.39,.735,(.19,.264,.05),n=1500,seed=650+j,squash=1.19)
parts=[]
for x,w,h in [(-87.16,.52,1.08),(-87.76,.36,.67)]:
    parts.extend([(x-w/2,x+w/2,-4.93,-4.57,0,h),(x-w/2-.022,x+w/2+.022,-4.96,-4.54,h,h+.045),
                  (x-w/2+.04,x+w/2-.04,-4.949,-4.93,.19,h-.035,1),(x+.05,x+.082,-4.97,-4.95,h*.53,h*.61,2)])
stonework('Skrzynki przy płocie',parts,[white,M['render_light'],edge])
bm=bmesh.new()
for x,y in [(-68.6,-5.22),(-68.61,-4.73)]:
    cylinder(bm,(x,y,.04),(x,y,.38),.53,18,0,r1=.59)
    cylinder(bm,(x,y,.38),(x,y,.402),.493,18,1)
cylinder(bm,(-68.6,-5,.34),(-68.6,-5,1.23),.084,12,2)
cylinder(bm,(-68.6,-5,1.21),(-68.15,-5,1.21),.047,10,2)
cylinder(bm,(-68.14,-5,1.24),(-68.14,-5,1.08),.047,10,2)
cylinder(bm,(-68.6,-5,1.31),(-69.12,-5,.95),.024,10,3)
detail('Pompa w kwietniku',bm,[redframe,M['wood_dark'],M['post_green'],edge])
flower_colors=[simple('Kwiaty %d'%i,col) for i,col in enumerate([(.91,.077,.102),(.95,.55,.036),(.73,.68,.87),(.46,.065,.37)])]
bm=bmesh.new()
for j in range(148):
    if j<34:
        x,y,z=-68.6+wr.uniform(-.39,.39),-5+wr.uniform(-.42,.42),.39
    elif j<85:
        x,y,z=wr.uniform(-77,-70.25),wr.uniform(-3.9,-2.62),0
        cylinder(bm,(x,y,0),(x,y,.238),.087,9,1,r1=.134)
        z=.236
    else:
        x,y,z=wr.uniform(-101,-80.6),wr.uniform(-4,-3.46),0
    h=wr.uniform(.19,.62)
    cylinder(bm,(x,y,z),(x,y,z+h),.011,5)
    for k in range(5):
        a=k*math.tau/5
        cylinder(bm,(x,y,z+h*.38),(x+.14*sin(a),y+.14*cos(a),z+h*.74),.03,5,0,r1=.007)
    for k in range(3):
        q=(x+wr.uniform(-.058,.058),y+wr.uniform(-.055,.055),z+h+wr.uniform(-.035,.035))
        cylinder(bm,q,(q[0],q[1],q[2]+.061),.037,7,wr.randrange(2,6),r1=.062)
detail('Doniczki i rabaty przy siatce',bm,[M['post_green'],M['pot']]+flower_colors)
# Estate cars. The longitudinal axis points toward the bonnet.
def estate(name,x,y,angle,paint):
    bm=bmesh.new()
    def shell(stations,mi):
        rows=[]
        for u,w,low,top in stations:
            row=[bm.verts.new((u,v,z)) for v,z in [(-.91*w,low),(-w,low+.09),(-w,top-.084),(-.86*w,top),(0,top+.035),(.86*w,top),(w,top-.084),(w,low+.09),(.91*w,low)]]
            if rows:
                for k in range(9):
                    kk=(k+1)%9
                    bm.faces.new([rows[-1][k],rows[-1][kk],row[kk],row[k]]).material_index=mi
            rows.append(row)
        for row in [rows[0],rows[-1]]:bm.faces.new(row).material_index=mi
    shell([(-2.31,.76,.32,.88),(-2.16,.893,.252,1.02),(-1.6,.931,.25,1.065),(.66,.938,.258,.945),(1.83,.891,.28,.84),(2.28,.773,.332,.69)],0)
    shell([(-2.17,.768,.939,1.15),(-1.91,.802,.966,1.491),(-1.39,.82,.955,1.542),(.39,.815,.907,1.478),(1.269,.798,.879,1.026)],1)
    shell([(-2.04,.77,1.381,1.512),(-1.5,.793,1.426,1.601),(.418,.761,1.353,1.535)],0)
    for side in [-1,1]:
        for a,b in [(-2.12,-1.89),(-1.43,-1.32),(-.39,-.44),(1.225,.4)]:
            cylinder(bm,(a,side*.81,.944),(b,side*.768,1.49),.052,7,0)
        for xx in [-1.46,1.47]:
            def wheel(d1,d2,r,idx):
                cylinder(bm,(xx,side*d1,.333),(xx,side*d2,.333),r,24,idx)
            wheel(.765,.983,.322,2)
            wheel(.98,.991,.212,3)
            wheel(.99,1,.161,4)
            for k in range(7):
                theta=k*math.tau/7
                cylinder(bm,(xx,side*1.005,.333),(xx+.18*cos(theta),side*1.005,.333+.18*sin(theta)),.021,6,3)
        for u in [-1.24,-.24]:
            box(bm,u,u+.152,side*.928-.02,side*.928+.02,.855,.889,3)
        box(bm,.64,.857,side*.956-.121,side*.956+.121,1,1.106,0)
        box(bm,-2.325,-2.17,side*.65-.103,side*.65+.103,.658,.921,5)
        box(bm,2.17,2.296,side*.55-.155,side*.55+.155,.528,.682,6)
        cylinder(bm,(-1.81,side*.62,1.58),(.31,side*.62,1.58),.024,8,4)
    for a in [-2.338,2.288]:box(bm,a,a+.014,-.251,.251,.416,.535,6)
    box(bm,2.271,2.29,-.36,.36,.55,.658,4)
    bmesh.ops.transform(bm,verts=bm.verts[:],matrix=Matrix.Translation((x,y,.012))@Matrix.Rotation(math.radians(angle),4,'Z'))
    detail(name,bm,[paint,M['glass'],M['tyre'],M['metal'],edge,M['flag_red'],M['pvc']],.017)
estate('Kombi przy fladze',-59.31,-6.21,17,M['car_red'])
estate('Kombi przy rabacie',-71.54,-6.21,151,simple('Karmin',(.55,.017,.024),.272,.24))
estate('Auto przy garażu',-61.85,-36.57,4,M['frame_grey'])
stonework('Żwirowe zatoki',[(-77.35,-69.75,ROAD_Y1,-4.31,-.04,.019),(-62.29,-55.25,ROAD_Y1,-4.4,-.04,.018),(-69.8,-62.25,-3.94,12,-.05,.021)],gravel)
stonework('Naprawy na zachód',[(-94,-81,-9.41,-8.32,-.13,-.033),(-74,-63.7,-14.38,-13.21,-.13,-.033),(-72,-63.7,-13.21,-12.59,-.13,-.033),(-59,-51,-9.66,-8.41,-.13,-.033),(-49,-39.5,-14.33,-13.12,-.13,-.033)],M['asphalt_patch'])
grass('Zachodnie trawniki',-115,-77.4,-7.95,-4.31,190,seed=610,hmul=.38)
grass('Zachodni ogródek',-115,-70,-4.16,-.76,160,seed=611,hmul=.51)
# Match the order of the six photographs.
cam_west=add_cam('CamZachod1',(-87,-11.28,2.19),(-56,-5.27,2.57),17)
add_cam('CamZachod2',(-89,-13.1,2.22),(-81.7,-.51,2.62),15)
add_cam('CamZachod3',(-79,-11.32,2.17),(-62,-25.5,3.48),16)
add_cam('CamZachod4',(11.25,-11.44,2.16),(-13.75,-11.34,2.17),17)
add_cam('CamZachod5',(-6.2,-11.14,2.19),(-24,-21.6,3.24),17)
add_cam('CamZachod6',(-26,-12.41,2.21),(-36,-26.9,3.29),17)


# Fabrics on the pickets, modelled as a bowed grid with colours from photo 4.
import numpy as np
banner_data=np.load(os.path.join(TEX_DIR,"banner_vertices.npy"))
banner_mat,N,L,bs=new_mat('Baner | maj 2025')
vc=N.new("ShaderNodeVertexColor")
vc.layer_name="Col"
L.new(vc.outputs["Color"],bs.inputs["Base Color"])
setin(bs,'Roughness',.81)
bm=bmesh.new()
cl=bm.loops.layers.color.new("Col")
rows=[]
colors={}
for j,line in enumerate(banner_data):
    row=[]
    v=j/(len(banner_data)-1)
    for k,color in enumerate(line):
        u=k/(len(line)-1)
        p=bm.verts.new((1.53+u*2.08,-4.39-.04*sin(pi*u)*sin(pi*v)-.006*sin(45*u+v*6),1.087-v*.909-.039*sin(pi*u)))
        colors[p]=(*np.clip(color*1.65,0,1),1)
        row.append(p)
        if j and k:
            f=bm.faces.new([rows[-1][k-1],row[k-1],row[k],rows[-1][k]])
            for lp in f.loops:lp[cl]=colors[lp.vert]
    rows.append(row)
make_obj('Baner na płocie',bm,banner_mat,c=west,recalc=False,uv=False)
plumbing('Mocowania baneru',[(.005,[(x,-4.33,z+.03),(x,-4.409,z),(x,-4.31,z-.03)]) for x in [1.56,2.58,3.59] for z in [.208,1.055]],M["pvc"])
# A narrow run of segmented edge blocks and grass over the former sand strip.
bm=bmesh.new()
for j in range(90):
    x=-91+j*.89
    if -21<x<-10:continue
    box(bm,x,x+.88,SY-.154,SY,-.084,.005+wr.random()*.008)
detail('Obrzeża trawnika',bm,M['concrete'],.007)
bm=bmesh.new()
for a,b in [(-104,-67.4),(-64.4,-45.3),(-42,-20.1),(-15.9,-9.6)]:
    box(bm,a,b,SY-.82,SY-.15,-.095,.001)
detail('Darń przy obrzeżach',bm,M['grass'])
# The new view looks right along the road. Fill in the tree line behind the distant end.
for i,(x,y) in enumerate([(-121,-17),(-125,-4),(-122,6),(-128,-21),(-139,-25),(-114,-31)]):
    tree('Zadrzewienie %d'%i,x,y,5.5,4.82,915+i)
# Additional old trees and the utility hut at the bend.
gable_body('Budynek gospodarczy przy zakręcie',-129,-123,-26,-20,2.9,3.94,white)
gable_roof('Dach budynku przy zakręcie',-129,-123,-26,-20,2.9,3.94,M['metal_brown'])
stonework('Wrota przy zakręcie',[(-128,-124,-20,-19.94,.04,2.64)],M['frame_brown'])

