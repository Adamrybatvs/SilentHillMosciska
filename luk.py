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
    gable_roof('Dach 21',a,b,-4,4,3.22,6.42,mat,ov=.3,gov=.16)
casements('Okna od drogi',[(x,1,1.44,1.39,'lace') for x in (-9,-5,-1,3,7,9)],-4,-1)
casements('Szczyt 21',[(0,4,.9,1.25,'blind')],11,1,'x')
stonework('Kominy 21',[(x,x+.61,-.58,.04,5.8,7.17) for x in (-8,-1,7)],M['concrete'])
bm=bmesh.new()
for i in range(135):
    x=-11.1+i*.165
    cylinder(bm,(x,-4.31,3.07),(x,0,6.51),.046,6,int(x>3))
detail('Fale pokrycia 21',bm,[M['roof'],tile])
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
chainlink('Siatka za łukiem',rail[-1],road_point(171,5.86),1.25,2.6,kerb=False)
for j in range(14):
    thuja('Szpaler przy 21',*road_point(160+j*.76,6.4),3.12+.31*sin(j),.57,1700,8310+j)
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

