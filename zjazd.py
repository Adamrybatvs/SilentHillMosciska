"""Field entrance across from the terraces. X decreases to the right in a south-facing view."""
farm=coll('Zjazd | ogród przy bliźniaku')
rng=random.Random(461)
fy=FY_S
graphite=simple('Malowane przęsła',(.038,.045,.054),.54,.32)
split=[noisy('Łupek słupka '+str(j),tuple(.56*c for c in col),col,16,bump=.43) for j,col in enumerate([(.33,.31,.26),(.43,.412,.362),(.279,.276,.264)])]
bm=bmesh.new()
for x in [-31.4,-26.6,-21.7,-20.1,-15.9,-8.4]:
    for j in range(8):
        box(bm,x-.188,x+.188,fy-.185,fy+.185,.181*j,.181*j+.178,rng.randrange(3))
    box(bm,x-.219,x+.219,fy-.214,fy+.214,1.446,1.503,3)
for a,b,n in [(-31.4,-21.7,4),(-15.9,-8.4,3),(-21.7,-20.1,1)]:
    gate=n==1
    if not gate:
        for j in range(2):
            left=a
            while left<b-.009:
                end=min(left+.63,b)
                box(bm,left,end-.005,fy-.129,fy+.129,.163*j,.163*j+.159,rng.randrange(3))
                left=end
        box(bm,a,b,fy-.154,fy+.154,.327,.377,3)
    for k in range(n):
        l=a+k*(b-a)/n
        r=a+(k+1)*(b-a)/n
        for x in [l+.053,r-.053]:
            box(bm,x-.035,x+.035,fy-.05,fy+.05,.073 if gate else .367,1.426,3)
        for j in range(9 if gate else 7):
            h=(.074 if gate else .387)+.146*j
            box(bm,l+.062,r-.062,fy-.037,fy+.037,h,h+.101,3)
        if not gate and k and abs(l+26.55)>.1:
            box(bm,l-.045,l+.045,fy-.067,fy+.067,.36,1.436,3)
    if gate:
        box(bm,-20.54,-20.49,fy-.052,fy+.051,.076,1.405,3)
        box(bm,-20.67,-20.44,fy+.05,fy+.107,.98,1.011,3)
box(bm,-12.05,-11.89,fy+.039,fy+.058,.622,.87,4)
box(bm,-12.02,-11.95,fy+.059,fy+.061,.751,.818,5)
finish('Przęsła, furtka i dzielone słupki',bm,split+[graphite,M['pvc'],blue],farm,.003)
chainlink('Granica z łąką',(-8.4,fy),(-10.92,-37),1.41,2.24,M['chainlink_green'],False)
# Bordered paving with a turn towards the sheds.
bm=bmesh.new()
sections=[(SY,-20.1,-15.9),(-22.43,-19.94,-16.06),(-27,-19.93,-16.12),(-30,-19.94,-16.24),(-33,-19.84,-15.26),(-35,-19.5,-12.26),(-37,-19,-11.85),(-39,-17.56,-12)]
for (y,a,b),(v,c,d) in zip(sections,sections[1:]):
    for i,(l,r,ll,rr) in enumerate([(a,b,c,d),(a,a+.123,c,c+.123),(b-.123,b,d-.123,d)]):
        prism(bm,[(l,y),(r,y),(rr,v),(ll,v)],'z',-.075,.026 if not i else .035,int(i>0))
box(bm,-21.57,-20.06,-26.87,fy+.58,-.068,.022)
box(bm,-20.09,-16,-14.87,-14.49,.029,.045,2)
for i in range(59):
    x=-20.04+.068*i
    box(bm,x,x+.031,-14.85,-14.51,.045,.049,3)
finish('Zjazd z kostki i odwodnienie',bm,[M['cobbles'],M['concrete'],graphite,steel],farm)
for i,(x,y) in enumerate([(-21.02,-19.71),(-11.1,-19.83),(-21.36,-21.61)]):
    batch('Pokrywa w trawie '+str(i),[(x-.24,x+.24,y-.235,y+.235,-.05,.033),(x-.166,x+.166,y-.166,y+.166,.033,.055,1),(x-.041,x+.041,y-.014,y+.014,.055,.059,2)],[M['concrete'],rusty,black])
# Utility shed, covered seating and garden steps.
batch('Blaszany składzik',[(-15.44,-11.43,-34.82,-31,0,2.42),(-15.53,-11.33,-34.92,-30.9,2.42,2.54,1)]+[(-15.41+.144*j,-15.395+.144*j,-31,-30.982,.06,2.41,1) for j in range(28)],[M['metal_light'],steel])
batch('Schodki ogrodu',[(-15.7+.13*j,-14.1,-28.3,-26.9,0,.135*(j+1)) for j in range(4)]+[(-15.34,-14.04,y,y+.22,0,.83,1) for y in [-28.53,-26.93]],[M['concrete'],split[1]])
bm=bmesh.new()
for x in [-21.22,-16.71]:
    for y in [-45.3,-41.15]:
        box(bm,x-.072,x+.072,y-.072,y+.072,0,2.45)
        for dx,dy in [((1 if x<-20 else -1),0),(0,(1 if y<-43 else -1))]:
            beam(bm,(x,y,1.86),(x+.54*dx,y+.54*dy,2.42),.087)
for y in [-45.3,-41.15]:
    box(bm,-21.4,-16.52,y-.074,y+.074,2.32,2.48,1)
for j in range(12):
    box(bm,-21.2,-16.74,-45.32,-45.26,.15+j*.179,.31+j*.179,1)
for y,h in [(-43.8,.47),(-43.17,.81),(-42.54,.47)]:
    box(bm,-20.5,-17.6,y-.215,y+.215,h-.072,h,1)
    for x in (-20.32,-17.78):box(bm,x-.069,x+.069,y-.06,y+.06,0,h,2)
finish('Altana i stół z ławkami',bm,[M['render_light'],pine,graphite],farm)
bm=bmesh.new()
v=[bm.verts.new((x,y,2.43)) for x,y in [(-21.6,-45.65),(-16.33,-45.65),(-16.33,-40.8),(-21.6,-40.8)]]
peak_v=bm.verts.new((-18.96,-43.22,3.54))
for i in range(4):bm.faces.new([v[i],v[(i+1)%4],peak_v])
finish('Czterospadowy dach altany',bm,graphite,farm).modifiers.new('Okap','SOLIDIFY').thickness=.09
for i,(x,y,h,r) in enumerate([(-20.59,-28.06,3.98,.65),(-14.11,-25.16,2.3,.77),(-6.77,-28.5,8.48,1.92),(-8.84,-29,7.53,1.57),(-11.06,-29.4,6.12,1.02)]):
    thuja('Iglak przy zjeździe '+str(i),x,y,h,r,6800,531+i)
for i,(x,y,h,r) in enumerate([(-2.51,-27.5,5.61,3.84),(-2.07,-24.3,3.15,2.09),(-13.1,-48,5.63,3.68),(-22,-49,5.64,4.48),(-25,-41.42,6.16,3.25),(11.8,-42.9,4.88,3.12)]):
    tree('Sad przy altanie '+str(i),x,y,h,r,881+i)
for i,(x,y,r) in enumerate([(-8.86,-23.9,.65),(-9.92,-24.38,.83),(-11.45,-26,1.31),(-12.4,-27.4,1.41),(-23.66,-24.45,.52),(-28,-24.14,.47),(-2.16,-21.42,1.3),(-6.55,-23.25,1.19)]):
    shrub('Rabata przed domem '+str(i),x,y,r,(.39,.42,.045) if not i else (.133,.22,.038),1700,740+i)
grass('GrassMeadow',-8.67,1.45,-23.03,-19.11,242,skip=lambda x,y:y>-21.55+1.84*math.sin((x+7.86)*.38),seed=714,flowers=lambda x,y:x<-4.3,hmul=6.9)
grass('GrassDaisies',-31.3,-21.79,fy+.22,fy+1.43,186,seed=669,flowers=lambda x,y:True,hmul=.85)
# Dark glazing strip at the seam joining the two tiled roof halves.
bm=bmesh.new()
beam(bm,(-31.4,-31.35,7.99),(-31.4,-26.57,3.21),.139)
for i in range(146):
    x=-31.26+i*.069
    z=2.93+rng.uniform(-.135,.015)
    cylinder(bm,(x,-26.52,3.03),(x,-26.52,z),.004,5,1)
    cylinder(bm,(x,-26.52,z),(x,-26.52,z-.026),.009,5,2)
finish('Łączenie dachu i lampki pod okapem',bm,[graphite,steel,M['pvc']],farm)
for piece in ['Altana i stół z ławkami','Czterospadowy dach altany']:
    bpy.data.objects[piece].data.transform(Matrix.Translation((1.38,1.26,0)))
# Continue the grass and kerbstones up to the field entrance.
batch('Trawnik przy hydrancie',[(-9.62,1.05,SY-.83,SY,-.05,.0015)],[M['grass']])
batch('Krawędź przy wjeździe',[(x,x+.886,SY-.151,SY,-.07,.011) for x in [-20.95,-15.88,-14.98,-14.08,-13.18,-12.28,-11.38,-10.48,-9.58,-8.68,-7.78,-6.88,-5.98,-5.08,-4.18,-3.28,-2.38,-1.48,-.58]],[M['concrete']])
grass('GrassEntry',-9.57,1.03,SY-.82,SY-.15,186,seed=117,hmul=.43)
views=[(-4.42,-11.28,-4.34,-27,4.09,16),(-4.42,-11.28,3.85,-26,3.72,16),(2.84,-11.46,-16,-26,3.21,17),(-19.42,-11.88,-21.78,-27,3.02,18.3)]
for i,(x,y,u,v,z,lens) in enumerate(views,1):
    cam=add_cam('CamZjazd'+str(i),(x,y,2.28),(u,v,z),lens)
    if i==1:cam_drive=cam

