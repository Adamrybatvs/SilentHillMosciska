"""Driveway between the brick cottage and white gable."""
farm=coll('Brama | wjazd i podwórze')
rng=random.Random(631)
oxide=noisy('Brunatna emalia',(.064,.017,.009),(.156,.046,.023),3.7,bump=.08)
rail=noisy('Obramienie bramy',(.037,.012,.008),(.102,.03,.016),8)
rusty=noisy('Rdza na blasze',(.057,.018,.009),(.266,.091,.022),35)
zinc=noisy('Przetarcia',(.095,.082,.068),(.38,.343,.285),26)
bm=bmesh.new()
for a,b,low in [(7.49,8.48,.166),(8.499,11.50,.053)]:
    box(bm,a,b,.018,.056,low,2.079)
    for x in (a,b-.034):
        box(bm,x,x+.034,-.006,.077,low,2.104,1)
    for z in [low, .532,2.06]:
        box(bm,a,b,-.008,.08,z,z+.044,1)
    for z in (.32,1.81):
        x=a-.015 if a<8 else b+.014
        cylinder(bm,(x,0,z),(x,0,z+.147),.026,12,2)
        for h in (z+.02,z+.12):cylinder(bm,(x,0,h),(x,0,h+.011),.029,12,1)
        for dx in (.065,.13):
            u=x+(dx if a<8 else -dx)
            cylinder(bm,(u,.018,z+.076),(u,.004,z+.076),.009,8,1)
for x in (9.49,10.49):
    box(bm,x,x+.009,.012,.022,.576,2.06,1)
for x in (7.44,11.55):box(bm,x-.05,x+.05,-.012,.11,0,2.19,2)
box(bm,7.0,7.395,.015,.07,.07,2.101,1)
box(bm,8.39,8.455,-.019,.02,1.17,1.39,1)
for z in (1.209,1.355):cylinder(bm,(8.422,-.019,z),(8.422,-.026,z),.008,8,3)
cylinder(bm,(8.42,-.018,1.288),(8.42,-.031,1.288),.017,12,2)
box(bm,8.412,8.428,-.03,-.02,1.249,1.29,2)
for z in (1.112,1.306):
    cylinder(bm,(8.31,.02,z),(8.31,-.064,z),.012,10,1)
cylinder(bm,(8.31,-.064,1.11),(8.31,-.064,1.31),.013,10,1)
cylinder(bm,(8.536,-.027,.023),(8.536,-.027,.321),.011,10,2)
for z in (.13,.246):box(bm,8.514,8.56,-.045,.016,z,z+.024,1)
finish('Gate',bm,[oxide,rail,black,zinc],farm,.0023)
# Broken flakes and streaks on the exposed lower seams.
bm=bmesh.new()
for j in range(730):
    x=rng.uniform(7.54,11.45)
    if abs(x-8.49)<.05:continue
    low=.166 if x<8.49 else .053
    z=rng.choice([.57,.571,low+.02]) if j<677 else rng.uniform(.68,1.98)
    y=-.0095 if j<677 else .0165
    rx=rng.uniform(.002,.021)
    rz=rng.uniform(.001,.008)
    if j%13==0:rx,rz=rz,rx*1.6
    z+=rng.uniform(-.012,.012)
    pts=[]
    for k in range(7):
        a=k*math.tau/7
        r=rng.uniform(.48,1.12)
        pts.append(bm.verts.new((x+r*rx*math.cos(a),y-rng.random()*.0003,z+r*rz*math.sin(a))))
    bm.faces.new(pts).material_index=rng.choice([0,0,1,2])
finish('Odpryski emalii',bm,[rusty,zinc,black],farm)
batch('Próg',[(7.44,8.49,-.072,.19,-.06,.154),(8.49,11.56,-.101,.19,-.04,.046)], [M['concrete']])
bm=bmesh.new()
for i in range(5):
    for x0,x1 in [(7.57,8.15),(9.30,10.1)]:
        box(bm,x0,x1,-.52*i-.513,-.52*i,-.041,.029-rng.random()*.006)
finish('Betonowe płyty',bm,M['slabs'],farm,.007)
for j,(x,y) in enumerate([(7.71,-1.7),(7.81,-2.61),(11.46,-1.24),(11.43,-.68),(9.62,-2.87),(9.91,-3.15)]):
    shrub('Chwasty wjazdu '+str(j),x,y,.153,(.152,.235,.047),95,231+j,squash=.59)
bm=bmesh.new()
for i in range(720):
    x,y=rng.uniform(8.15,11.4),rng.uniform(-5.4,-.17)
    if 9.3<x<10.1:continue
    z=.031 if x<9.3 else .021
    r=rng.uniform(.003,.023)
    bm.faces.new([bm.verts.new((x+r*math.cos(k*math.tau/5),y+.65*r*math.sin(k*math.tau/5),z+rng.uniform(.001,.004))) for k in range(5)]).material_index=i%3
finish('Żwir pod bramą',bm,[zinc,M['sand'],M['concrete']],farm)
# Rear row of workshops and open storage bay along the left side.
wash=noisy('Tynk oficyny',(.214,.202,.162),(.52,.518,.449),5)
batch('Oficyny',[(1,7.52,25,37,0,2.77),(.8,7.78,24.8,37.22,2.77,2.9,1),
 (1.7,5.63,17.1,24.99,0,3.83),(1.54,5.8,16.91,25,3.83,3.94,1),
 (5.64,7.74,19.1,25,2.94,3.05,1),(5.64,7.51,24.93,25,0,2.68,2)],[wash,steel,wood])
bm=bmesh.new()
for y in (19.3,22.03,24.85):
    box(bm,7.39,7.56,y,y+.18,0,2.95)
    box(bm,5.54,7.88,y,y+.14,2.81,2.94,1)
for y,w,h in [(25.76,.7,1.69),(27.28,1.23,2.12),(29.46,.75,1.78),(32.05,2.35,2.32)]:
    low=0 if w>1 else .78
    box(bm,7.52,7.57,y,y+w,low,h,1)
    box(bm,7.57,7.58,y+.052,y+w-.052,low+.052,h-.05,2 if low else 3)
    box(bm,7.58,7.61,y+w/2-.022,y+w/2+.022,low,h,1)
for i in range(8):
    for k in range(5):
        h=.13+k*.211
        cylinder(bm,(6.33,20+i*.221,h),(7.17,20+i*.221,h),.105,9,3)
cylinder(bm,(6.77,20,3.05),(6.77,20,3.37),.19,12,4,.238)
finish('Słupy, okna i drewutnia',bm,[wash,black,M['glass'],timber[1],burnt[0]],farm)
estate('Kombi na podwórzu',11.82,21.5,-102,M['frame_grey'])
for i,(x,y) in enumerate([(13.64,18.6),(14.57,20),(5.8,15.7),(14,23.1)]):
    shrub('Krzewy oficyny '+str(i),x,y,1.68,(.065,.149,.023),1900,98+i)
for i,(x,y,h,r) in enumerate([(9,42,6,5),(16,33,5.8,4.7),(12.8,29,4.25,3.51),(3.1,33,6.6,4.61)]):
    tree('Sad oficyny '+str(i),x,y,h,r,672+i)
# Projecting end bay, with paired boarded doors and two small windows.
batch('Warsztat w głębi',[(7.5,9.52,32,37,0,2.71),(7.52,9.66,31.86,37.12,2.71,2.83,1),
 (8.31,9.31,31.93,32,.02,2.12,2),(8.79,8.84,31.9,31.93,.02,2.12,1),
 (7.77,8.07,31.91,32,.82,1.87,3),(7.72,8.12,31.84,32,.78,.82,1)],[wash,steel,timber[2],M['glass']])
grass('GrassBackLane',7.72,12,9.3,26,62,seed=946,hmul=1.42)
cam_gate=add_cam('CamBrama1',(9.65,-9,2.94),(9.37,0,2.98),26)
add_cam('CamBrama2',(9.52,-5.2,2.15),(9.48,0,1.13),39)
add_cam('CamBrama3',(9.65,-9,2.94),(9.42,0,2.27),114)

