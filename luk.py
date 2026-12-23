"""Łuk przy sklepie i wyjazd w stronę pól, po wygięciu terenu."""
from mathutils import Matrix

# Flared driveway, with the entrance following the inside edge of the asphalt.
pad('Wjazd między 20 i 21',[(-i/4,road_y(i/4,3.13)) for i in range(570,594)]
    +[(-147.3,18),(-142.45,25),(-142.45,9)],aggregate,.014)
estate('Srebrne auto przy przyczepie',-145.08,10.5,88,silver)
bm=bmesh.new()
cx=-145.2
prism(bm,[(13,.49),(13,1.96),(13.36,2.52),(13.72,2.63),(17.65,2.63),
          (17.91,2.41),(17.91,.49)],'x',cx-1.1,cx+1.1)
box(bm,cx-.87,cx+.87,12.96,13.01,1.12,1.88,1)
box(bm,cx-.8,cx+.8,12.935,12.965,1.19,1.81,2)
box(bm,cx-.55,cx+.55,14.4,15,2.62,2.74,0)
for k in [-1,1]:
    u=cx+k*1.1
    for z in [.63,.79,1.97]:
        box(bm,u-.018,u+.018,13.04,17.89,z,z+.055,1)
    for y in [13.66,16.23]:
        box(bm,u-.031,u+.031,y,y+1.09,1.22,1.89,2)
    cylinder(bm,(u-.12,15.46,.36),(u+.12,15.46,.36),.35,22,3)
    cylinder(bm,(u-.14,15.46,.36),(u+.14,15.46,.36),.19,18,1)
    box(bm,u-.07,u+.07,13,17.9,.45,.54,1)
detail('Przyczepa kempingowa',bm,[cream,M['metal'],M['glass'],M['tyre']],.018)
flat('Blaszany garaż',-147.35,-143.65,18.3,22.7,2.56,white)
stonework('Brama garażu',[(-147.16,-143.83,18.24,18.31,.08+i*.18,.244+i*.18) for i in range(13)],tin)

# Work in metres along the straight for the long house behind the hedge.
before21=set(scene.objects)
gable_body('Dom 21',-11,11,-4,4,3.22,6.42,M['render_grey'])
for a,b,mat in [(-11,3,M['roof']),(3,11,tile)]:
    gable_roof('Dach 21',a,b,-4,4,3.22,6.42,mat,ov=.3,gov_lo=.16 if a==-11 else 0,gov_hi=.16 if b==11 else 0)
casements('Okna od drogi',[(x,1,1.44,1.39,'lace') for x in (-9,-5,-1,3,7,9)],-4,-1)
casements('Szczyt 21',[(0,4,.9,1.25,'blind')],11,1,'x')
stonework('Kominy 21',[(x,x+.61,-.58,.04,5.8,7.17) for x in (-8,-1,7)],M['concrete'])
bm=bmesh.new()
for i in range(135):
    x=-11.1+i*.165
    cylinder(bm,(x,-4.31,3.07),(x,0,6.51),.046,6,int(x>3))
for j in range(1,5):
    cylinder(bm,(-11.15,-4.3+.86*j,3.09+.688*j),(3,-4.3+.86*j,3.09+.688*j),.035,8)
cylinder(bm,(-11.16,0,6.53),(11.16,0,6.53),.102,10)
detail('Fale pokrycia 21',bm,[M['roof'],tile])
stonework('21 | cokół i czapy kominów',[(-11,11,-4.04,-3.95,0,.26)]+[
    (x-.046,x+.656,-.63,.09,7.17,7.25,1) for x in (-8,-1,7)],[M['stone'],edge])
plumbing('21 | rynny',[(.073,[(-11.19,-4.35,2.96),(11.19,-4.35,2.96)])]+[
    (.052,[(x,-4.35,2.96),(x,-4.35,2.76),(x,-4.08,2.44),(x,-4.08,.14)])
    for x in (-10.88,2.98,10.88)],edge)
bpy.context.view_layer.update()
frame=Matrix.Translation((*road_point(159,14),0)) @ Matrix.Rotation(math.radians(-62),4,'Z')
for ob in set(scene.objects)-before21:
    ob.matrix_world=frame @ ob.matrix_world

# Horizontal rails turn with the conifers. Beyond them the garden opens out.
bm=bmesh.new()
rail=[road_point(153.1+i*.7,5.86) for i in range(10)]
for x,y in rail:
    box(bm,x-.06,x+.06,y-.06,y+.06,0,1.02)
for a,b in zip(rail,rail[1:]):
    for z in (.19,.48,.8):
        beam(bm,(*a,z),(*b,z),.126)
detail('Ciemne deski przy zakręcie',bm,edge,.007)
for j in range(18):
    thuja('Żywopłot przy łuku',*road_point(153.5+.35*j,6.7),2.16+.14*sin(j*4),.69,1300,8210+j)
chainlink('Siatka za łukiem',rail[-1],road_point(165.1,5.86),1.25,2.6,kerb=False)
for j in range(10):
    thuja('Szpaler przy 21',*road_point(160+j*.54,6.4),2.82+.31*sin(j),.48,1700,8310+j)
x,y=road_point(158,4.85)
stonework('Skrzynka przy poboczu',[(x-.21,x+.21,y-.13,y+.13,0,.81),(x-.24,x+.24,y-.16,y+.16,.81,.86,1)],[white,tin])
estate('Kombi na trawie',*road_point(157,-4.7),-61,silver)
for j in range(15):
    s=152+j*2.35
    tree('Skraj parku',*road_point(s,-11.6+1.3*sin(j)),7.8+1.5*cos(j),4.9+.68*sin(j*3),9120+j)
for j in range(39):
    x,y=road_point(152+j*.84,-8.6+1.35*sin(j*3))
    shrub('Podszyt na zakręcie',x,y,1.68+.54*cos(j*2.3),(.084,.204,.031),1350,9270+j,squash=1.12+.31*sin(j))
for s in [149,160,178]:
    bm=bmesh.new()
    beam(bm,(-s+1,road_y(s-1,6.6),0),(-s,road_y(s,6.6),8.8),.16)
    detail('Podpora latarni na łuku',bm,M['pole'])

# A staggered low layer breaks up the park boundary; fields open beyond the gardens.
for j in range(34):
    x,y=road_point(151.6+j*.87,-6.73+.56*cos(j*2))
    shrub('Skraj zarośli',x,y,.83+.27*sin(j),(.13,.25,.034),800,9450+j,squash=.91)
field=noisy('Zboże na wyjeździe',(.32,.29,.061),(.56,.51,.137),4,rough=.97,bump=.22)
pad('Pole za ogrodami',[road_point(s,d) for s,d in [(173,8),(212,8),(212,48),(173,48)]],field,.15)
for j in range(16):
    tree('Zadrzewienia w oddali',*road_point(206+4*sin(j),(-1 if j%2 else 1)*(9+4*(j//2))),5+sin(j),4.6+.6*cos(j),9500+j)
for n,(s,u,v,h,lens) in enumerate([(135,-.94,.34,3.34,16),(141,-.95,.31,3.28,16),
        (142,-.34,.94,3.2,16),(154,.80,.6,3.1,16),(153,-.47,.883,2.6,19)],26):
    x,y=road_point(s)
    add_cam('CamSklep%d'%n,(x,y,2.37),(x+15*u,y+15*v,h),lens)


# 02:42–02:45. Placard on the boards, tractor on a separate field entrance.
bm=bmesh.new()
box(bm,-.73,.73,-.032,.032,.31,.95)
box(bm,-.73,.73,-.039,-.032,.31,.37,1)
box(bm,-.62,-.43,-.04,-.032,.776,.885,2)
for j in range(4):
    box(bm,-.56,.51+.06*cos(j),-.041,-.032,.71-.059*j,.72-.059*j,3)
bm.transform(Matrix.Translation((*road_point(153.62,5.75),0)) @ Matrix.Rotation(-math.radians(62),4,'Z'))
detail('Tablica przy przyczepie',bm,[white,M['post_green'],blue,tin])
pad('Wjazd przy ciągniku',[road_point(s,d) for s,d in
    [(164.87,3.09),(167.91,3.09),(167.48,24),(165.23,24)]],aggregate,.013)
chainlink('Ogród za ciągnikiem',road_point(167.68,5.86),road_point(173,5.86),1.18,2.4,kerb=False)
for j in range(8):
    shrub('Ligustr za ciągnikiem',*road_point(168+j*.63,6.45),.91+.1*sin(j),(.09,.18,.024),1100,6870+j)
bm=bmesh.new()
box(bm,-1.69,1.79,-.49,.49,.48,.89,1)
prism(bm,[(.06,.87),(.06,1.79),(1.6,1.63),(1.85,1.51),(1.85,.87)],'y',-.51,.51)
box(bm,1.849,1.871,-.44,.44,.96,1.39,1)
box(bm,-1.67,.04,-.74,.74,1.17,2.75,2)
box(bm,-1.81,.22,-.88,.88,2.74,2.86)
for d in (-1,1):
    for x in (-1.68,-.68,.04):
        box(bm,x-.044,x+.044,d*.746-.044,d*.746+.044,1.17,2.78,1)
    box(bm,-1.96,-.24,d*.91-.31,d*.91+.31,1.63,1.73)
    for x,r,w in [(-1.11,.79,.263),(1.26,.536,.196)]:
        y=d*.941
        cylinder(bm,(x,y-w,r),(x,y+w,r),r,32,1)
        cylinder(bm,(x,y-w-.02,r),(x,y+w+.02,r),r*.62,28,3)
        cylinder(bm,(x,y-w-.04,r),(x,y+w+.04,r),r*.23,18,4)
        for k in range(20):
            a=math.tau*k/20
            for sign in (-1,1):
                start=(x+r*cos(a),y,r+r*sin(a))
                end=(x+r*cos(a+.14),y+sign*w,r+r*sin(a+.14))
                beam(bm,start,end,.061,1)
            if k%2==0:
                u,v=x+.36*r*cos(a),r+.36*r*sin(a)
                cylinder(bm,(u,y+d*w,v),(u,y+d*(w+.04),v),.026,7,4)
    for i in range(5):
        box(bm,.55+i*.109,.611+i*.109,d*.513-.008,d*.513+.008,1.15,1.49,1)
    for z in (.52,.82):
        box(bm,-.29,.34,d*.781-.156,d*.781+.156,z,z+.059,4)
    box(bm,1.85,1.9,d*.31-.103,d*.31+.103,1.42,1.53,5)
    beam(bm,(-.04,d*.74,2.62),(.12,d*1.04,2.68),.039,1)
    box(bm,.09,.16,d*1.04-.077,d*1.04+.077,2.45,2.71,1)
cylinder(bm,(.38,.401,1.65),(.38,.401,2.52),.068,10,1)
cylinder(bm,(-1.41,.63,2.86),(-1.41,.63,3.01),.09,12,6)
bm.transform(Matrix.Translation((*road_point(166.38,6.37),.02)) @ Matrix.Rotation(-math.radians(152),4,'Z'))
detail('Czerwony ciągnik przy 21',bm,[M['car_red'],M['tyre'],M['glass'],M['pvc'],tin,white,orange])

# Inspection views in order of travel. Append after all previously exported views.
views_route=[
    (262.5,-6.5,228.5,-8.5,2.79),(230.5,-11,221.5,-20,2.61),(232.5,-10.4,220.5,-5.5,2.89),
    (204.5,-11.35,193.5,-20,2.83),(196.5,-11.35,179.5,-3.5,3.52),
    (147.5,-11.35,139,-.5,2.98),(123.5,-11.35,115.5,-2,3.7),
    (104.5,-11.35,91.5,-19,3.28),(79.5,-11.35,66,-2,3.8),(54,-11.35,44,-21,2.71),
    (36,-11.35,25,-20,3.48),(35.5,-11.35,25,-1,3.65),(6,-11.35,1,-1,3.49),
    (-13,-11.35,-28,-20,3.32),(-30,-11.35,-43,-1,3.57),
    (-41,-11.35,-58,-19,2.74),(-64,-11.35,-81,-6,3.77),(-78,-11.35,-90,-19,2.62),
    (-102,-11.35,-122,-9.6,3.46),(-111,-11.35,-119,1,3.11),
    (-121,road_y(121),-132,1,3.58),(-128,road_y(128),-146,-12.7,3.02),
    (*road_point(144),-146,12,3.28),(*road_point(153),*road_point(162,4.2),3.12),
    (*road_point(156),*road_point(166,3.3),2.79)]
for j,(x,y,u,v,z) in enumerate(views_route,1):
    camera=add_cam('CamTrasa%02d'%j,(x,y,2.42),(u,v,z),16.7)
    camera.data.clip_end=450

