"""Street View frontage. Executed by build_house.py with its mesh and material helpers."""
frontage = coll("Mosciska | paired cottages")
verge = coll("Mosciska | verge and repairs")
rng = random.Random(30278)
face = -21.7
fy = -18.3
ridge = 8.15
eave = 4.15
def finish(name, mesh, mats, group=frontage, bevel=0):
    ob = make_obj(name, mesh, mats, c=group)
    if bevel:
        mod = ob.modifiers.new("Edge highlights", 'BEVEL')
        mod.width, mod.segments = bevel, 2
    return ob

from mathutils import Matrix
def shift(names, dx, dy=0.0):
    """Moves finished objects, by the beginning of their names, in the layout before the bend."""
    for ob in scene.objects:
        if ob.name.startswith(tuple(names)):
            ob.data.transform(Matrix.Translation((dx, dy, 0)))

green = noisy("Limewash", (.36,.56,.19), (.47,.68,.27), 1.6, bump=.12)
eternit = pbr("Old eternit","asbestos_sheet_02",tint=(1.05,1.02,.93),dirt=.25,normal_strength=2.2) if MANIFEST else M["roof"]
rust = noisy("Oxide panels", (.46,.13,.065), (.60,.20,.10))
for a,b,mat in [(12.5,24,M["render_grey"]), (24,32,green)]:
    gable_body("HouseS1." + mat.name,a,b,face-8,face,eave,ridge,mat)
    gable_roof("HouseS1Roof." + mat.name,a,b,face-8,face,eave,ridge,eternit if a<24 else M["frame_brown"],
               ov=.3,gov_lo=.23 if a<24 else 0,gov_hi=.23 if a==24 else 0)
bm=bmesh.new()
box(bm,12.46,32.04,face-8.04,face+.04,0,.49)
for x0,x1,z0,z1 in [(24.28,25.32,.49,3.98),(29.15,30.55,.49,1.74),(29.15,30.55,2.18,4)]:
    box(bm,x0,x1,face,face+.016,z0,z1,1)
finish("Plinth and painted fields",bm,[M["stone"],rust])
bm=bmesh.new()
for x,closed in [(14.23,False),(18.34,False),(22.58,True),(27.1,False)]:
    def panel(a,b,z0,z1,d,mi):
        box(bm,x+a,x+b,face,face+d,z0,z1,mi)
    panel(-.84,.84,1.25,2.91,.042,0)
    panel(-.76,.76,1.31,2.83,.065,1)
    for dx in [-.67,.04]:
        panel(dx,dx+.62,1.4,2.74,.073,2)
    panel(-.88,.88,1.19,1.26,.22,0)
    panel(-.86,.86,2.87,3.07,.19,3)
    for j in range(31 if closed else (7 if x<20 else 2)):
        z=2.86-j*.051
        panel(-.76,.76,z-.047,z,.139,3)
    for dx in [-.79,.76]:
        panel(dx,dx+.034,1.26,2.87,.13,3)
finish("PVC casements | roller shutters and sills",bm,[M["dark_trim"],M["pvc"],M["glass"],M["frame_grey"]],bevel=.004)
# Pressed pantiles, with course overlaps and a raised roll on each side lap.
tiles=[noisy("Kiln %d"%i,tuple(.62*v for v in col),col,5,bump=.18)
       for i,col in enumerate([(.35,.105,.055),(.28,.11,.07),(.44,.106,.064),(.24,.09,.052),(.055,.32,.88),(.98,.54,.035)])]
bm=bmesh.new()
for row in range(19):
    for col in range(35):
        x=24+col*.235
        y=face+.3-row*.2265
        mi=rng.choice([0,1,2,3])
        if 13<=row<=17 and 10<=col<24:
            mi=4 if col>=17 else 5
        rows=[]
        for dy,lift in [(0,.065),(-.035,.068),(-.245,.029)]:
            rows.append([bm.verts.new((x+u,y+dy,eave+face-y-dy+lift+h+.105))
                         for u,h in [(0,0),(.05,-.009),(.12,0),(.158,.036),(.19,.043),(.219,.025),(.237,0)]])
        for a,b in zip(rows,rows[1:]):
            for j in range(6):
                bm.faces.new([a[j],a[j+1],b[j+1],b[j]]).material_index=mi
ob=make_obj("Pantiles | blue and yellow courses",bm,tiles,c=frontage,recalc=False)
for poly in ob.data.polygons:
    if poly.normal.z<0: poly.flip()
ob.modifiers.new("Tile thickness","SOLIDIFY").thickness=.016
bm=bmesh.new()
for dx,dy,off,mi in [(.5,.41,.23,0),(.42,.33,.25,1)]:
    roof_y=face-2.15
    profile=[(roof_y+t,eave+face-roof_y-t+dz) for t,dz in [(-dy,.11),(dy,.11),(dy,off),(-dy,off)]]
    prism(bm,profile,"x",27.5-dx,27.5+dx,mi)
finish("Rooflight and flashing",bm,[M["black_metal"],M["glass"]])
bm=bmesh.new()
for k in range(60):
    x=12.23+k*.335
    cylinder(bm,(x,face-4,ridge+.05),(x+.35,face-4,ridge+.05),.136,12,0 if x<24 else 1,r1=.122)
for x in [18.2,23.1]:
    box(bm,x-.32,x+.32,face-4.55,face-3.98,7.36,8.48,2)
    box(bm,x-.39,x+.39,face-4.61,face-3.92,8.48,8.59)
finish("Capped stacks and ridge",bm,[M["dark_trim"],tiles[1],M["brick_dark"]])
bm=bmesh.new()
def pipe(a,b,r=.05,mi=0):
    cylinder(bm,a,b,r,10,mi)
pipe((12.25,face+.34,3.81),(32.22,face+.34,3.81),.092)
for x in [12.67,24.17,31.82]:
    path=[(x,face+.34,3.81),(x,face+.34,3.66),(x,face+.095,3.45),(x,face+.095,.23),(x,face+.28,.08)]
    for a,b in zip(path,path[1:]): pipe(a,b,.069)
    for z in [.3,1.65,3.24]: pipe((x,face+.095,z),(x,face+.095,z+.055),.084,1)
for k in range(37):
    x=12.36+k*.54
    pipe((x,face+.34,3.81),(x+.028,face+.34,3.81),.099,1)
pipe((25.4,face-2.97,7),(25.4,face-2.97,9.96),.032)
for z in [9.47,9.91]:
    pipe((25.4,face-3.24,z),(25.4,face-2.71,z),.022)
    for y in [face-3.23,face-2.72]: pipe((25.4,y,z),(25.4,y,z+.1),.04,1)
pipe((23.84,face+.43,3.04),(23.84,face+.43,4.78),.018,1)
box(bm,23.74,23.94,face+.36,face+.5,4.5,4.74,2)
for i in range(9):
    z=3.12+i*.07
    pipe((23.5,face+.45,z),(24.18,face+.45,z),.01,1)
for z in [3.1,3.62]:
    pipe((23.84,face,z),(23.84,face+.45,z),.022)
finish("Rainwater goods and aerials",bm,[M["dark_trim"],M["metal"],M["pvc"]])
wire("Cottage service",sag((25.4,face-2.97,9.96),(28.7,PY,8.25),1.16))
for name,p,q in [("Garden east",(32,face),(32,fy)),("Garden front",(32,fy),(15.5,fy)),("Garden west",(15.5,fy),(15.5,face)),("Garden division",(24,fy),(24,face))]:
    chainlink(name,p,q,h=1.13,post_every=2.25,mesh_mat=M["chainlink_green"],kerb=False)
bm=bmesh.new()
for x in [17.12,18.3,24,31.98]:
    cylinder(bm,(x,fy+.04,0),(x,fy+.04,1.19),.044)
for a,b in [(15.5,17.1),(17.16,18.27),(18.34,32)]:
    cylinder(bm,(a,fy,.11),(b,fy,.11),.023)
box(bm,32,32.05,fy-1.08,fy-.92,.74,.98,1)
finish("Garden gate and enamel plate",bm,[M["post_green"],M["paint_white"]])
thuja("Golden cypress",19.94,-19.45,2.72,.88,9000,955)
for v in bpy.data.objects["Golden cypress_leaves"].data.color_attributes["Col"].data:
    r0,g0,b0,a0=v.color
    v.color=(.44+g0*3,.38+g0*2.2,.0,a0)
for i in range(6):
    shrub("Boundary privet %d"%i,16-i*.84,-19.46,1.17,(.065,.16,.022),n=2300,seed=50+i)
blue=simple("Postal blue",(.018,.056,.44),.39,.24)
bm=bmesh.new()
for x in [14.8,15.86]:
    cylinder(bm,(x,-16.44,0),(x,-16.44,1.12),.04,10,0)
box(bm,14.57,16.09,-16.61,-16.27,.83,1.34)
box(bm,14.52,16.14,-16.65,-16.23,1.34,1.38)
for k in range(4):
    x=14.6+.37*k
    box(bm,x,x+.354,-16.27,-16.218,.86,1.31)
    box(bm,x-.013,x+.364,-16.69,-16.22,1.38,1.413,2)
    for n in range(5): box(bm,x+.028+n*.061,x+.055+n*.061,-16.225,-16.21,.89,.921,2)
    box(bm,x+.032,x+.322,-16.218,-16.205,1.205,1.238,1)
    box(bm,x+.045,x+.31,-16.245,-16.19,1.24,1.26)
    cylinder(bm,(x+.29,-16.246,1),(x+.29,-16.22,1),.022,10,2)
finish("Blue post boxes",bm,[blue,M["black_metal"],M["metal"]],verge,.006)

cam_mosciska=add_cam("CamMosciska",(35,-11.25,2.17),(15,-20.45,1.42),18)
cam_mosciska["reference"]="HBmTye82whRq4355UW-y_g | 302.78 deg | approximate local fit"
add_cam("CamCottages",(23.75,-10.65,2.1),(23.75,face,3.6),17)

# The white gable is farther down the road, clear of the track and field.
for ob in C_SITE.objects:
    if ob.name.startswith("GarageS"):
        ob.location += Vector((16,-16,0))
# Keep the tiling on the two roof halves aligned to the step at the gutter.
bm=bmesh.new()
box(bm,25.01,26.35,1.12,3.88,3.14,3.36)
box(bm,25.01,25.09,1.69,3.31,3.36,5.46,1)
for y in [1.8,2.55]:
    box(bm,25.09,25.11,y,y+.65,3.49,5.34,2)
for y in [1.14,3.86]:
    box(bm,25.0,26.35,y-.044,y+.044,3.36,4.27)
    box(bm,25.0,26.35,y-.055,y+.055,4.27,4.32,1)
for y in [1.14,2.06,2.98,3.86]:
    box(bm,26.28,26.36,y-.04,y+.04,3.34,4.33,1)
box(bm,26.29,26.34,1.14,3.86,3.36,4.27,3)
box(bm,26.27,26.37,1.11,3.89,4.27,4.33,1)
finish("PV house | balcony and French doors",bm,[M["render_white"],M["frame_grey"],M["glass"],M["render_light"]],verge,.015)
wire("PV service",sag((28.7,PY,8),(25.12,.7,5.46),.33))
for k in range(3):
    wire("Pole loop %d"%k,[(28.85+.05*k,PY+.37*math.cos(i*.157),8.06+.65*math.sin(i*.157)) for i in range(41)])
bm=bmesh.new()
for z in [7.82,8.15,8.46]:
    cylinder(bm,(28.7,PY-.49,z),(28.7,PY+.49,z),.023)
    for y in [PY-.44,PY+.44]:
        for h in [0,.063]:
            cylinder(bm,(28.7,y,z+h),(28.7,y,z+h+.047),.056,10,1)
finish("Service brackets",bm,[M["black_metal"],M["pvc"]],verge)
# Garden walls and lane-side entrance
wood=[noisy("Stained boards %d"%i,(.056,.016,.008),color,6) for i,color in enumerate(
      [(.29,.089,.036),(.19,.064,.03),(.31,.113,.048)])]
bm=bmesh.new()
def boards(a,b,y,gate=False):
    n=round((b-a)/.136)
    for j in range(n):
        x=a+(b-a)*j/n
        h=1.51+rng.uniform(-.012,.012)
        if gate: h-=.21*(2*(j+.5)/n-1)**2
        box(bm,x+.005,x+(b-a)/n-.005,y-.039,y+.005,.105,h,rng.randrange(3))
    for x in [a,b]:
        box(bm,x-.04,x+.04,y-.055,y+.04,.02,1.56,3)
    box(bm,a,b,y-.085,y+.055,0,.103,4)
for a,b in [(10.29,11.35),(12.48,14),(14,15.55),(15.55,17.1),(17.1,18.9),(18.9,20.8)]: boards(a,b,fy)
boards(11.42,12.41,fy,True)
for k in range(80):
    y=fy-.138*(k+1)
    box(bm,10.25,10.31,y,y+.13,.105,1.5,rng.randrange(3))
    if k%15==0: box(bm,10.23,10.34,y,y+.1,0,1.56,3)
box(bm,10.21,10.36,fy-.138*80,fy,0,.104,4)
finish("Willow garden | timber boards",bm,wood+[M["black_metal"],M["concrete"]],frontage,.004)
for i in [0,.14]:
    arch=wire("Wicket arch",[(11.4+j*.051,fy+.025,1.32+i+.22*math.sin(j*math.pi/20)) for j in range(21)])
    arch.data.bevel_depth=.022
bm=bmesh.new()
for j in range(5):
    x=11.52+.198*j
    z=1.39+.22*math.sin((x-11.4)*math.pi/1.02)
    for k in range(12):
        def pt(i): return (x+.064*math.cos(i*math.pi/6),fy+.025,z+.064*math.sin(i*math.pi/6))
        cylinder(bm,pt(k),pt(k+1),.01,6)
box(bm,11.49,11.66,fy+.03,fy+.08,.89,.92)
finish("Wicket rings and latch",bm,M["black_metal"])
bm=bmesh.new()
box(bm,10.68,12.5,-26.12,-21.59,0,2.47)
box(bm,11.1,12.1,-21.59,-21.55,.09,2.21,1)
box(bm,11.22,11.98,-21.55,-21.52,1.19,2.03,2)
prism(bm,[(10.3,2.4),(12.6,2.83),(12.6,2.94),(10.3,2.51)],"y",-26.4,-21.26,3)
finish("Side vestibule",bm,[M["render_khaki"],M["door"],M["glass"],M["metal_brown"]])
gable_body("Garden shed",10.6,15.3,-34.2,-30.1,2.27,2.83,M["fence"])
gable_roof("Garden shed roof",10.6,15.3,-34.2,-30.1,2.27,2.83,M["metal_brown"],ov=.23)
bm=bmesh.new()
for i in range(19):
    x=10.89+i*.15
    box(bm,x,x+.144,-30.1,-30.05,.08,2.18,i%3)
finish("Shed doors",bm,wood)
# Trailing vine on the two exposed planes of the west corner
bm=bmesh.new()
cl=bm.loops.layers.color.new("Col")
for i in range(90):
    d=rng.uniform(-5.3,4)
    for j in range(rng.randint(10,84)):
        t=d+.17*math.sin(j*.13+i)
        z=3.97+max(0,-d*.91)-.051*j
        if z<.12: break
        q=(12.38+max(t,0)+rng.uniform(-.16,.16),face+.24+min(t,0)+rng.uniform(-.16,.16),z)
        leaf(bm,cl,q,(-1,1,.3),rng.uniform(.13,.25),jitter_col((.21,.43,.045),.32,rng),IVY_SHAPE,rng)
foliage_obj("Vine over cottage eaves",bm)
# Gravel access, fan at road and wider turning area behind the garden
gravel=pbr("Lane aggregate","asphalt_02",tint=(.68,.584,.48),scale_mul=.5) if MANIFEST else M["sand"]
bm=bmesh.new()
track=[(-14.45,1.05,9.1),(-15.27,1.7,8.56),(-17,2.75,7.88),(-20,3.98,7.96),
       (-23,4.41,8.41),(-26,4.71,8.9),(-29,4.98,9.33),(-33,5.1,9.57),(-35,5.6,14.7),(-39.25,6,15)]
for (y,a,b),(yy,aa,bb) in zip(track,track[1:]):
    prism(bm,[(a,y),(b,y),(bb,yy),(aa,yy)],"z",-.055,.014)
finish("Field drive",bm,gravel,verge)
bm=bmesh.new()
for _ in range(1600):
    i=rng.randrange(len(track)-1)
    y,a,b=track[i]
    yy,aa,bb=track[i+1]
    t=rng.random()
    x=rng.choice([a+(aa-a)*t,b+(bb-b)*t])+rng.gauss(0,.21)
    bmesh.ops.create_icosphere(bm,subdivisions=1,radius=rng.uniform(.006,.027),
                                matrix=Matrix.Translation((x,y+(yy-y)*t,0)))
for _ in range(310):
    x,y=rng.gauss(5.4,.63),rng.gauss(-36,.58)
    z=.78*max(0,1-math.hypot(x-5.4,y+36)/1.51)
    bmesh.ops.create_icosphere(bm,subdivisions=1,radius=rng.uniform(.06,.17),matrix=Matrix.Translation((x,y,z)))
finish("Loose aggregate and gravel heap",bm,gravel,verge)
bm=bmesh.new()
for x in [1.12,1.59]:
    box(bm,x-.058,x+.058,-17.06,-16.94,0,.86)
    box(bm,x-.059,x+.059,-16.94,-16.93,.31,.59,1)
    box(bm,x-.059,x+.059,-16.94,-16.93,.59,.81,2)
    for z in [.41,.5,.68,.74]:
        box(bm,x-.035,x+.035,-16.93,-16.921,z,z+.012,3)
cylinder(bm,(.42,-17,0),(.42,-17,1.01),.071,16,2)
cylinder(bm,(.42,-17,.81),(.42,-17,.98),.125,16,2,r1=.095)
cylinder(bm,(.42,-17,.98),(.42,-17,1.06),.095,16,2,r1=.02)
cylinder(bm,(.21,-17,.86),(.63,-17,.86),.066,12,2)
for x in [.21,.6]: cylinder(bm,(x,-17,.86),(x+.035,-17,.86),.084,12,4)
finish("Hydrant and twin blue markers",bm,[blue,M["pvc"],M["flag_red"],M["black_metal"],M["metal"]],verge,.004)
# The paved entrance and the garden by the field are detailed in zjazd.py.
for i,x in enumerate([-10,-7,-4,-2]):
    shrub("Hedgerow %d"%i,x,-25.5,1.8,(.18,.37,.05),n=4000,seed=358+i)
grass("Field margin",-21,-.9,-27,-23,130,seed=146,hmul=6)
crop=noisy("Spring field",(.12,.22,.022),(.39,.46,.066),1.2,bump=.5,bump_scale=13)
bm=bmesh.new()
prism(bm,[(-83,-.2),(-27,-.2),(-27,.025),(-43,2.25),(-83,5.8)],"x",-21.2,1)
finish("Rising field",bm,crop,verge)
for i,x in enumerate([-41,-33,-25,-17,-9,-2,6,19,30]):
    tree("Field edge %d"%i,x,-62-rng.uniform(0,8),7,5.4,410+i)
# Trodden earth along the shoulder in overlapping patches, and a faded longitudinal joint
dust=noisy("Dry wheel rut",(.23,.175,.115),(.46,.375,.265),9,bump=.3)
bm=bmesh.new()
for i in range(210):
    x=rng.uniform(13,39)
    side=i%3
    y=-15.0-(.62*side)+rng.gauss(0,.10)
    r0=rng.uniform(.22,.55)
    if y+r0*.4>-14.75: y=-14.75-r0*.4
    bm.faces.new([bm.verts.new((x+1.7*r0*math.cos(j*.4833)*(1+.3*noise.noise(Vector((i*2.7,j*.8,0)))),
                                y+.45*r0*math.sin(j*.4833)*(1+.4*noise.noise(Vector((i*2.7,j*.8,5)))),.0012+.0004*(i%9))) for j in range(13)])
for i in range(1000):
    x=rng.uniform(14,42)
    y=rng.gauss(-15.53,.39)
    if y>-15.32: continue
    size=rng.uniform(.013,.072)
    bm.faces.new([bm.verts.new((x+size*math.cos(j*1.047),y+size*.6*math.sin(j*1.047),.002+rng.random()*.001)) for j in range(6)])
finish("Rutted verge",bm,dust,verge)
bm=bmesh.new()
for i in range(450):
    x=i*.2-40
    y=-11.54+.034*math.sin(x*.47)
    box(bm,x,x+.2,y,y+rng.uniform(.016,.039),-.06,-.038)
finish("Road seam",bm,M["asphalt_patch"],verge)
add_cam("CamFieldDrive",(-4,-11.8,2.26),(6.1,-22.4,3.54),15)
add_cam("CamWillowGate",(8,-12.1,2.19),(14.6,-21.4,4.2),15)
add_cam("CamFromTerrace",(-30,-11.5,2.17),(0,-10,3.2),17)
add_cam("CamFromSolar",(39,-11.6,2.2),(9,-10.35,4.75),17)
add_cam("CamBrickAndWillow",(-8.1,-11.24,2.13),(14,-10.25,3.52),14)

def inscription(label,x,y,z,size):
    data=bpy.data.curves.new(label,"FONT")
    data.body=label
    data.align_x='CENTER'
    data.align_y='CENTER'
    data.size=size
    data.extrude=.001
    ob=bpy.data.objects.new(label,data)
    verge.objects.link(ob)
    ob.location=(x,y,z)
    ob.rotation_euler=(math.pi/2,0,math.pi)
    data.materials.append(M["paint_white"])
for k in range(4):
    inscription("P O C Z T A",14.77+.37*k,-16.206,1.083,.054)
# The extra height on the utility drive is the crown of the gravel.
grass("Track margin",-3.5,-.6,-26,-18.9,245,seed=878,hmul=4.2)
grass("Clipped garden",17.1,31.98,face+.05,fy-.03,380,seed=817,hmul=.46)
grass("Edge tufts",14,41,-16.34,-14.53,300,seed=617,hmul=.39,
      skip=lambda x,y: 38.2<x<42.8 or abs(y+14.84-.125*math.sin(x*.67))<.32 or abs(y+15.88-.125*math.sin(x*.67))<.13)
# Fill the sight lines beyond the core street. The bend is an estimate.
for k,(x,y) in enumerate([(-83.2,-31.6),(-87,22),(-101,-52),(-131,26),(-146,-60),
                          (54,16),(68,-25),(77,13),(87,-21),(94,16),(110,-23),
                          (-57,-49),(-52,-52),(-42,-47),(49,14),(34,6)]):
    tree("Roadside canopy %02d"%k,x,y,rng.uniform(4.6,6.6),rng.uniform(3.55,5.2),806+k)

west_script = os.path.join(os.path.dirname(detail_script), "zachod.py")
with open(west_script,encoding="utf8") as west_source:
    west_namespace = globals().copy()
    exec(compile(west_source.read(),west_script,"exec"),west_namespace)
    cam_west = west_namespace["cam_west"]
east_script = os.path.join(os.path.dirname(detail_script), "wschod.py")
with open(east_script,encoding="utf8") as source:
    east_namespace = west_namespace.copy()
    exec(compile(source.read(),east_script,"exec"),east_namespace)
    cam_east = east_namespace["cam_east"]
nr_script=os.path.join(os.path.dirname(detail_script),"nr12.py")
with open(nr_script,encoding="utf8") as source:
    nr_namespace=east_namespace.copy()
    exec(compile(source.read(),nr_script,"exec"),nr_namespace)
    cam_12=nr_namespace["cam_12"]
stone_script=os.path.join(os.path.dirname(detail_script),"kamienny.py")
with open(stone_script,encoding="utf8") as source:
    stone_namespace=nr_namespace.copy()
    exec(compile(source.read(),stone_script,"exec"),stone_namespace)
    cam_stone=stone_namespace["cam_stone"]
barn_script=os.path.join(os.path.dirname(detail_script),"wiata.py")
with open(barn_script,encoding="utf8") as source:
    barn_namespace=stone_namespace.copy()
    exec(compile(source.read(),barn_script,"exec"),barn_namespace)
    cam_barn=barn_namespace["cam_barn"]
gate_script=os.path.join(os.path.dirname(detail_script),"brama.py")
with open(gate_script,encoding="utf-8-sig") as source:
    exec(compile(source.read(),gate_script,"exec"),barn_namespace)
    cam_gate=barn_namespace["cam_gate"]
drive_script=os.path.join(os.path.dirname(detail_script),"zjazd.py")
with open(drive_script,encoding="utf-8-sig") as source:
    exec(compile(source.read(),drive_script,"exec"),barn_namespace)
    cam_drive=barn_namespace["cam_drive"]
stop_script=os.path.join(os.path.dirname(detail_script),"przystanek.py")
with open(stop_script,encoding="utf-8-sig") as source:
    stop_namespace=west_namespace.copy()
    stop_namespace.update(beam=barn_namespace["beam"])
    exec(compile(source.read(),stop_script,"exec"),stop_namespace)
    cam_stop=stop_namespace["cam_stop"]
route_script=os.path.join(os.path.dirname(detail_script),"trasa.py")
with open(route_script,encoding="utf8") as source:
    route_namespace=barn_namespace.copy()
    exec(compile(source.read(),route_script,"exec"),route_namespace)
pitch_script=os.path.join(os.path.dirname(detail_script),"boisko.py")
with open(pitch_script,encoding="utf8") as source:
    exec(compile(source.read(),pitch_script,"exec"),route_namespace)
middle_script=os.path.join(os.path.dirname(detail_script),"srodek.py")
with open(middle_script,encoding="utf8") as source:
    exec(compile(source.read(),middle_script,"exec"),route_namespace)
# Preserve metre-scale UVs while bending both ends outside the reference area.
import numpy as np
# Incoming and outgoing tangents in the satellite view differ by ~62 degrees.
# Use concentric circles for the road edges. At fixed x each edge joins its
# tangent at a different station, preserving the width even on the straight.
# The third recording puts the start of the western turn 23.4 m further than it was first built.
CURVE=138.4
def bend(x,y,start=CURVE):
    # The turn by the pitch was read off the kerb at five Street View positions.
    east=x-209.5
    run=np.maximum(-x-start,0)
    radius=42-np.clip(y+11.35,-4,8)
    angle=np.deg2rad(62)
    arc=np.minimum(run,radius*np.sin(angle))
    return (.00168*np.clip(east,0,70)**2+.235*np.maximum(east-70,0)
            +radius-np.sqrt(radius**2-arc**2)+(run-arc)*np.tan(angle))

def curve(start):
    def road_y(s,d=0):
        return float(-11.35+d+bend(-s,-11.35+d,start))
    def road_point(s,d=0):
        # Station s is the negative x coordinate of the centreline.
        a=math.asin(min(math.sin(math.radians(62)),max(0,(s-start)/42)))
        return (-s+d*math.sin(a),road_y(s)+d*math.cos(a))
    return dict(road_y=road_y,road_point=road_point)

# sklep.py and luk.py keep the stations they were written in; zachod_uklad.py moves what they build.
stop_namespace.update(curve(115))
def south_widening(x):
    # Between the terraces and the shop the asphalt widens southwards into the bay by the bus stop.
    return np.interp(-x,[70,79,85,91,95,99,102,105,109,113],[0,.6,1.2,1.6,2.1,3,3.8,4.5,2.6,0])
for ob in list(scene.objects):
    if ob.type=="CAMERA":
        ob.data.clip_end=450
    if ob.type=="CURVE":
        for spline in ob.data.splines:
            for pt in spline.points:
                pt.co.y+=float(bend(pt.co.x,pt.co.y))
    if ob.type!="MESH" or ob.location.length>.001: continue
    mesh=ob.data
    if ob.name in {"Sidewalk","Chodnik przy polu","Road","Shoulder","Curb","Lawn","LawnFarSide"}:
        bm=bmesh.new()
        bm.from_mesh(mesh)
        edges=[e for e in bm.edges if abs(e.verts[1].co.x-e.verts[0].co.x)>55]
        bmesh.ops.subdivide_edges(bm,edges=edges,cuts=639,use_grid_fill=True)
        bm.to_mesh(mesh)
        bm.free()
    co=np.empty(len(mesh.vertices)*3,dtype=np.float32)
    mesh.vertices.foreach_get("co",co)
    if ob.name in {"Road","Shoulder","LawnFarSide"}:
        edge_y=(np.abs(co[1::3]-ROAD_Y0)<.01)|(np.abs(co[1::3]-ROAD_Y0+.8)<.01)
        co[1::3][edge_y]-=south_widening(co[::3][edge_y])
    if np.any(np.abs(co[::3])>72):
        co[1::3]+=bend(co[::3],co[1::3])
        mesh.vertices.foreach_set("co",co)
        mesh.update()
before_west=set(scene.objects)
shop_script=os.path.join(os.path.dirname(detail_script),"sklep.py")
with open(shop_script,encoding="utf-8-sig") as source:
    exec(compile(source.read(),shop_script,"exec"),stop_namespace)
shop_objects=set(scene.objects)-before_west
curve_script=os.path.join(os.path.dirname(detail_script),"luk.py")
with open(curve_script,encoding="utf-8-sig") as source:
    exec(compile(source.read(),curve_script,"exec"),stop_namespace)
    cam_shop=stop_namespace["cam_shop"]
stop_namespace.update(curve(CURVE),place=route_namespace["place"],drop=route_namespace["drop"],move=route_namespace["move"],
    turn=route_namespace["turn"],lobed=route_namespace["lobed"],bend=bend,south_widening=south_widening,shop_objects=shop_objects,
    curve_objects=set(scene.objects)-before_west-shop_objects)
layout_script=os.path.join(os.path.dirname(detail_script),"zachod_uklad.py")
with open(layout_script,encoding="utf8") as source:
    exec(compile(source.read(),layout_script,"exec"),stop_namespace)
for area in bpy.context.screen.areas:
    if area.type=="VIEW_3D":
        area.spaces.active.region_3d.view_perspective="CAMERA"
        area.spaces.active.overlay.show_overlays=False
        area.spaces.active.shading.color_type="MATERIAL"


# Thin, broken clouds in the daylight sky, generated in direction space.
coords=WN.new("ShaderNodeTexCoord")
cloud=WN.new("ShaderNodeTexNoise")
cloud.inputs["Scale"].default_value=5.1
cloud.inputs["Detail"].default_value=6
cloud.inputs["Roughness"].default_value=.6
WL.new(coords.outputs["Normal"],cloud.inputs["Vector"])
mask=WN.new("ShaderNodeValToRGB")
mask.color_ramp.elements[0].position=.495
mask.color_ramp.elements[1].position=.675
mask.color_ramp.elements[1].color=(.68,.68,.68,1)
WL.new(cloud.outputs["Fac"],mask.inputs[0])
cloud_mix=WN.new("ShaderNodeMixRGB")
cloud_mix.inputs[2].default_value=(12,13,14,1)
WL.new(mask.outputs[0],cloud_mix.inputs[0])
WL.new(sky.outputs["Color"],cloud_mix.inputs[1])
WL.new(cloud_mix.outputs[0],bg.inputs["Color"])
# Bring the shoulder surface smoothly down to the road edge.
for v in bpy.data.objects["Shoulder"].data.vertices:
    y=v.co.y+float(south_widening(v.co.x))
    if abs(y-ROAD_Y0)<.001 and v.co.z>-.1:
        v.co.z=-.039
    if abs(y-ROAD_Y0+.8)<.001 and v.co.z>-.1:
        v.co.z=0
for v in bpy.data.objects["Rutted verge"].data.vertices:
    if -15.25<v.co.y<-14.45:
        v.co.z=v.co.z-.039*(v.co.y+15.25)/.8

