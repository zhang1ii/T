"""Lagoon sailing canoe. A raised bow, crossbeams lashed to a float, and a sewn, battened sail.
The origin is the centre of flotation. Island.gd samples the ocean at the hull and float.
"""
frame('SailingCanoe')
for k,c in {'SailBone':'eee1bc','SailRusset':'b44226','SailBorder':'d7984f','SailShade':'dcc8a4','SailIndigo':'32545b','SailThread':'af7c4c'}.items():mat(k,c)
def keel(t,level,s):
 width=.479*sin(pi*(.008+.984*t))**.578*(1.-.103*t)
 loft=.413*(1.-sin(t*pi))**2.328+.173*t**6
 return V((s*(.026+width*sin(level*pi*.483)**.694),5.41*t-2.705,-.298+loft+.769*level**1.32))
for side in [-1,1]:
 for j,col in enumerate(['Indigo','Indigo','Indigo','Pacific','OldRed','OldWhite','Oyster','Indigo','Oyster','Lagoon']):
  vs=[];fs=[];uv=[]
  for i in range(47):
   a=i/46.
   vs.extend([keel(a,j*.1,side),keel(a,(j+1)*.1,side)])
   if i:
    k=i*2
    fs.append((k-2,k,k+1,k-1))
    uv.append([((i-1)/46*2.7,j*.116),(a*2.7,j*.116),(a*2.7,(j+1)*.116),((i-1)/46*2.7,(j+1)*.116)])
  emit(vs,fs,col,uv,True)
 for v,r,col in [(1.,.049,'Rosewood'),(.827,.017,'Pollen'),(.534,.012,'Oyster')]:
  sweep([keel(i/52.,v,side) for i in range(53)],r,col,10)
 for t in [.0,1.]:sweep([keel(t,i/11.,side) for i in range(12)],.046,'RawPlank',10)
for j in range(14):
 t=.092+j*.061
 sweep([keel(t,l/8.,-1.) for l in range(8,0,-1)]+[keel(t,.0,.0)]+[keel(t,l/8.,1.) for l in range(1,9)],.021,'RawPlank',9)
for i in range(18):
 t=.151+.041*i
 q=keel(t,.623,1.)
 board(0.,q.y,q.z,2*q.x,.208,.049,'RawPlank')
for i in [.128,.295,.547,.688,.849]:
 q=keel(i,.915,1.)
 board(.0,q.y,q.z,q.x*2.,.239,.068,'Cane')
for t in [.026,.974]:
 q=keel(t,1.,1.)
 rod((0.,q.y,q.z-.05),(.0,q.y,q.z+.173),.054,'RawPlank')
 lash(0.,q.y,q.z+.046,.054,3,.009)
# Ama, swept at both ends, held by two bamboo arms.
sweep([(1.612,y,z) for y,z in [(-2.056,.318),(-1.888,.208),(-1.619,.041),(-1.381,.002),(-.7,-.02),(.88,-.02),(1.46,.014),(1.757,.108),(1.983,.288),(2.108,.405)]],[.032,.087,.132,.146,.15,.15,.144,.127,.069,.021],'OldRed',24)
for y in [-.991,1.057]:
 for dy in [-.044,.044]:
  pts=[(-.591,y+dy,.464),(-.439,y+dy,.517),(.26,y+dy,.528),(.637,y+dy,.552),(1.194,y+dy,.537),(1.427,y+dy,.444),(1.611,y+dy,.131)]
  sweep(pts,.034,'Cane',10)
 for x in [-.424,.443,1.116]:
  for j in range(5):ring((x-.041+j*.02,y,.52 if x<1. else .541),.079,.012,'Rope',X,14,6)
 for j in range(5):ring((1.612,y-.061+.031*j,.0),.146,.017,'Oyster',Y,18,6)
 board(1.612,y,.139,.129,.207,.092,'Spar')
for j in range(6):
 x=.577+j*.118
 board(x,.037,.583,.104,2.127,.059,'RawPlank')
for i in range(2):
 for j in range(3):ring((.83+i*.309,-.99+j*.028,.561),.074,.008,'Rope',Y,12,5)
winding(.891,-.543,.618,4,.013)
# Mast, spars and running rigging. Wind fills the strips between eyelets.
mast_a=V((0.,.464,.123));mast_b=V((0.,.263,4.114))
tack=V((.098,1.897,.913));tip=V((.09,-.065,4.684));clew=V((.124,-2.163,1.362))
sweep([mast_a,mast_b],[.074,.041],'Cane',16)
for a,b,r in [(tack,tip,.037),(tack,clew,.039)]:
 sweep([a.lerp(b,-.067),b.lerp(a,-.048)],[r,r*.789],'RawPlank',14)
for frac in [.128,.841,.974]:
 p=mast_a.lerp(mast_b,frac)
 for j in range(4):ring(p+V(Z)*.018*j,.079-.032*frac,.011,'Rope',Z,18,5)
for x in [-.434,.452]:
 rope([(x,-.175,.452),mast_b],.009,'Line',.032)
rope([(0.,2.564,1.012),mast_b],.013,'Rope',.058)
rope([tack,(.0,2.437,.879)],.016,'Rope',.071)
rope([clew,(.0,-2.545,.829),(.227,-1.496,.471)],.013,'Line',.128)
rope([tip,mast_b+V((.0,.0,-.294)),(.0,.468,.535)],.011,'Hemp',.073)
def cloth(h,w):
 q=tack.lerp(tip,h).lerp(clew.lerp(tip,h),w)
 q.x+=.379*sin(pi*w)**.973*sin(pi*h+.04)**.781*(1.-h)+.019*sin(37.*h+w)*sin(pi*w)
 q.z-=.072*sin(pi*w)*(1.-h)
 return q
# The sun and diamonds are woven into the cloth instead of added as flat decals.
sailverts=[];sailfaces=[];sailuv=[];sailmats=[]
for j in range(49):
 for i in range(53):
  k=len(sailverts)
  s=j/48.;t=i/52.
  sailverts.append(cloth(min(.998,s),t))
  if not i or not j:continue
  sailfaces.append([k-54,k-53,k,k-1])
  sailuv.append([((i-1)/52,(j-1)/48),(t,(j-1)/48),(t,s),((i-1)/52,s)])
  matname='SailShade' if (i-1)//8%2 else 'SailBone'
  if i<=2 or j in (1,2) or i>50:matname='SailBorder'
  if i in (4,5,6) or j in (5,6,7,37,38) or i>48:matname='SailRusset'
  if j==9 or j==35:matname='SailIndigo'
  f=(t-.54)*(1.-s)
  d=(s-.394)*.97
  if f*f+d*d<.098**2:matname='SailRusset'
  if abs(f)+abs(d)<.055:matname='SailBorder'
  sailmats.append(matname)
emit(sailverts,sailfaces,sailmats,sailuv,True)
for j in range(1,6):
 h=j/6.
 sweep([cloth(h,i/17.)+V((.006,0.,0.)) for i in range(18)],.005,'SailThread',6)
for a,b in [(tip,tack),(tack,clew)]:
 axis=(b-a).normalized()
 for i in range(12):
  c=a.lerp(b,(i+.33)/12.)
  ring(c,.045,.009,'Rope',axis,12,6)
# Attachment ring at the raised bow, spare paddle and carved rudder.
ring((0.,2.563,1.013),.067,.014,'Brass',X,18,8)
rod((-.351,-1.842,.597),(-.322,.541,.603),.021,'RawPlank',12)
box((-.341,-1.609,.594),(.137,.554,.044),'Pollen',.016,(.0,.013,.012))
for y in [-1.77,-1.68]:board(-.341,y,.615,.141,.043,.012,'Oyster',.002)
rod((0.,-2.794,-.164),(0.,-2.794,1.019),.042,'RawPlank',12)
beam((.0,-2.791,1.01),(.091,-1.768,.705),(.067,.082),'Cane')
box((0.,-2.889,.044),(.081,.324,.616),'Indigo',.031,(-.116,0.,0.))
for z in [.279,.696]:board(0.,-2.693,z,.088,.297,.069,'Brass')
# Mooring line follows a moving ring on the bow. Bend in the middle under its own weight.
frame('MooringLine')
sweep([(0.,-i/32.,-.106*sin(pi*i/32.)) for i in range(33)],.018,'Rope',10,twist=True)

