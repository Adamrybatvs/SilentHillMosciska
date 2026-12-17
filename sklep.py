"""Zachodnie rozwidlenie. Współrzędne po wygięciu głównej drogi."""
west=coll('Mościska | sklep i rozjazd')
def pad(name,pts,mat,z=.018):
    bm=bmesh.new()
    prism(bm,pts,'z',-.08,z)
    detail(name,bm,mat)
def flat(name,a,b,y,t,h,m):
    stonework(name,[(a,b,y,t,0,h),(a-.15,b+.15,y-.16,t+.16,h,h+.127,1)],[m,edge])
def fence(name,a,b,y,metal=False):
    bm=bmesh.new()
    count=round((b-a)/.145)
    for j in range(count):
        x=a+(b-a)*j/count
        h=1.02+.155*cos(j*math.tau/16) if metal else .88+.025*sin(j)
        box(bm,x,x+(.027 if metal else .096),y,y+.046,.067,h)
        cylinder(bm,(x+.035,y+.021,h),(x+.035,y+.021,h+.076),.038,6,r1=.003)
        if j%16==0:box(bm,x-.041,x+.056,y-.026,y+.077,0,1.21)
    for h in [.18,.69]:box(bm,a,b,y+.03,y+.09,h,h+.048)
    detail(name,bm,edge if metal else wood)
def van(name,x,y,paint,angle=0):
    bm=bmesh.new()
    box(bm,x-2.37,x+.51,y-.94,y+.94,.32,2.18)
    box(bm,x+.5,x+2.42,y-.9,y+.9,.31,1.01)
    prism(bm,[(x+.48,.97),(x+1.94,.97),(x+.92,2.13),(x+.48,2.13)],'y',y-.88,y+.88,1)
    for d in (-1,1):
        # Side windows, sliding-door seams, sill and mirror on both flanks.
        for u,v in [(-2.16,-1.23),(-1.15,.22)]:
            box(bm,x+u,x+v,y+d*.945-.011,y+d*.945+.011,1.14,1.97,1)
        box(bm,x-2.28,x+2.25,y+d*.94-.022,y+d*.94+.022,.45,.52,2)
        for u in (-1.20,.31):
            box(bm,x+u,x+u+.023,y+d*.947-.009,y+d*.947+.009,.55,2.14,2)
            box(bm,x+u+.05,x+u+.24,y+d*.962-.022,y+d*.962+.022,1,1.054,2)
        beam(bm,(x+1.11,y+.87*d,1.15),(x+1.11,y+1.086*d,1.25),.037,2)
        box(bm,x+.98,x+1.17,y+d*1.11-.059,y+d*1.11+.059,1.21,1.43,2)
        for u in (-1.53,1.57):
            cylinder(bm,(x+u,y+.71*d,.36),(x+u,y+.992*d,.36),.36,20,2)
            cylinder(bm,(x+u,y+.99*d,.36),(x+u,y+1*d,.36),.171,14,3)
        beam(bm,(x+.92,y+.88*d,2.13),(x+1.94,y+.88*d,.97),.065)
        box(bm,x+2.41,x+2.46,y+.65*d-.179,y+.65*d+.179,.69,.88,4)
        box(bm,x-2.39,x-2.36,y+.8*d-.092,y+.8*d+.092,.52,1.11,5)
    box(bm,x+2.41,x+2.46,y-.46,y+.46,.43,.81,2)
    box(bm,x+.45,x+.98,y-.914,y+.914,2.055,2.174)
    if angle:
        pivot=Matrix.Translation((x,y,0))
        bmesh.ops.transform(bm,verts=bm.verts[:],matrix=pivot@Matrix.Rotation(angle,4,'Z')@pivot.inverted())
    detail(name,bm,[paint,M['glass'],M['tyre'],M['metal'],white,redframe],.035)

# Shelter opening, narrow V support and staggered white stones.
bm=bmesh.new()
for x in [-84.54,-83.97]:beam(bm,(-84.22,-20.47,.085),(x,-20.47,2.5),.041)
box(bm,-84.33,-80.41,-22.79,-22.75,1.96,2.04)
box(bm,-84.32,-80.25,-22.82,-22.25,.076,.49,1)
box(bm,-85.29,-79.24,-20.04,-19.79,2.42,2.83,2)
for i in range(78):
    x=-85.28+i*.077
    box(bm,x,x+.019,-19.8,-19.766,2.42,2.83,2)
detail('Wiata | cokół i wsporniki',bm,[edge,lime,brown])
pad('Dojazd obok przystanku',[(-91.4,-14.45),(-85,-14.45),(-84.92,-22),(-85.7,-30.9),(-89.65,-30.9),(-89.31,-22)],aggregate,.044)
stonework('Płyty na rynsztoku',[(x,x+.53,-15.08,-14.21,-.05,.052) for x in [-90.47,-88.06]],M['metal'])
bm=bmesh.new()
for x,y in [(-90.7,-16.71),(-89.9,-19.94)]:stones(bm,x,y,.095,.35,.206,.23)
detail('Kamienie przy posesji',bm,white)
flat('Blaszak za przystankiem',-85.2,-81.4,-32,-26.44,2.56,M['metal'])
flat('Komórka z desek',-89.5,-85.46,-34,-30.82,2.47,M['shed'])
for i,(a,b,m) in enumerate([(-99.47,-89.96,white),(-109,-99.47,M['render_khaki'])]):
    flat('Parterowy bliźniak',a,b,-33.95,-25.1,3.13,m)
    casements('Okna niskiego domu',[(a+2.2,.98,1.57,1.34,'lace'),(b-2.2,.98,1.57,1.34,'brown' if i else 'blind')],-25.1)
    stonework('Kominy i cokół',[(a+.6,a+1.37,-28,-27.38,3.23,4,0),(a,b,-25.08,-25.02,0,.2,1)],[M['render_light'],M['stone']])
fence('Drewniany płotek',-109,-92.79,-21.9)
plumbing('Spust',[(.057,[(-90.11,-24.99,3.24),(-90.11,-24.99,.11),(-90.11,-21.89,.048)])],brown)
for j in range(8):
    shrub('Ogródek za przystankiem',-96.9+j*.96 if j<4 else -100-j*.96,-21.84 if j<4 else -22.9,1.21 if j<4 else .61,(.155,.292,.034),1750,280+j,squash=1.2)
for x in [-104.7,-103.16]:pad('Wąski podjazd',[(x,-14.46),(x+.48,-14.46),(x-2.91,-21.98),(x-3.49,-21.98)],aggregate)
# Through access between the block and the long terrace.
pad('Wjazd do warsztatów',[(-116,-8.25),(-111.2,-5.4),(-110.56,6.6),(-118,12),(-119,23),(-100,23),(-100,10),(-105.1,6),(-105.15,-3.3),(-102.2,-6.8),(-98.4,-8.25)],gravel)
flat('Blok przy drodze',-122.46,-111.12,2.28,11.67,5.57,M['render_khaki'])
stonework('Cokół bloku',[(-122.48,-111.08,2.21,11.69,0,.55)],clay)
casements('Blok | okna',[(x,z,w,1.25,'lace') for z in [1.01,3.69] for x,w in [(-121,1.57),(-118.22,1.05),(-115.83,1.1),(-112.97,1.53)]],2.28,-1)
bm=bmesh.new()
for x,z in [(-120.08,1.74),(-117.2,1.65),(-116.49,4.22),(-111.69,2.93)]:dish(bm,x,2.28,z,.315,.38)
detail('Blok | anteny',bm,white)
plumbing('Rynny bloku',[(.059,[(x,2.1,5.64),(x,2.1,.07)]) for x in (-122.32,-111.23)],M['metal'])
# Vertical black steel roof-access ladder on west gable of the PRL block (Photo 2).
bm=bmesh.new()
for ly in (4.55,4.98):
    cylinder(bm,(-122.58,ly,.45),(-122.58,ly,6.28),.018,8,0)
    cylinder(bm,(-122.58,ly,6.28),(-122.42,ly,6.28),.018,8,0)
for j in range(18):
    rz=.65+j*.30
    cylinder(bm,(-122.58,4.55,rz),(-122.58,4.98,rz),.013,8,0)
    if j%5==0:
        for ly in (4.55,4.98):cylinder(bm,(-122.58,ly,rz),(-122.46,ly,rz),.014,6,0)
detail('Drabina dachowa bloku',bm,edge)
chainlink('Ogród bloku',(-123.6,-3.54),(-111.56,-3.54),1.08,2.17,kerb=False)
# Concrete fence posts along the block's wire-mesh fence, plus blue-grey barrel behind fence (Photos 1 & 2).
bm=bmesh.new()
for k in range(7):
    px=-123.6+k*2.0
    box(bm,px-.045,px+.045,-3.59,-3.49,0,1.22,0)
cylinder(bm,(-123.15,-2.15,0),(-123.15,-2.15,.82),.24,16,1)
cylinder(bm,(-123.15,-2.15,.26),(-123.15,-2.15,.54),.246,16,2)
detail('Słupki i beczka przy bloku',bm,[M['pole'],slate,blue])
thuja('Tuja przed blokiem',-121.3,-1.75,1.65,.52,2400,455)
shrub('Krzew bordowy bloku',-118.4,-1.55,.82,(.22,.055,.075),1500,456,squash=1.25)
for j in range(8):
    if j in (1,4):continue
    shrub('Krzewy bloku',-122.4+j*1.45,-2.05,.46+.16*sin(j),(.107,.21,.019),760,440+j,squash=1.45)
grass('Pod siatką',-123.5,-112,-3.49,-1,88,seed=759,hmul=2.2)
flat('Wejście od szczytu',-104.56,-102.97,1.68,6.1,2.71,worn)
casements('Drzwi balkonowe',[(3.9,3.34,1.46,1.85,'lace')],-103,-1,'x')
stonework('Zielony balkon',[(-104.61,-103,1.72,6.07,2.81,3.64),(-104.69,-103,1.61,6.15,2.71,2.86,1)],[M['post_green'],M['concrete']])
flat('Stare garaże',-122,-111,20.39,26,2.9,worn)
flat('Czerwona hala',-116,-106,28,37,4.74,clay)
bm=bmesh.new()
for x in [-120,-116.8,-113.6]:
    box(bm,x-1.31,x+1.31,20.29,20.42,0,2.46,0)
    for j in range(24):
        u=x-1.25+j*.104
        box(bm,u,u+.099,20.24,20.29,.032,2.37,1)
    for d in (-1,1):
        for z in (.45,1.84):
            u=x+d*.93
            box(bm,u-.32,u+.32,20.211,20.24,z,z+.056,0)
        box(bm,x+d*.058-.019,x+d*.058+.019,20.16,20.24,.92,1.14,0)
    box(bm,x-1.41,x+1.41,20.21,20.43,2.46,2.59,2)
for j in range(4):
    x=-114.44+j*2.15
    box(bm,x-.85,x+.85,27.92,28.01,2.68,3.8,0)
    for k in range(3):
        u=x-.79+.536*k
        box(bm,u,u+.49,27.90,27.92,2.74,3.74,3)
detail('Wrota warsztatów i okna hali',bm,[edge,wood,M['concrete'],M['glass']])
gable_body('Stodoła obok wjazdu',-102,-95,12,22,3,5.48,worn,axis='y')
gable_roof('Pokrycie stodoły',-102,-95,12,22,3,5.48,M['metal'],axis='y')
estate('Biały samochód dostawczy',-109.12,15.8,-103,white)
bm=bmesh.new()
stones(bm,-100.36,-4.88,.18,.79,.43,.51)
for x,y in [(-103,-6.1),(-101,-5.5),(-99,-5.65)]:
    for j in range(67):
        cylinder(bm,(x,y,0),(x+pr.uniform(-.32,.32),y+pr.uniform(-.28,.28),pr.uniform(.18,.44)),.019,4,1,r1=.001)
detail('Głaz i kępy',bm,[M['stone'],M['grass']])

# ------------------------------------------------------------------ Twin duplex & yard (Photos 1, 2, 3)
red_tile=noisy('Blachodachówka czerwona',(.36,.072,.044),(.56,.132,.082),9,rough=.52,bump=.22)
beige_warm=noisy('Tynk kremowy bliźniaka',(.66,.52,.31),(.84,.69,.44),7,rough=.84,bump=.20)
dx0,dxm,dx1=-142.2,-135.4,-128.6     # Two 6.8 m halves -> 6.14 m yard gap to PRL block at -122.46!
dy0,dy1=6.8,14.4                     # Front wall y=6.8, back wall y=14.4, ridge y=10.6
fy_dup=3.85                          # Front fence line y=3.85
eave_d,peak_d=3.04,6.93
slope_d=(peak_d-eave_d)/((dy1-dy0)/2)

gable_body('Bliźniak | część szara',dx0,dxm,dy0,dy1,eave_d,peak_d,M['render_grey'])
gable_roof('Dach | część czerwona',dx0,dxm,dy0,dy1,eave_d,peak_d,red_tile,ov=.26,gov_lo=.24,gov_hi=0)
gable_body('Bliźniak | część kremowa',dxm,dx1,dy0,dy1,eave_d,peak_d,beige_warm)
gable_roof('Dach | część grafitowa',dxm,dx1,dy0,dy1,eave_d,peak_d,tile,ov=.26,gov_lo=0,gov_hi=.24)
# Front windows: TWO white windows on grey half (Photo 3), TWO brown windows on beige half (Photos 2 & 3).
casements('Okna | część szara',[(dx0+1.8,.90,1.46,1.32,'lace'),(dx0+5.0,.90,1.46,1.32,'lace')],dy0,-1)
casements('Okna | część kremowa',[(dxm+1.75,.88,1.48,1.32,'brown'),(dxm+5.05,.88,1.48,1.32,'brown')],dy0,-1)
# Gable attic windows (west on grey half, narrow vertical east on beige half).
casements('Okienko szczytowe zach',[(10.6,4.25,.88,1.12,'lace')],dx0,-1,'x')
casements('Okienko szczytowe wsch',[(10.6,4.10,.46,1.10,'')],dx1,1,'x')
# Chimneys on both halves + small electrical/number box on beige front wall.
stonework('Kominy bliźniaka',[
    (dx0+3.2,dx0+3.85,10.2,10.8,6.1,7.38,0),(dxm+2.8,dxm+3.45,10.2,10.8,6.1,7.38,0),
    (dx1-.72,dx1-.44,dy0-.09,dy0,1.94,2.14,1),(dx1-.66,dx1-.50,dy0-.10,dy0-.08,1.98,2.10,0)],
    [edge,white])
# Corrugated roof ribs, ridge tiles on both halves, dark gutter and east corner downpipe.
bm=bmesh.new()
for k in range(21):
    rx=dx0-.24+k*.33
    cylinder(bm,(rx,10.6,peak_d+.10),(rx+.34,10.6,peak_d+.10),.105,10,0)
for k in range(21):
    rx=dxm+k*.335
    cylinder(bm,(rx,10.6,peak_d+.10),(rx+.34,10.6,peak_d+.10),.105,10,1)
for k in range(27):
    rx=dx0-.18+k*.255
    beam(bm,(rx,dy0-.22,eave_d-.22*slope_d+.05),(rx,10.6,peak_d+.04),.017,0)
for k in range(27):
    rx=dxm+.10+k*.255
    beam(bm,(rx,dy0-.22,eave_d-.22*slope_d+.05),(rx,10.6,peak_d+.04),.017,1)
# Front eaves gutter & east corner downpipe on beige half.
cylinder(bm,(dxm-.04,dy0-.28,eave_d-.24),(dx1+.26,dy0-.28,eave_d-.24),.075,10,2)
dp_pts=[(dx1-.12,dy0-.28,eave_d-.24),(dx1-.12,dy0-.28,eave_d-.44),(dx1-.12,dy0-.07,eave_d-.64),(dx1-.12,dy0-.07,.16),(dx1-.12,dy0-.24,.06)]
for a,b in zip(dp_pts,dp_pts[1:]):cylinder(bm,a,b,.052,10,2)
detail('Kalenice, fale dachu i rynna bliźniaka',bm,[red_tile,tile,edge])

# Inverted U-shaped photovoltaic array (top row of 8 panels + 2 side columns of 2) & 3 skylights (Photos 2 & 3).
solar=simple('Ogniwa',(.014,.024,.044),.22,.34)
bm=bmesh.new()
def dpanel(x,y,w,h,mi):
    def z(t):return eave_d+slope_d*(t-dy0)
    for inset,lift,k in [(0,.105,0),(.028,.122,mi)]:
        lo,hi=y+inset,y+h-inset
        prism(bm,[(lo,z(lo)+.03),(hi,z(hi)+.03),(hi,z(hi)+lift),(lo,z(lo)+lift)],'x',x+inset,x+w-inset,k)
pw=(dx1-dxm-.26)/8
for j in range(8):
    for k in range(3):
        if k==2 or j in (0,7):
            dpanel(dxm+.13+j*pw,dy0+.08+k*1.22,pw-.025,1.20,1)
for sx in [dx0+4.6,dxm+2.05,dxm+4.15]:
    dpanel(sx,dy0+1.42,.74,.92,2)
detail('Fotowoltaika i świetliki',bm,[M['metal'],solar,smoke])

# Window flowerboxes with yellow/orange/red blooms on beige half & draped string lights under eaves (Photos 2 & 3).
bm=bmesh.new()
for wx in [dxm+1.75,dxm+5.05]:
    box(bm,wx-.68,wx+.68,dy0-.24,dy0-.04,.74,.90,0)
    for j in range(26):
        fx=wx-.62+j*.049
        stones(bm,fx,dy0-.14+pr.uniform(-.06,.06),pr.uniform(.90,1.02),.055,.055,.065,pr.choice([1,1,2,3,4]))
detail('Skrzynki kwiatowe bliźniaka',bm,[wood,M['post_green'],flower_colors[1],flower_colors[0],white])
for j in range(6):
    gx=dxm+.12+j*((dx1-dxm-.24)/6)
    wire('Girlanda bliźniaka %d'%j,sag((gx,dy0-.18,2.92),(gx+(dx1-dxm-.24)/6,dy0-.18,2.92),.14,8))

# Green wire-mesh fence on the left of the grey half + west side return.
chainlink('Siatka czerwonego domu',(dx0-.4,fy_dup),(dxm-2.4,fy_dup),1.06,2.1,mesh_mat=M['chainlink_green'],kerb=False)
chainlink('Siatka boczna czerwonego',(dx0-.4,fy_dup),(dx0-.4,dy1+1.0),1.06,2.1,mesh_mat=M['chainlink_green'],kerb=False)

# Black arched wrought-iron fence (4 bays with dark horizontal lower boards), arched wicket gate & double driveway gate (Photos 1, 2, 3).
bm=bmesh.new()
def arch_bay(x0,x1,y,z_low,z_base,z_arch,n_bars=15,solid_bot=True):
    # Posts at ends
    for px in (x0,x1):
        box(bm,px-.032,px+.032,y-.032,y+.032,0,z_base+.18,0)
        box(bm,px-.042,px+.042,y-.042,y+.042,z_base+.18,z_base+.22,0)
    # Dark horizontal lower privacy slats
    if solid_bot:
        for k in range(3):
            zh=z_low+k*.125
            box(bm,x0+.03,x1-.03,y-.024,y+.024,zh,zh+.112,1)
    # Horizontal top/bottom rails
    box(bm,x0,x1,y-.018,y+.018,z_low,z_low+.028,0)
    box(bm,x0,x1,y-.018,y+.018,z_base-.03,z_base,0)
    # Vertical wrought-iron pickets + convex arch top bar
    prev=None
    for k in range(n_bars+1):
        t=k/n_bars
        px=x0+(x1-x0)*t
        zt=z_base+z_arch*sin(pi*t)
        if 0<k<n_bars:
            box(bm,px-.01,px+.01,y-.01,y+.01,z_low,zt,0)
            cylinder(bm,(px,y,zt),(px,y,zt+.065),.016,6,0,r1=.002)
        pt=(px,y,zt)
        if prev:beam(bm,prev,pt,.022,0)
        prev=pt
# 4 front arched fence bays spanning from grey house's right window across entire beige house (Photo 3).
bay_x0=dxm-2.4
bay_w=(dx1-bay_x0)/4
for b in range(4):
    arch_bay(bay_x0+b*bay_w,bay_x0+(b+1)*bay_w,fy_dup,.06,.78,.28,15,True)
# Arched pedestrian wicket gate right of beige house (Photo 2 & 3).
arch_bay(dx1,dx1+1.05,fy_dup,.08,.96,.24,8,False)
# Wide double-leaf arched driveway gate (Photo 1 & 2).
gx0,gxm,gx1=dx1+1.05,dx1+2.80,dx1+4.55
arch_bay(gx0,gxm,fy_dup,.08,.86,.24,12,True)
arch_bay(gxm,gx1,fy_dup,.08,.86,.24,12,True)
detail('Kute przęsła, furtka i brama bliźniaka',bm,[edge,M['black_metal']],.002)

# Sampled campaign banner hanging on the left leaf of the driveway gate (Photos 1, 2, 3).
import numpy as np
gbanner_path=os.path.join(TEX_DIR,'gate_banner_vertices.npy')
if os.path.isfile(gbanner_path):
    gb_data=np.load(gbanner_path)
    gb_mat,N,L,bs=new_mat('Baner | brama bliźniaka')
    vc=N.new('ShaderNodeVertexColor')
    vc.layer_name='Col'
    L.new(vc.outputs['Color'],bs.inputs['Base Color'])
    setin(bs,'Roughness',.75)
    bm=bmesh.new()
    cl=bm.loops.layers.color.new('Col')
    rows=[]; colors={}
    bx0,bx1=gx0+.22,gxm-.18
    bz_top,bz_bot=1.02,.52
    for j,line in enumerate(gb_data):
        row=[]
        v=j/(len(gb_data)-1)
        for k,color in enumerate(line):
            u=k/(len(line)-1)
            bx=bx0+(bx1-bx0)*u
            bz=bz_top+(bz_bot-bz_top)*v
            p=bm.verts.new((bx,fy_dup-.032-.004*sin(pi*u)*sin(pi*v),bz))
            colors[p]=(*np.clip(color*1.15,0,1),1)
            row.append(p)
            if j and k:
                # Normal facing -y (toward the road)
                f=bm.faces.new([rows[-1][k-1],rows[-1][k],row[k],row[k-1]])
                for lp in f.loops:lp[cl]=colors[lp.vert]
        rows.append(row)
    make_obj('Baner na bramie bliźniaka',bm,gb_mat,c=west,recalc=False,uv=False)

# Front garden ornaments inside the black arched fence: two white swans, central white statue & flowers (Photos 2 & 3).
bm=bmesh.new()
for swx in [dxm+1.95,dxm+5.35]:
    swy=fy_dup+.52
    stones(bm,swx,swy,.34,.32,.21,.20,0)                    # swan body
    cylinder(bm,(swx-.13,swy,.45),(swx-.20,swy,.82),.062,10,0,r1=.045)  # curved neck
    stones(bm,swx-.18,swy,.85,.09,.065,.065,0)              # head
    cylinder(bm,(swx-.12,swy,.84),(swx-.01,swy,.81),.032,8,1,r1=.006)   # orange beak
    for k in range(5):
        stones(bm,swx+pr.uniform(-.11,.11),swy+pr.uniform(-.07,.07),.54,.05,.05,.05,2)
# Central tall white garden statue/birdbath (Photo 2 & 3).
stx,sty=dxm+3.65,fy_dup+.95
cylinder(bm,(stx,sty,0),(stx,sty,.42),.19,12,0,r1=.13)
cylinder(bm,(stx,sty,.42),(stx,sty,1.22),.11,12,0,r1=.085)
stones(bm,stx,sty,1.35,.12,.11,.14,0)
detail('Białe łabędzie i figurka w ogródku',bm,[white,flower_colors[1],flower_colors[1]])

# Front garden shrubs, flowers, corner apple/chestnut tree, clipped privet hedge along driveway & backyard weeping birch!
for j in range(5):
    shrub('Ogródek szarego domu %d'%j,dx0+.7+j*.92,fy_dup+.82,.44+.12*sin(j),(.12,.25,.032),900,610+j,flower=((.92,.88,.72),.22) if j%2 else None)
tree('Jabłoń przy bliźniaku',dx0+.6,fy_dup+1.25,2.75,1.88,741)
for j in range(5):
    shrub('Ogródek kremowego domu %d'%j,dxm+.8+j*1.28,fy_dup+1.45,.46+.10*sin(j),(.11,.23,.028),900,630+j,flower=((.95,.72,.08),.22) if j%2 else None)
# Tall clipped bright-green privet hedge running back along the right side of the driveway (Photos 2 & 3).
for j in range(11):
    shrub('Żywopłot przy bramie %d'%j,gx1+.35,fy_dup+.65+j*1.02,1.15+pr.uniform(-.08,.08),(.14,.32,.038),1300,660+j,squash=.88)
# Huge weeping birch towering in the gap behind the driveway gate + backyard shed & conifer + yard fruit trees (Photos 1 & 2).
birch_tree('Brzoza za bramą bliźniaka',gx0+1.5,16.8,13.2)
thuja('Świerk za bliźniakiem',dx1-1.5,19.8,7.4,1.65,3800,688)
flat('Szopka za bliźniakiem',dx1-2.8,dx1+1.2,17.2,20.4,2.25,M['shed'])
for i,(tx,ty,th,tr) in enumerate([(gx1+.6,5.8,3.6,1.45),(gx1+.4,9.8,4.0,1.65)]):
    tree('Drzewko przy bloku %d'%i,tx,ty,th,tr,690+i)

# Diagonal two-track gravel driveway stopping cleanly at the curving asphalt road edge (Photos 1, 2, 3).
for side in (-1,1):
    off=side*.82
    pad('Tory do bramy bliźniaka %d'%(side+1),[
        (-134.8+off,road_y(134.8-off,3.11)),(-134.05+off,road_y(134.05-off,3.11)),
        (gxm+.35+off,fy_dup+.2),(gxm-.40+off,fy_dup+.2)],aggregate,.020)
pad('Podjazd za bramą bliźniaka',[(gx0-.1,fy_dup+.1),(gx1+.1,fy_dup+.1),(gx1-.2,16.5),(gx0+.2,16.5)],aggregate,.018)

# Blue/white marker post on the verge in front of the red-roof garden.
stonework('Słupek przy bliźniaku',[
    (dx0+2.1,dx0+2.21,2.65,2.75,0,.64,0),(dx0+2.09,dx0+2.22,2.64,2.76,.46,.62,1)],
    [blue,white])
# Red fire hydrant on concrete pad & marker post in front of the PRL block (Photo 1) + green hydrant on grass triangle.
bm=bmesh.new()
for x,y,m in [(-119.2,-5.6,0),(-115,-19,1)]:
    cylinder(bm,(x,y,0),(x,y,.93),.074,12,m)
    cylinder(bm,(x-.156,y,.799),(x+.156,y,.799),.061,10,m)
    cylinder(bm,(x,y,.91),(x,y,1.03),.108,12,m,r1=.031)
box(bm,-119.55,-118.85,-5.92,-5.28,0,.045,3)               # concrete base pad under red hydrant
box(bm,-120.25,-120.13,-5.32,-5.22,0,.62,2)                 # marker post left of hydrant
box(bm,-120.26,-120.12,-5.33,-5.21,.44,.61,0)
box(bm,-120.26,-120.12,-5.33,-5.21,.10,.30,4)
detail('Hydranty',bm,[M['flag_red'],M['post_green'],slate,M['concrete'],blue])
# The dirt fork encloses a grass triangle in front of the shop and narrows smoothly southward (Photo 4).
pad('Rozwidlenie',[
    (-105.4,-14.45),(-108.8,-21),(-109.2,-29),(-106.4,-40),(-106.2,-58),(-104.2,-85),
    (-109.6,-85),(-111.0,-58),(-111.2,-41),(-114.74,-32.8),(-122,-31.6),(-158,-31.6),
    (-158,-26.54),(-121,-26.54),(-114.4,-23),(-113.46,-18.48),(-117.4,-14.45)],dust,.026)

# ------------------------------------------------------------------ Opposite side of road: south dirt lane (Photo 4)
# Repaint Auto za przystankiem to silver sedan & park silver sedan on the grass verge past the flat-roofed house (Photo 4).
car_opp=bpy.data.objects.get('Auto za przystankiem')
if car_opp and car_opp.data and car_opp.data.materials:
    car_opp.data.materials[0]=silver
estate('Srebrny sedan przy płocie',-104.8,-36.8,195,silver)
# Weathered horizontal wooden plank fence along the left edge of the south dirt lane (Photo 4).
bm=bmesh.new()
for k in range(8):
    py=-39.2-k*2.05
    px=-106.0+.12*k
    box(bm,px-.055,px+.055,py-.055,py+.055,0,1.26,0)
for zh in (.28,.56,.84,1.12):
    prism(bm,[(-106.08,-39.2),(-105.98,-39.2),(-105.14,-53.6),(-105.24,-53.6)],'z',zh,zh+.135,1)
detail('Płot z poziomych desek przy drodze polnej',bm,[wood,M['shed']],.004)
# Dark weathered wooden/tin barn shed behind the plank fence & bushes (Photo 4 center-left).
gable_body('Ciemna szopa przy polnej drodze',-103.8,-98.8,-51.2,-46.0,2.8,4.15,wood,axis='y')
gable_roof('Dach ciemnej szopy',-103.8,-98.8,-51.2,-46.0,2.8,4.15,tin,ov=.22,gov=.15,axis='y')
# Tall dark spruces/evergreens behind the flat-roofed house on the left + lush bushes & overhanging roadside trees (Photo 4).
for i,(tx,ty,th,tr) in enumerate([(-100.8,-39.5,8.4,2.1),(-97.2,-42.5,9.2,2.2),(-103.6,-42.2,5.6,1.5)]):
    thuja('Świerki za domem %d'%i,tx,ty,th,tr,3200,785+i)
for j in range(6):
    shrub('Zarośla przy polnej drodze %d'%j,-104.8+pr.uniform(-.5,.5),-39.5-j*2.3,1.40+pr.uniform(-.2,.3),(.11,.24,.032),1250,795+j,squash=1.25)
for i,(tx,ty,th,tr) in enumerate([
    (-103.2,-55.5,7.2,3.8),(-102.0,-64.0,8.6,4.6),(-103.0,-74.0,7.8,4.2),
    (-112.5,-63.0,7.8,4.2),(-112.2,-72.0,7.4,4.0)]):
    tree('Drzewa przy polnej drodze %d'%i,tx,ty,th,tr,860+i)
# Grass verge tufts along both edges of the south dirt lane + small yellow box at the silicate wall base (Photo 4).
grass('Pobocze drogi polnej L',-107.0,-105.0,-48.0,-22.0,45,seed=871,hmul=1.8)
grass('Pobocze drogi polnej P',-113.5,-111.0,-68.0,-36.0,45,seed=872,hmul=1.8)
stonework('Żółta skrzynka przy murze',[(-113.45,-113.05,-52.8,-52.3,0,.72)],simple('Skrzynka żółta',(.92,.68,.06),.4))

# ------------------------------------------------------------------ Shop nr 22 (detailed)
# The approach centreline crosses the midpoint of the shop facade.
axis_y=(ROAD_Y0+ROAD_Y1)/2
shop_before=set(scene.objects)
shop_plaster=noisy('Tynk sklepu',(.64,.58,.38),(.88,.81,.56),9,rough=.88,bump=.28)
shop_front=noisy('Front sklepu',(.72,.70,.60),(.92,.90,.82),7,rough=.86,bump=.24)
plinth_green=noisy('Cokół sklepu',(.075,.12,.072),(.145,.205,.125),5,rough=.84,bump=.22)
terracotta=noisy('Rama ceglana',(.40,.145,.105),(.58,.23,.175),5,rough=.52)
gas_box_mat=noisy('Skrzynka gazowa',(.58,.46,.21),(.76,.63,.33),6,rough=.56)
gas_yellow=simple('Rura gazowa',(.92,.66,.04),.36,.22)
orange=simple('Szyld pomarańczowy',(.84,.155,.032),.45)
rust_mast=noisy('Stojak dachowy',(.14,.065,.032),(.27,.135,.07),8,rough=.72)

sx0,sx1=-144.86,-135.26     # 9.6 m deep (front at -135.26 -> world -146.26)
sy0,sy1=-25.1,-14.5         # 10.6 m wide (right wall at -14.5 -> world -6.05)
def z_shop_roof(x):
    return 3.12+(3.58-3.12)*(x-sx0)/(sx1-sx0)

# Main shop shell with authentic backward-sloping flat roof and projecting dark fascia/overhang.
bm=bmesh.new()
prism(bm,[(sx0,0),(sx1,0),(sx1,z_shop_roof(sx1)),(sx0,z_shop_roof(sx0))],'y',sy0,sy1,0)
# Slightly brighter white stucco finish on the front wall plane.
box(bm,sx1-.015,sx1+.004,sy0,sy1,.44,z_shop_roof(sx1)-.01,1)
# Sloped roof deck with authentic back eaves overhang & metal flashing.
rx0,rx1=sx0-.38,sx1+.13
prism(bm,[(rx0,z_shop_roof(rx0)-.02),(rx1,z_shop_roof(rx1)-.02),(rx1,z_shop_roof(rx1)+.12),(rx0,z_shop_roof(rx0)+.12)],'y',sy0-.14,sy1+.16,2)
# Continuous dark grey-green plinth wrapping front, right side, back, and left walls.
box(bm,sx0-.03,sx1+.025,sy1-.02,sy1+.035,0,.44,3)
box(bm,sx0-.03,sx1+.025,sy0-.035,sy0+.02,0,.44,3)
box(bm,sx0-.035,sx0+.02,sy0-.03,sy1+.03,0,.44,3)
box(bm,sx1-.02,sx1+.03,sy0-.03,-17.38,0,.44,3)
box(bm,sx1-.02,sx1+.03,-15.56,sy1+.035,0,.44,3)
detail('Sklep',bm,[shop_plaster,shop_front,edge,plinth_green],.006)

# Left lower wing (Zaplecze) with matching plinth, roof edge and white sign board on front.
bm=bmesh.new()
box(bm,-145.6,-136.84,-28.0,-25.0,0,2.92,0)
box(bm,-145.75,-136.70,-28.14,-24.92,2.92,3.04,1)
box(bm,-145.63,-136.81,-28.03,-25.0,0,.40,2)
box(bm,-136.84,-136.78,-27.45,-25.48,1.72,2.54,3)
box(bm,-136.86,-136.82,-27.50,-25.43,1.68,2.58,1)
detail('Zaplecze',bm,[shop_front,edge,plinth_green,white],.005)

# Concrete perimeter opaska along the right (+y) wall with expansion joints.
bm=bmesh.new()
box(bm,sx0-.28,sx1+.08,sy1,sy1+.72,-.04,.09,0)
for j in range(8):
    jx=sx0+j*1.22
    box(bm,jx-.01,jx+.01,sy1+.01,sy1+.71,.086,.094,1)
detail('Opaska przy sklepie',bm,[M['concrete'],edge],.005)

# Front facade: orange sign, thick white corner lightbox, canopy, door, windows, notice board.
bm=bmesh.new()
# Thick projecting WHITE rectangular corner lightbox above entrance (Photos 1 & 4).
box(bm,sx1-.02,sx1+.36,-16.22,-14.48,2.78,3.55,2)
# Thin perimeter grey rim on the white lightbox (does not cover the white face!).
box(bm,sx1+.34,sx1+.375,-16.23,-14.47,3.53,3.56,5)
box(bm,sx1+.34,sx1+.375,-16.23,-14.47,2.77,2.80,5)
box(bm,sx1+.34,sx1+.375,-16.23,-16.20,2.77,3.56,5)
box(bm,sx1+.34,sx1+.375,-14.50,-14.47,2.77,3.56,5)
# Orange fascia sign & small weathered left emblem.
box(bm,sx1-.02,sx1+.24,-23.86,-16.22,2.85,3.47,3)
box(bm,sx1-.02,sx1+.14,-24.92,-24.02,2.89,3.42,6)
# Concrete entrance canopy with dark drip trim and underside lamp.
box(bm,sx1,sx1+.94,-17.66,-15.30,2.67,2.80,4)
box(bm,sx1-.01,sx1+.96,-17.68,-15.28,2.78,2.83,5)
cylinder(bm,(sx1+.42,-16.48,2.67),(sx1+.42,-16.48,2.58),.09,12,2)
# Concrete entrance step/landing.
box(bm,sx1-.02,sx1+3.95,-17.68,-15.27,0,.11,4)
# Recessed dark-brown entrance door with clean non-overlapping upper glass pane, frame & handle.
box(bm,sx1-.02,sx1+.09,-17.40,-17.24,.10,2.67,0)            # outer left jamb
box(bm,sx1-.02,sx1+.09,-15.70,-15.54,.10,2.67,0)            # outer right jamb
box(bm,sx1-.02,sx1+.09,-17.40,-15.54,2.54,2.67,0)           # outer top header
box(bm,sx1-.02,sx1+.07,-17.24,-15.70,.11,1.18,0)            # lower wooden door leaf
box(bm,sx1+.06,sx1+.085,-17.14,-15.80,.26,1.04,5)           # subtle lower panel inset trim
box(bm,sx1-.02,sx1+.08,-17.24,-15.70,1.18,1.28,0)           # horizontal mid rail
box(bm,sx1-.02,sx1+.08,-17.24,-17.08,1.28,2.54,0)           # left glass stile
box(bm,sx1-.02,sx1+.08,-15.86,-15.70,1.28,2.54,0)           # right glass stile
box(bm,sx1-.02,sx1+.08,-17.24,-15.70,2.44,2.54,0)           # top glass rail
box(bm,sx1+.02,sx1+.055,-17.08,-15.86,1.28,2.44,1)          # clear dark upper door glass
box(bm,sx1+.056,sx1+.064,-16.82,-16.40,1.52,1.84,2)         # white hours sheet on glass
box(bm,sx1+.07,sx1+.13,-17.16,-17.10,.94,1.34,7)            # metal pull handle
# Tall white plastered brick chimney further back on the roof (Photos 1 & 2).
box(bm,-141.75,-140.75,-17.6,-16.75,3.20,4.92,2)
box(bm,-141.84,-140.66,-17.69,-16.66,4.92,5.02,5)
detail('Wejście sklepu',bm,[wood,smoke,white,orange,M['concrete'],edge,M['render_beige'],M['metal']],.004)

# Front shop windows with clean terracotta perimeter frames (NO z-fighting!) + notice cabinet.
bm=bmesh.new()
# Large main shop window (y: -20.88 to -17.98, z: 0.92 to 2.74)
box(bm,sx1-.02,sx1+.13,-20.94,-17.92,.82,.92,0)             # terracotta sill
box(bm,sx1-.02,sx1+.09,-20.88,-20.76,.92,2.74,0)            # left outer frame
box(bm,sx1-.02,sx1+.09,-18.10,-17.98,.92,2.74,0)            # right outer frame
box(bm,sx1-.02,sx1+.09,-20.88,-17.98,.92,1.03,0)            # bottom outer frame
box(bm,sx1-.02,sx1+.09,-20.88,-17.98,2.63,2.74,0)           # top outer frame
box(bm,sx1+.03,sx1+.09,-19.50,-19.38,1.03,2.63,0)           # vertical mullion
box(bm,sx1+.03,sx1+.09,-20.76,-18.10,2.18,2.27,0)           # upper transom bar
box(bm,sx1+.02,sx1+.052,-20.76,-18.10,1.03,2.63,1)          # reflective dark window glass
box(bm,sx1+.054,sx1+.062,-20.72,-18.14,2.29,2.61,2)         # subtle interior top curtain/header
# Small horizontal upper-left window (y: -24.08 to -22.38, z: 2.13 to 2.68)
box(bm,sx1-.02,sx1+.11,-24.12,-22.34,2.06,2.13,0)           # sill
box(bm,sx1-.02,sx1+.08,-24.08,-23.98,2.13,2.68,0)           # left frame
box(bm,sx1-.02,sx1+.08,-22.48,-22.38,2.13,2.68,0)           # right frame
box(bm,sx1-.02,sx1+.08,-24.08,-22.38,2.13,2.21,0)           # bottom frame
box(bm,sx1-.02,sx1+.08,-24.08,-22.38,2.60,2.68,0)           # top frame
box(bm,sx1+.03,sx1+.08,-23.28,-23.18,2.21,2.60,0)           # center mullion
box(bm,sx1+.02,sx1+.050,-23.98,-22.48,2.21,2.60,1)          # glass
# Wall-mounted wooden notice board (gablotka) between the windows (Photo 1).
box(bm,sx1,sx1+.16,-22.14,-22.05,1.14,2.08,3)               # left cabinet wall
box(bm,sx1,sx1+.16,-21.47,-21.38,1.14,2.08,3)               # right cabinet wall
box(bm,sx1,sx1+.16,-22.14,-21.38,1.14,1.22,3)               # bottom cabinet wall
box(bm,sx1,sx1+.16,-22.14,-21.38,2.00,2.08,3)               # top cabinet wall
box(bm,sx1,sx1+.09,-22.05,-21.47,1.22,2.00,4)               # dark felt backing
for py,pz in [(-21.97,1.62),(-21.70,1.65),(-21.95,1.32),(-21.66,1.34)]:
    box(bm,sx1+.09,sx1+.105,py,py+.21,pz,pz+.24,2)          # pinned white notices
detail('Witryna i gablotka',bm,[terracotta,smoke,white,wood,edge],.003)

# Shop fascia text & house number 22.
font=bpy.data.curves.new('Litery sklepu','FONT')
font.body='sklep spożywczo - przemysłowy'
font.align_x='CENTER'
font.size=.385
font.extrude=.012
label=bpy.data.objects.new('Napis na sklepie',font)
west.objects.link(label)
font.materials.append(white)
label.location=(sx1+.26,-20.04,3.03)
label.rotation_euler=(pi/2,0,pi/2)
bpy.context.view_layer.objects.active=label
bpy.ops.object.select_all(action='DESELECT')
label.select_set(True)
bpy.ops.object.convert(target='MESH')

number=bpy.data.curves.new('Numer 22','FONT')
number.body='22'
number.size=.26
number.extrude=.008
number.materials.clear()
number.materials.append(edge)
num=bpy.data.objects.new('Numer sklepu',number)
west.objects.link(num)
num.location=(sx1+.04,-14.92,2.34)
num.rotation_euler=label.rotation_euler

# Side wall (+y) sampled commercial banner (667 289 935 / Minikoparka, Photos 1 & 2).
import numpy as np
sbanner_path=os.path.join(TEX_DIR,'shop_banner_vertices.npy')
if os.path.isfile(sbanner_path):
    sb_data=np.load(sbanner_path)
    sb_mat,N,L,bs=new_mat('Baner | sklep 22')
    vc=N.new('ShaderNodeVertexColor')
    vc.layer_name='Col'
    L.new(vc.outputs['Color'],bs.inputs['Base Color'])
    setin(bs,'Roughness',.74)
    bm=bmesh.new()
    cl=bm.loops.layers.color.new('Col')
    rows=[]
    colors={}
    bx_left,bx_right=-135.72,-138.86
    bz_top,bz_bot=3.08,1.94
    for j,line in enumerate(sb_data):
        row=[]
        v=j/(len(sb_data)-1)
        for k,color in enumerate(line):
            u=k/(len(line)-1)
            bx=bx_left+(bx_right-bx_left)*u
            bz=bz_top+(bz_bot-bz_top)*v
            ripple=.005*sin(pi*u)*sin(pi*v)+.002*sin(18*u+7*v)
            p=bm.verts.new((bx,sy1+.024+ripple,bz))
            colors[p]=(*np.clip(color*1.08,0,1),1)
            row.append(p)
            if j and k:
                f=bm.faces.new([rows[-1][k-1],row[k-1],row[k],rows[-1][k]])
                for lp in f.loops:lp[cl]=colors[lp.vert]
        rows.append(row)
    banner=make_obj('Baner usługowy sklepu',bm,sb_mat,c=west,recalc=False,uv=False)
    # A smaller print is also visible head-on on the left wing at 02:28.
    copy=banner.copy()
    copy.name='Tablica na zapleczu sklepu'
    west.objects.link(copy)
    copy.matrix_world=(Matrix.Translation((-136.763,-27.42,2.52))
        @ Matrix.Rotation(-pi/2,4,'Z') @ Matrix.Diagonal((.61,1,.68,1))
        @ Matrix.Translation((-bx_left,-sy1-.024,-bz_top)))
    # Thin metal eyelets along banner top & bottom border.
    bm=bmesh.new()
    for u in [0.02,0.34,0.66,0.98]:
        for bz in [bz_top-.025,bz_bot+.025]:
            bx=bx_left+(bx_right-bx_left)*u
            cylinder(bm,(bx,sy1+.022,bz),(bx,sy1+.034,bz),.018,8,0)
    detail('Oczka baneru sklepu',bm,edge)

# Right side wall fixtures: AC unit + drain pipe, alarm siren, gas meter box + yellow gas pipe, 4 vents, exhaust pipe, roof mast.
bm=bmesh.new()
# Detailed AC outdoor unit (centered x=-139.85, z=2.42..3.00).
acx,acz=-139.85,2.71
box(bm,acx-.43,acx+.43,sy1,sy1+.36,acz-.29,acz+.29,0)       # main white chassis
box(bm,acx-.44,acx+.44,sy1-.01,sy1+.38,acz+.27,acz+.31,0)   # top lid
# Recessed dark circular fan opening & grille slats on left/center (facing +y).
cylinder(bm,(acx-.12,sy1+.355,acz),(acx-.12,sy1+.372,acz),.215,24,1)
cylinder(bm,(acx-.12,sy1+.365,acz),(acx-.12,sy1+.380,acz),.065,14,2)
for j in range(-6,7):
    hz=.031*j
    rr=math.sqrt(max(0,.212**2-hz*hz))
    box(bm,acx-.12-rr,acx-.12+rr,sy1+.372,sy1+.385,acz+hz-.005,acz+hz+.005,2)
for j in range(6):                                          # louver slots on right side of AC
    box(bm,acx+.18,acx+.37,sy1+.356,sy1+.368,acz-.18+j*.068,acz-.15+j*.068,1)
for bx in [acx-.30,acx+.30]:                                # L-brackets
    box(bm,bx-.025,bx+.025,sy1,sy1+.35,acz-.33,acz-.29,2)
    box(bm,bx-.025,bx+.025,sy1,sy1+.04,acz-.54,acz-.29,2)
# Vertical grey PVC condensate drain pipe running straight down to opaska + wall clips.
cylinder(bm,(acx+.02,sy1+.08,acz-.29),(acx+.02,sy1+.08,.09),.021,10,2)
for cz in [.6,1.35,2.05]:
    cylinder(bm,(acx+.02,sy1,cz),(acx+.02,sy1+.09,cz),.026,8,1)
# Curved refrigerant hose & conduit entering wall right of AC.
hose=[(acx-.43,sy1+.20,acz-.12),(acx-.52,sy1+.16,acz-.28),(acx-.66,sy1+.09,acz-.42),(acx-.92,sy1+.04,acz-.36),(acx-.96,sy1,acz-.36)]
for a,b in zip(hose,hose[1:]):
    cylinder(bm,a,b,.018,8,2)
# Red/white alarm siren box high to the right of AC.
box(bm,-141.30,-141.06,sy1,sy1+.11,2.76,2.98,0)
box(bm,-141.25,-141.11,sy1+.05,sy1+.13,2.70,2.80,3)
# Beige two-tier gas/electric meter cabinet sitting on opaska (Photos 1 & 2).
box(bm,-140.96,-140.32,sy1,sy1+.32,.09,.60,4)               # lower pedestal
box(bm,-140.98,-140.30,sy1,sy1+.35,.60,1.19,4)              # upper box
box(bm,-141.00,-140.28,sy1-.01,sy1+.37,1.18,1.23,4)         # sloped overhang cap
box(bm,-140.91,-140.37,sy1+.345,sy1+.36,.66,1.13,5)         # recessed door outline
box(bm,-140.89,-140.39,sy1+.355,sy1+.368,.68,1.11,4)        # inner door face
box(bm,-140.68,-140.60,sy1+.365,sy1+.385,.88,.95,1)         # lock escutcheon
# Yellow horizontal gas pipe from meter box along wall to the right (Photos 1 & 2).
cylinder(bm,(-140.96,sy1+.07,.54),(-143.18,sy1+.07,.54),.022,10,6)
cylinder(bm,(-143.18,sy1+.07,.54),(-143.18,sy1,.54),.022,10,6)
for cx in [-141.35,-142.0,-142.65,-143.12]:
    box(bm,cx-.015,cx+.015,sy1,sy1+.085,.50,.58,1)
# Four small square upper wall vents & projecting horizontal exhaust pipe.
for vx in [-143.25,-143.52,-143.79,-144.06]:
    box(bm,vx-.075,vx+.075,sy1,sy1+.035,2.58,2.73,2)
    box(bm,vx-.055,vx+.055,sy1+.03,sy1+.042,2.60,2.71,1)
cylinder(bm,(-143.22,sy1,2.28),(-143.22,sy1+.54,2.28),.046,14,2)
cylinder(bm,(-143.22,sy1+.51,2.28),(-143.22,sy1+.58,2.28),.062,14,1)
# Roof electrical mast with T-crossbar & porcelain insulators (Photos 1 & 2).
mx,my=-140.28,sy1-.28
cylinder(bm,(mx,my,3.22),(mx,my,6.12),.038,10,7)
cylinder(bm,(mx-.42,my,5.76),(mx+.42,my,5.76),.024,8,7)
for ix in [mx-.36,mx,mx+.36]:
    cylinder(bm,(ix,my,5.76),(ix,my,5.88),.036,8,0)
detail('Osprzęt ściany bocznej sklepu',bm,[M['pvc'],edge,M['metal'],M['flag_red'],gas_box_mat,M['render_khaki'],gas_yellow,rust_mast],.003)

for ob in set(scene.objects)-shop_before:
    ob.location+=Vector((-11,axis_y+19.8,0))

# Overhead power drop from A-frame pole to shop roof mast.
wire('Przyłącze sklepu',sag((-117,-21.5,8.83),(-151.28,-6.33,5.82),.42))

# Green grass strip right beside the shop's concrete opaska, flaring slightly at the back corner (Photos 1 & 2).
pad('Pas trawy przy sklepie',[(-158.6,-6.2),(-156.2,-5.33),(-146.1,-5.33),(-146.1,-4.45),(-155.8,-4.15),(-158.4,-3.1)],M['grass'],.022)
grass('Trawa przy opasce sklepu',-158.0,-146.3,-5.30,-3.85,115,seed=891,hmul=1.45)

# Expanded gravel parking apron + narrow side lane running behind the shop (Photos 1, 2, 4).
lip=[(-i/2,road_y(i/2,-3.14-.035*sin(i))) for i in range(250,300)]
pad('Plac przy łuku',[(-156.8,-17.5),(-147,-18),(-138,-17),(-134,-15.8)]
    +lip+[(-154,4.6),(-158.5,4.2),(-157.5,-3.6),(-156.5,-5.2)],aggregate,.016)
pad('Droga boczna za sklepem',[
    (-156.2,-3.8),(-157.8,6.0),(-161.6,4.5),(-160.8,-5.5),(-161.2,-18.5),(-162.5,-30.0),
    (-158.2,-30.0),(-157.2,-18.0)],dust,.019)

# Weathered old red-brick park/manor wall with pilasters & green park fence along the side lane (Photos 1 & 2).
old_brick=noisy('Stary mur ceglany',(.24,.075,.04),(.48,.22,.13),6.5,rough=.88,bump=.38)
peel_lime=noisy('Łuszczący tynk muru',(.56,.52,.42),(.82,.77,.66),5.0,rough=.9,bump=.32)
bm=bmesh.new()
wall_pts=[(-161.6,1.2),(-161.5,-5.2),(-161.8,-12.5),(-162.4,-20.5)]
for (ax,ay),(bx,by) in zip(wall_pts,wall_pts[1:]):
    seg_len=math.hypot(bx-ax,by-ay)
    dx,dy=(bx-ax)/seg_len,(by-ay)/seg_len
    nx,ny=-dy,dx
    # Wall body & coping
    for z0,z1,hw,mi in [(0,1.56,.19,0),(1.56,1.68,.23,1)]:
        pts=[(ax+nx*hw,ay+ny*hw),(bx+nx*hw,by+ny*hw),(bx-nx*hw,by-ny*hw),(ax-nx*hw,ay-ny*hw)]
        prism(bm,pts,'z',z0,z1,mi)
    # Peeling limewash patches on the lane-facing (+x) side
    for k in range(3):
        t0,t1=.12+k*.30,.34+k*.30
        px0,py0=ax+(bx-ax)*t0,ay+(by-ay)*t0
        px1,py1=ax+(bx-ax)*t1,ay+(by-ay)*t1
        pts=[(px0-nx*.19,py0-ny*.19),(px1-nx*.19,py1-ny*.19),(px1-nx*.21,py1-ny*.21),(px0-nx*.21,py0-ny*.21)]
        prism(bm,pts,'z',.18,1.42,1)
    # Brick pilasters every ~3.2 m
    n_p=max(2,round(seg_len/3.2))
    for k in range(n_p+1):
        t=k/n_p
        px,py=ax+(bx-ax)*t,ay+(by-ay)*t
        box(bm,px-.26,px+.26,py-.26,py+.26,0,1.72,0)
        box(bm,px-.30,px+.30,py-.30,py+.30,1.72,1.81,1)
detail('Mur parkowy za sklepem',bm,[old_brick,peel_lime],.008)
# Green/dark park mesh fence continuing north from the brick wall with two small white signs (Photo 2).
chainlink('Ogrodzenie parku za murem',(-161.6,1.2),(-161.2,9.2),1.55,2.4,mesh_mat=M['chainlink_green'],kerb=False)
stonework('Tabliczki na płocie parku',[
    (-161.52,-161.46,2.8,3.22,1.02,1.32,0),(-161.46,-161.40,4.6,5.02,1.02,1.32,0)],[white])

stonework('Chodnik i parking',[(-145.7,-139.45,-16.92,-9.6,0,.05),(-145.89,-137.36,-9.15,-7.12,0,.062),
    (-145.9,-137.36,-9.15,-9.03,.062,.077,1),(-145.9,-137.36,-7.24,-7.12,.062,.077,1),
    (-144,-140.6,-9.1,-8.98,.061,.071,1),(-144,-140.6,-7.32,-7.2,.061,.071,1),
    (-139.45,-138.99,-9.83,-9.37,0,.82,2),(-139.49,-138.94,-9.86,-9.34,.82,.9,3)],
    [M['pavers'],white,M['post_green'],edge])
bm=bmesh.new()
for j in range(20):
    y=-16.95+j*.36
    beam(bm,(-139.38,y,.04),(-139.38,y+.17,.58),.031)
    beam(bm,(-139.38,y+.17,.58),(-139.38,y+.36,.04),.031)
beam(bm,(-139.38,-16.95,.58),(-139.38,-9.75,.58),.049)
detail('Barierka sklepu',bm,edge)
van('Granatowy bus',-142.23,-13.75,simple('Granat',(.021,.029,.045)),-pi/2)
estate('Auto klienta',-144.1,-5.78,-39,silver)
stonework('Łaty przed łukiem',[(-107,-98,-11.7,-10.51,-.08,-.028),(-104,-102,-12.8,-9.33,-.08,-.029)],M['asphalt_patch'])
van('Furgon przy murze',-131,-33.12,white)
estate('Auto na bocznej drodze',-108.4,-56.0,90,silver)
# L-shaped white silicate block wall with a sliding gate & long green-roofed agricultural hall behind.
flat('Hala za murem',-166,-127,-63,-40,4.8,M['render_grey'])
gable_roof('Dach hali',-166,-127,-63,-40,4.8,8.3,M['post_green'],ov=.35,gov=.25)
bm=bmesh.new()
for j in range(11):
    for k in range(66):
        x=-158+.69*k-.345*(j%2)
        y=-35.6-.69*k+.345*(j%2)
        h=.241*j
        if not -134<x<-128:box(bm,x,x+.683,-35.61,-35.32,h,h+.234,pr.randrange(2))
        if k<60:box(bm,-113.76,-113.47,y-.684,y,h,h+.234,pr.randrange(2))
box(bm,-134.2,-127.6,-35.72,-35.46,0,2.73,2)
detail('Mur i brama zakładu',bm,[white,cream,tin])
bm=bmesh.new()
for x in [-126,-122,-118]:
    cylinder(bm,(x,-42,0),(x,-42,7.6),1.82,36)
    cylinder(bm,(x,-42,7.6),(x,-42,8.7),1.86,36,r1=.16)
    for j in range(8):cylinder(bm,(x,-42,j+.21),(x,-42,j+.25),1.84,36,1)
detail('Zbiorniki za murem',bm,[silver,M['metal']])
# Lush park trees behind brick wall, trees along silicate wall, and background trees (verge in front of duplex kept open!).
for i,(x,y,h,r) in enumerate([
    (-116,-34,7.3,3.42),(-124,-34,7.1,3.42),(-136,-34,6.4,4.0),(-112.6,-42,6.4,3.8),
    (-112.6,-51,6.8,4.4),(-112.8,-58,6.5,4.2),(-151,-24,8.5,5.0),(-166,-15,10.5,6.2),
    (-167,-4,11.5,6.5),(-166,6,10.0,6.0),(-173,-10,12.0,7.0),(-172,2,11.0,6.5),
    (-164,-1,6.2,3.6),(-165,9,7.0,4.2),
    (-121,15.5,6.2,5.0),(-160,-23,8.5,5.5),(-163,14,7.5,5.2)]):
    tree('Drzewa przy sklepie %d'%i,x,y,h,r,823+i)
# Natural irregular park understory behind the brick wall.
for j in range(9):
    shrub('Podszyt parku %d'%j,-163.4-pr.uniform(0,2.2),-16.5+j*2.9,1.1+pr.uniform(-.25,.35),(.085,.19,.026),1200,940+j,squash=1.65)
birch_tree('Brzoza przy sklepie',-122,-25.3,12.4)
bm=bmesh.new()
for x,y,d in [(-124,road_y(124,6.6),1.98),(-117,-21.5,-2.16)]:
    beam(bm,(x+d,y,0),(x,y,8.78),.17)
    if x==-117:
        beam(bm,(x,y,0),(x,y,9),.17)
        beam(bm,(x,y,8.91),(x+1,y,9.43),.061)
        box(bm,x+.81,x+1.3,y-.11,y+.11,9.34,9.51,1)
        box(bm,x-.11,x+.11,y+.09,y+.11,1.28,1.65,1)
detail('Podpory przy łuku',bm,[M['pole'],white])
wire('Przewód do sklepu',sag((-124,road_y(124,6.6),8.74),(-117,-21.5,8.83),.54))
wire('Przewód za zakręt',sag((-124,road_y(124,6.6),8.74),(-149,road_y(149,6.6),8.85),.62))
views=[(-86.1,-11.4,-86.34,-22,3.31,15.2),(-91.6,-9.24,-92.1,-25,4.31,15.6),
(-106.45,-11.5,-106,2,4.25,17),(-113,-11.4,-102,1,4.78,16),(-116.7,-11.43,-116.7,2,4.83,16),
(-116,-11.28,-126,1,5,16),(-116,-11.45,-134,-9,4.36,17),(-115,-11.4,-134,-17,5.31,16),
(-113,-11.5,-128,-25,5.33,16),(-112,-11.3,-117,-30,5.65,16),(-112,-11.4,-106,-30,5.98,16),(-112,-11.5,-96,-24,6.76,16)]
for i,(x,y,u,v,z,l) in enumerate(views,1):
    cam=add_cam('CamSklep%02d'%i,(x,y,2.31),(u,v,z),l)
    if i==1:cam_shop=cam
for j,(x,lens,h) in enumerate([(-82.3,36,3.35),(-74,16,5.11),(-86,78,2.52)],13):
    cam=add_cam('CamSklep%d'%j,(x,axis_y,2.37),(-146,axis_y,h),lens)
    if j==13:cam_shop=cam
add_cam('CamSklep16',(-133,-4.95,2.34),(-146,-11.8,3.58),19)
# Five cameras for the shop and surroundings.
add_cam('CamSklep17',(-141.5,.2,1.95),(-150.4,-6.1,2.05),24)
add_cam('CamSklep18',(-151.0,9.5,2.15),(-152.6,-6.2,2.20),17)
add_cam('CamSklep19',(-114.0,-11.5,2.25),(-136.5,-24.5,2.80),15)
add_cam('CamSklep20',(-127.0,-10.2,2.25),(-148.0,-1.2,2.50),16)
add_cam('CamSklep21',(-148.2,-3.2,2.25),(-130.0,5.5,2.90),16)
# Four cameras matching the duplex, yard/block, and opposite south dirt lane photos.
add_cam('CamSklep22',(-122.0,-11.5,2.25),(-127.5,6.8,3.00),16)
add_cam('CamSklep23',(-127.5,-6.5,2.15),(-128.0,6.8,3.10),21)
add_cam('CamSklep24',(-133.5,-5.8,2.10),(-133.2,6.8,2.80),20)
add_cam('CamSklep25',(-110.4,-32.5,2.15),(-107.4,-58.0,2.35),17)

