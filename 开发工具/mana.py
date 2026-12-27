"""Mana: a small working South Pacific landing. Y runs inland from the bow."""
from pathlib import Path
exec(Path(__file__).with_name('quay_mesh.py').read_text(encoding='utf-8-sig'))
rng.seed(72067)
mat('Porch','8c7358')
for k,c in {'Gunmetal':'3b4851','Shell':'e3ce9e','Lagoon':'176f76','Patrol':'215260','ShellBlue':'80beba','Tin':'8c9991','Galvanized':'92acb2','TinDark':'6a7579','OldRed':'9e4031','Cobalt':'134d61','Copper':'a66331','Lavastone':'4e4e45','ReefSand':'e3c88e','SeaGrass':'9ca558','Torch':'315220','Koa':'6b8552','Pandanus':'3b5937','Husk':'816149','Young':'82954d','Banana':'627f32','Pot':'ad5836','Soil':'352f22','Fresh':'8caa42','Shade':'356130','Lime':'b0c95e','Olive':'709e45','Ember':'f7bc39','CanvasRed':'dd573f','Linen':'fff1c8','Mullion':'e6d9ac','SeaGlass':'06636c','Vermilion':'bd3626','Tug':'2f668a','Navy':'153b50','Velvet':'982d18','Chalkboard':'163837','Milk':'f4e2c6','Bulb':'ffb264','Beacon':'ffefbc','Neon':'ffb469','Coffee':'381f12','Bottle':'338575','Cup':'ebe1cb','DarkRoom':'1a272e','CanvasRoof':'c69051','ReefRock':'746c60','RubberTrim':'252729','SandRoof':'ccba87','Mossy':'537149','GlassT':'174357','RustTin':'a65039','SeaPen':'073743','Plank':'66513d','GoldFoil':'db9b4e','FoamWhite':'e9e3ce','BlueInk':'153f43'}.items():mat(k,c)

def timber(x,y,h,diam=.13):
 z=.5*h-.58
 tube((x,y,z),Z,diam,h+1.16,'Spar',14)
 tube((x,y,h-.024),Z,diam+.01,.137,'Iron',14)
 tube((x,y,h+.046),Z,diam,.011,'Oak',14)
def pile(x,y,h=.94,red=False):
 timber(x,y,h,.109)
 for z in [h-.19,h-.25]:tube((x,y,z),Z,.112,.049,'Shell' if not red else 'OldRed')
 lash(x,y,h-.406,.11,3,.017)
def boardwalk(cx,cy,width,length):
 for x in [cx-width*.5+.188,cx+width*.5-.188]:
  board(x,cy,-.174,.237,length+.051,.218,'Spar')
  board(x,cy,-.071,.223,length,.047,'Iron')
 n=round(length/.195)
 for i in range(n):
  y=cy+(i+.5-n*.5)*length/n
  start=cx-width*.5
  skip=int(width/4)
  cuts=[start]+[start+(j+1)*width/(skip+1)+u(-.619,.619) for j in range(skip)]+[cx+width*.5]
  for a,b in zip(cuts,cuts[1:]):
   box(((a+b)*.5,y,u(-.042,-.039)),(b-a-.008,length/n-.007,.079),'Deck',.006,bright=u(.675,1.08))
   for x in [a+.069,b-.069]:
    disc((x,y,.0),Z,.008,.003,'Iron',7)
 for y in [cy-length*.5,cy+length*.5]:board(cx,y,-.132,width,.106,.177,'Oak')
def cleat(x,y):
 board(x,y,.031,.331,.236,.062,'Iron',.009)
 for dx in [-.092,.092]:
  tube((x+dx,y,.112),Z,.052,.167,'Black')
  for t in [-.077,.077]:tube((x+dx,y+t,.069),Z,.015,.018,'Brass',8)
 beam((x-.249,y,.196),(x+.249,y,.196),(.072,.059),'Iron',.015)
def tyre(x,y,z,r,side,front=True):
 axis=Y if front else X
 ring((x,y,z),r,.078,'Rubber',axis,32,12)
 for d in [-.049,.049]:
  ring((x+(0 if front else d),y+(d if front else 0),z),r+.052,.024,'RubberTrim',axis,32,7)
 for j in [-1,1]:
  rope([(x+(r*j*.5 if front else -.17*side),y+(.157 if front else r*j*.5),.041),(x+(r*j*.42 if front else 0),y+(0 if front else r*j*.42),z+r*.854)],.013,'Line',.018)
def locker(x,y,z,w=.71,d=.47,h=.423,k='Cobalt'):
 board(x,y,z+h*.5,w-.037,d-.037,h-.013,k,.034)
 for a in [.05,.88,1.]:
  board(x,y,z+h*a,w,d,.031,'RubberTrim' if a==.88 else k,.009)
 for s in [-1,1]:
  board(x+w*.431*s,y-d*.5,z+h*.863,.054,.014,.091,'Iron',.002)
 board(x,y-d*.5,z+h*.529,w*.393,.014,.068,'RubberTrim')
def jerry(x,y,z,color='OldRed'):
 board(x,y,z+.217,.312,.164,.434,color,.032)
 board(x,y,z+.502,.189,.039,.037,'Black')
 for dx in [-.078,.078]:board(x+dx,y,z+.46,.034,.044,.087,'Black')
 for s in [-1,1]:
  beam((x-.104,y-.084,z+.222-s*.148),(x+.104,y-.084,z+.222+s*.148),(.013,.015),color)
 tube((x-.114,y,z+.438),Z,.038,.038,'Gunmetal',12)
def rope_ball(x,y,z,size,k):
 roundish((x,y,z),(size,size,size*1.21),k,n=16,vn=10)
 tube((x,y,z+size*1.276),Z,size*.31,size*.35,'Navy')
 ring((x,y,z+size*1.46),size*.25,size*.077,'Rope',Y,14,6)
def lamp(x,y,z):
 rod((x,y,z+.141),(x,y,z+.014),.018,'Iron')
 sweep([(x,y,z+.071),(x,y,z+.059),(x,y,z-.003),(x,y,z-.031)],[.035,.081,.15,.15],'Patrol',24)
 roundish((x,y,z-.045),(.082,.082,.069),'Bulb')
def bench(x,y):
 for yy in [-.169,0,.169]:board(x,y+yy,.445,1.57,.156,.068,'Oak')
 for z in [.681,.831]:board(x,y+.22,z,1.576,.068,.135,'Lagoon')
 for dx in [-.62,.62]:
  for dy in [-.165,.165]:board(x+dx,y+dy,.211,.085,.081,.423,'Spar')
  board(x+dx,y+.203,.442,.07,.07,.889,'Spar')
  board(x+dx,y,.401,.064,.519,.058,'Iron')

frame('Jetty')
boardwalk(0.,5.214,3.54,3.428)
boardwalk(0.,11.621,14.24,9.43)
for s in [-1,1]:
 for y in [3.724,6.728]:pile(s*1.613,y,.907,True)
 for z in [.312,.746]:rope([(s*1.613,3.724,z),(s*1.613,6.728,z)],.016,'Rope',.164)
 cleat(s*1.071,4.244)
 for x in [2.171,4.734,6.918]:
  pile(x*s,7.103,u(.79,1.133))
  tyre(x*s,6.789,-.15,.282,s)
 for y in [9.163,12.886,15.872]:
  pile(6.947*s,y,u(.79,1.123))
  tyre(7.228*s,y,-.172,.271,s,False)
 for x in [2.122,4.841,6.95]:
  board(x*s,11.632,-.249,.217,9.512,.327,'Spar')
 for y in [8.36,11.877,14.241]:
  board(0,y,-.259,14.197,.312,.253,'Spar')
 for x in [1.01,2.701,4.48,6.191]:
  timber(s*x,15.791,-.091)
winding(-1.217,5.906,.0,7,.012)
winding(6.21,7.746,.0,9,.017)

bench(4.619,8.497)
# Paired piles, a timber A frame and an old hand winch on the right apron
for y in [8.884,9.863]:
 timber(6.413,y,3.743,.113)
beam((5.685,8.871,3.527),(7.562,8.871,3.527),(.132,.162),'Spar')
beam((6.41,8.883,2.685),(7.218,8.883,3.547),(.112,.101),'Spar')
rod((7.343,8.87,3.531),(7.343,8.87,1.563),.012,'Line')
ring((7.343,8.87,1.485),.089,.018,'Iron',Y,24,7)
tube((6.413,9.4,.836),Y,.156,.859,'Spar')
for y in [9.102,9.69]:tube((6.413,y,.836),Y,.248,.041,'Iron')
for i in range(28):ring((6.413,9.127+i*.019,.836),.171,.011,'Rope',Y,18,6)


def roof(cx,cy,width,depth,eave,rise,color,front=True):
 # Ridge runs toward the beach. Corrugations follow the fall.
 for s in [-1,1]:
  a=V((cx,cy,eave+rise))
  b=V((cx+s*width*.5,cy,eave))
  n=math.ceil(depth/.117)
  vs=[];fs=[]
  for j in range(n*5+1):
   t=j/(n*5)
   v=V((0,(t-.5)*depth,.0175*cos(t*tau*n)))
   vs.extend([a+v,b+v])
   if j:fs.append([2*j-2,2*j,2*j+1,2*j-1])
  emit(vs,fs,color,[[(vs[v].y*.53,math.hypot(vs[v].x-cx,vs[v].z-eave-rise)*.514) for v in f] for f in fs],True)
  for y in [cy-depth*.5+.021,cy+depth*.5-.021]:
   beam((cx,y,eave+rise-.073),(cx+s*width*.5,y,eave-.073),(.141,.143),'Shell' if front else 'Spar')
  board(cx+s*width*.5,cy,eave-.068,.093,depth,.126,'Lagoon' if front else 'Plank')
  for t in [.261,.519,.73]:
   board(cx+s*t*width*.5,cy,eave+rise*(1.-t)-.093,.103,depth-.08,.122,'Spar')
 rod((cx,cy-depth/2-.021,eave+rise),(cx,cy+depth/2+.021,eave+rise),.093,'Iron',14)
def window(x,y,z,w,h,trim='Shell'):
 board(x,y,z,w,.049,h,'GlassT')
 for s in [-1,1]:
  board(x+w*.5*s,y-.033,z,.074,.061,h+.072,trim)
  board(x,y-.033,z+h*.5*s,w+.119,.081,.072,trim)
 board(x,y-.045,z,.041,.046,h,trim)
 board(x,y-.045,z+.14,w,.046,.039,trim)
 board(x,y-.094,z-h*.5,w+.108,.187,.055,'Spar')
def drum(x,y,z,k):
 tube((x,y,z+.443),Z,.285,.881,k,32)
 for h in [.036,.313,.577,.865]:tube((x,y,z+h),Z,.294,.022,'Iron',31)
 tube((x+.161,y,z+.894),Z,.037,.021,'Gunmetal',12)
# Village architecture is authored separately in village.py.
# A weatherboard chandlery under a deep tin veranda, open to the water.
frame('Store')
x=-3.522
for xx in [-6.536,-3.695,-.532]:
 for yy in [9.592,12.468,15.525]:
  if xx==-3.695 and yy>10:continue
  board(xx,yy,1.482,.151,.152,2.964,'Spar')
  board(xx,yy,.39,.172,.177,.78,'Lagoon')
  board(xx,yy,.832,.171,.171,.105,'Shell')
  if yy<10:
   for s in [-1,1]:
    if (xx< -6 and s<0) or (xx>-.7 and s>0):continue
    beam((xx,yy,2.089),(xx+s*.683,yy,2.803),(.085,.116),'Oak')
   lamp(xx+.19,yy+.423,2.628)
for j in range(16):
 z=.093+j*.182
 for xx in [-6.539,-.545]:
  box((xx,13.245,z),(.095,4.633,.177),'ShellBlue' if j>4 else 'Lagoon',.003,bright=u(.62,1))
 box((x,15.487,z),(6.057,.154,.178),'Lagoon',.004,bright=u(.69,1))
 if j<=5:box((-2.082,10.837,z),(3.05,.132,.178),'Cobalt',.004,bright=u(.71,1))
 box((-5.1,10.837,z),(2.746,.143,.178),'Shell' if j>3 else 'Lagoon',.003,bright=u(.72,1.))
for xx in [-6.518,-3.702,-.555]:
 board(xx,10.838,1.455,.151,.152,2.91,'Shell')
board(-2.083,10.72,1.031,3.349,.467,.104,'Oak')
board(-2.083,10.479,1.003,3.311,.038,.061,'Brass')
window(-5.116,10.739,1.598,2.026,1.121,'Patrol')
for xx in [-6.261,-4.009]:
 for j in range(11):board(xx,10.672,1.043+j*.112,.279,.057,.091,'OldRed')
for yy in [9.607,10.844,13.247,15.552]:
 board(x,yy,2.833,6.487,.157,.186,'Spar')
 for s in [-1,1]:
  beam((x+s*3.153,yy,2.917),(x,yy,4.218),(.149,.154),'Oak')
board(x,9.567,2.895,6.884,.176,.24,'Patrol')
for j in range(10):
 z=3.041+.123*j
 board(x,9.614,z,6.077-j*.578,.069,.118,'Cobalt',.003)
roof(x,12.599,7.218,7.546,2.996,1.411,'RustTin')
for j in range(5):board(x,9.442,2.836+j*.132,4.126,.074,.13,'Shell',.003)
for sx in [-2.016,2.016]:board(x+sx,9.391,3.095,.055,.042,.639,'Oak')
# Screens behind the counter, hanging ropes and stocked shelves
board(-2.583,13.78,1.367,3.863,.204,2.734,'DarkRoom')
for z in [.814,1.283,1.838,2.336]:
 board(-2.611,13.532,z,3.764,.41,.057,'Spar')
for xx in [-4.403,-3.058,-1.717,-.786]:
 board(xx,13.632,1.571,.056,.373,1.624,'Oak')
# Sail twine, wound line, cans of marine paint and cartons of spares.
for zz in [.843,1.315,1.873]:
 for xx in [-3.764,-2.36,-1.23]:
  mode=rng.choice([1,2,3])
  if xx<-3. and zz>1.8:mode=2
  if xx<-3. and zz<1.:mode=1
  if xx>-1.36 and zz>1.8:mode=3
  if mode==1:
   for j in [-1,0,1]:
    px=xx+j*.238
    col=rng.choice(['Lagoon','Shell','OldRed','ShellBlue'])
    if j<0 and xx>-1.36:continue
    for h in range(1 if j in [-1,1] else 2):
     pz=zz+.085+.171*h
     tube((px,13.422,pz),Z,.107,.166,col,20)
     for a in [-1,1]:tube((px,13.422,pz+.081*a),Z,.111,.008,'TinDark',20)
     tube((px,13.422,pz),Z,.108,.043,'Shell',20)
  if mode==2:
   colors=['Spar','CanvasRoof','Plank','Cobalt']
   for j in [-.232,.244]:
    for k in range(1 if j<0 else 2):
     v=xx+j
     z=zz+.0915+k*.1811
     board(v,13.481,z,.424,.289,.179,rng.choice(colors))
     board(v-.083,13.335,z,.041,.006,.178,'Shell')
     board(v+.101,13.335,z-.01,.123,.007,.063,'Linen')
     for h in range(3):board(v+.112,13.33,z+.004-.012*h,.079-.009*h,.004,.004,'BlueInk')
  if mode==3:
   for j in [-1,1]:
    px=xx+j*.176
    pz=zz+.178
    for i in range(10):ring((px,13.38+i*.018,pz),.135,.011,'Rope' if j==1 else 'CanvasRed',Y,23,6)
    for i in [-1,1]:tube((px,13.469+i*.101,pz),Y,.154,.016,'Oak',24)
    tube((px,13.352,pz),Y,.055,.052,'Iron',13)
for x0 in [-4.09,-3.553,-1.262]:
 for j in range(4):
  ring((x0,13.125-j*.016,2.054),.125+j*.009,.012,'Rope',Y,24,7)
 board(x0,13.132,2.187,.035,.149,.081,'RustTin')
# Weather-beaten radio, a ledger and a small tool rack under the eave.
board(-1.014,10.815,1.191,.305,.173,.214,'OldRed',.019)
board(-1.014,10.721,1.195,.272,.032,.17,'Black')
for i in range(6):board(-1.073,10.703,1.141+i*.019,.114,.008,.009,'TinDark',.001)
for i in range(2):tube((-.979+.061*i,10.689,1.169),Y,.023,.02,'Iron',12)
board(-.953,10.693,1.226,.099,.009,.04,'Bulb')
rod((-1.104,10.811,1.294),(-1.164,10.811,1.654),.004,'Zinc',8)
for i in range(4):
 for j in range(3):ring((-6.051+.334*i,10.523-j*.017,2.15),.13+j*.012,.016,'Rope',Y,28,8)
for i in range(5):
 px=-3.571+i*.723
 rope([(px,9.591,2.73),(px,9.581,2.453-i*.037)],.008,'Line',.0)
 rope_ball(px,9.575,2.311-i*.037,.079,'Shell' if i%2 else 'OldRed')
locker(-4.882,10.19,.0,1.036,.794,.85,'Lagoon')

drum(-6.017,10.127,.0,'RustTin')
plant(-.647,10.189,0,.225,0)
plant(-4.237,10.254,0,.26,0)
cup(-1.526,10.659,1.088,'Cup')
winding(-3.264,10.738,1.088,4,.008)
board(-2.821,10.68,1.097,.548,.263,.018,'Shell')
board(-2.823,10.667,1.11,.444,.234,.008,'FoamWhite')
rod((-3.002,10.601,1.128),(-2.857,10.648,1.128),.006,'BlueInk')
# VHF mast, cabling and stack
disc((-6.244,12.421,4.084),Z,.045,4.186,'Galvanized')
for z in [4.85,5.631]:rod((-6.773,12.421,z),(-5.738,12.421,z),.018,'Iron')
disc((-6.244,12.421,6.202),Z,.064,.148,'OldRed')
rope([(-6.244,12.421,5.672),(-.42,15.512,3.133)],.007,'Line',.231)

# Old slipway, vaulted shed with spare motor parts and a single trade boat.
frame("Slipway",(0,-.913,0))
for xx in [2.251,6.388]:
 for yy in [11.501,15.733]:board(xx,yy,1.644,.207,.207,3.291,'Oak')
 board(xx,13.624,3.032,.201,4.637,.192,'Patrol')
 board(xx,13.711,.423,.153,4.12,.845,'Lagoon')
 for j in range(12):
  box((xx,14.116,1.004+j*.166),(.101,3.48,.152),'Plank',.012)
for z in [.237,.581,.929,1.299,1.683,2.025,2.371,2.721,3.069]:
 board(4.321,15.727,z,4.246,.112,.336,'Plank',.003)
for y in [11.554,15.732]:
 beam((2.112,y,2.98),(6.524,y,2.98),(.183,.212),'Spar')
beam((2.227,11.551,2.103),(3.219,11.551,3.),(.142,.153),'Lagoon')
beam((6.388,11.551,2.101),(5.381,11.551,3.),(.142,.153),'Lagoon')
roof(4.311,13.628,5.342,5.174,3.157,.943,'Tin')
board(4.311,11.401,3.057,2.676,.089,.51,'Lagoon')
for j in range(4):lamp(2.736+j,12.181,2.738)
for x0 in [3.28,5.38]:
 board(x0,13.734,.181,.14,3.885,.36,'Spar')
 for yy in [12.412,14.913]:board(x0,yy,.357,.491,.309,.168,'Oak')
def dinghy(x0,y0,z0):
 # Lapstrake boat, fine stem, flared transom, thwarts and curved gunwales
 def pt(t,s,j):
  f=(.38+.65*sin(pi*t*.837+.17))*(1.-t**5)
  return V((x0+s*(j*.51+.33)*f,y0+1.902-t*3.804,z0+.169*t**3+.626*j*j+.11*t**6))
 for s in [-1,1]:
  for j in range(6):
   pts=[];fs=[]
   for i in range(27):
    t=i/26.
    pts.extend([pt(t,s,j/6),pt(t,s,(j+1)/6)])
    if i:fs.append([2*i-2,2*i,2*i+1,2*i-1])
   emit(pts,fs,'Shell' if j<4 else ('OldRed' if j==4 else 'Lagoon'),sm=True)
  sweep([pt(i/26.,s,1.) for i in range(27)],.036,'Teak' if 'Teak' in mats else 'Oak',12)
 for t in [.18,.47,.74]:
  p=pt(t,1,.829)
  board(x0,p.y,p.z+.05,2.*abs(p.x-x0),.331,.066,'Oak')
 board(x0,y0+1.883,z0+.313,.845,.084,.631,'Lagoon')
 sweep([pt(1.-i/19.,1.,.0) for i in range(20)],.045,'Spar',10)
 sweep([pt(1.,1.,i/8.) for i in range(9)],.041,'Oak',11)
 for t in [.159,.338,.568,.802]:
  path=[pt(t,-1.,i/8.) for i in range(8,-1,-1)]+[pt(t,1.,i/8.) for i in range(9)]
  sweep(path,.023,'Oak',8)
 for s in [-1,1]:
  rod((x0+s*.571,y0+.997,z0+.726),(x0+s*.394,y0-1.533,z0+.691),.023,'Spar')
  box((x0+s*.457,y0-1.214,z0+.685),(.098,.618,.024),'Oak',.006)
dinghy(4.337,13.539,.396)
jerry(5.921,12.119,.0)
drum(2.825,14.22,.0,'Cobalt')
board(2.29,11.493,1.61,.12,.527,.065,'Brass')
frame("Slipway")
# Entry bell bracket
timber(2.726,7.357,1.889,.085)
board(2.476,7.357,1.742,.688,.102,.136,'Oak')
beam((2.724,7.355,1.291),(2.371,7.355,1.746),(.079,.081),'Spar')
ring((2.224,7.357,1.645),.052,.014,'Brass',X)
# Festoon and rigging are fitted in wharf.py.

# Low coral island with an inhabited edge and a bare volcanic ridge on the inland side.
frame('Motu')
def beach(x,y):
 r=math.hypot((x+1)/36.5,(y-32.3)/20.2)
 ripple=.135*sin(.88*x+y*.66)*sin(.717*y-.482*x)
 v=.586-1.6*max(0.,r-.62)**1.39-.012+ripple*.3
 if -2.8<x<22. and y<28.:
  rim=16.78+(x-5.8)**2*.0113+.29*math.sin(.96*x)
  front=.376+ripple*.162-.18*max(0.,rim+1.23-y)**1.11
  lane=min(.388,-.194+.024*max(0.,y-14.)+.082*max(0.,y-21.))
  if x>3.18:lane+=min(.379,(x-3.18)*.14)
  v=min(front,lane)
  if 3.94<x<6.99 and y<18.84:v=min(v,-.146+.177*(y-16.17))
 return v
def land(cx,cy,rx,ry,z,k,h=0.):
 n=156 if not h else 76
 sub=55 if not h else 24
 vs=[];fs=[]
 for j in range(sub):
  t=1.-.999*j/(sub-1)
  for i in range(n):
   a=tau*i/n
   f=1.+.037*sin(4*a+1.231)+.041*sin(7.*a)+.022*cos(13.*a)
   x=cx+rx*t*cos(a)*f
   y=cy+ry*t*sin(a)*f
   if h:
    q=.34*math.sin(x*.341+.18*y)+.21*math.cos(.23*x-.391*y)+.13*math.cos(.98*x-.66*y)
    b=z+h*(1.-t**1.53)**1.27*(1.+q*.38)+q*.32
   else:
    b=beach(x,y)+z
    b-=max(0.,(t-.883)*9.4)**1.4*1.1
    if .738<t<.943:b+=.022*sin(x*2.7+.61*y)
   vs.append((x,y,b))
   if j:fs.append([(j-1)*n+i,(j-1)*n+(i+1)%n,j*n+(i+1)%n,j*n+i])
 fs.append([(sub-1)*n+i for i in range(n)])
 emit(vs,fs,k,[[(vs[v][0]*.39,vs[v][1]*.39) for v in f] for f in fs],True)
land(-1,32.3,36.5,20.2,-.013,'ReefSand')

# A shallow ramp through grass leads into the lane.
for i in range(44):
 y=16.391+i*.177
 z=.037*max(.0,y-16.4)
 box((.81,y,z-.041),(3.892,.168,.088),'Porch',.006,bright=u(.741,1.023))
for xx in [-1.056,2.669]:
 for y in [16.332,19.711,23.768]:
  timber(xx,y,.738+(y-16.33)*.036,.073)
 rope([(xx,y,.671+(y-16.331)*.036) for y in [16.332,19.711,23.768]],.014,'Rope',.16)
# Use the same coordinates for mesh features and instanced props.
exec(Path(__file__).with_name('coast.py').read_text(encoding='utf-8-sig'))
exec(Path(__file__).with_name('village.py').read_text(encoding='utf-8-sig'))
for x,y,z in [(-8.031,18.53,5.66),(7.23,18.733,5.16),(20.484,24.,5.72),(-22.846,24.312,6.05)]:
 timber(x,y,z,.087)
 board(x,y,z-.422,1.54,.069,.096,'Spar')
 for dx in [-.617,.617]:tube((x+dx,y,z-.333),Z,.05,.1,'Shell')
for dx in [-.617,.617]:rope([(x+dx,y,z-.304) for x,y,z in [(-22.846,24.312,6.05),(-8.031,18.53,5.66),(7.23,18.733,5.16),(20.484,24.,5.72)]],.009,'Rubber',.88)

# A beached outrigger on timber horses. The path leaves the lane and follows the strand.
frame("ShoreDetails",(11.431,20.781,.351),-1.719)
for dy in [-1.122,1.128]:
 board(-.038,dy,.111,1.051,.15,.226,'Spar')
 for dx in [-.276,.276]:
  beam((dx*1.17,dy,.166),(dx*.667,dy,.421),(.085,.123),'Oak')
def canoe(t,u,s):
 center=-2.51+5.02*t
 f=sin(pi*t)**.599
 return V((s*(.011+.329*f)*(.21+.79*u),center,.191+.477*u**1.63+.366*(1.-f)))
for side in [-1,1]:
 for j in range(7):
  pts=[];fs=[]
  for i in range(35):
   t=i/34.
   pts.extend([canoe(t,j/7,side),canoe(t,(j+1)/7,side)])
   if i:fs.append([2*i-2,2*i,2*i+1,2*i-1])
  emit(pts,fs,['OldRed','OldRed','Shell','Shell','Lagoon','Shell','Cobalt'][j],sm=True)
 sweep([canoe(i/34.,1.,side) for i in range(35)],.021,'Oak',12)
for t in [.312,.66]:
 p=canoe(t,1.,1.)
 board(.0,p.y,p.z-.034,p.x*2.,.25,.049,'Oak')
 rod((-.36,p.y,p.z+.022),(1.087,p.y,p.z+.022),.041,'Spar')
 rod((1.077,p.y,p.z+.022),(1.339,p.y,.223),.042,'Spar')
 lash(1.295,p.y,.252,.051,3,.009)
sweep([(1.339,-1.731,.392),(1.339,-1.493,.191),(1.339,-1.21,.153),(1.339,1.228,.153),(1.339,1.45,.21),(1.339,1.644,.349)],[.038,.106,.134,.134,.108,.022],'OldRed',24)
frame('ShoreDetails')
frame("ShoreDetails",(0,0,.362))
bench(16.951,21.399)
frame("ShoreDetails")
for xx in [16.33,17.57]:
 for yy in [21.233,21.568]:board(xx,yy,.144,.101,.098,.734,'Spar')

# A return walkway beside the workshop.
for j in range(13):
 board(5.419,16.399+j*.148,.011+j*.0218-.047,1.931,.138,.093,'Oak',.006)
for xx in [4.526,6.309]:
 for jj in [0,12]:timber(xx,16.399+jj*.148,.672+.0218*jj,.067)
 rope([(xx,16.411,.531),(xx,18.156,.793)],.014,'Rope',.117)
exec(Path(__file__).with_name('garden.py').read_text(encoding='utf-8-sig'))
exec(Path(__file__).with_name('wharf.py').read_text(encoding='utf-8-sig'))
exec(Path(__file__).with_name('shaper.py').read_text(encoding='utf-8-sig'))
exec(Path(__file__).with_name('sailing.py').read_text(encoding='utf-8-sig'))
exec(Path(__file__).with_name('assemble_island.py').read_text(encoding='utf-8-sig'))
