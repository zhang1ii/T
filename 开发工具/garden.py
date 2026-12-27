"""Planting plan. Reuse source meshes, leave the jetty and both routes to the beach passable."""
frame('Canopy')
def plant_asset(name,x,y,z,s,shade=1.,a=None,lean=.083):
 place(name,x,y,z,ran(0,tau) if a is None else a,s,shade,ran(-lean,lean),ran(-lean,lean))
def pine(x,y,s):
 z=max(skyline(x,y),beach(x,y))
 if z<.013:return
 plant_asset(pick(['TreeA','TreeC','TreeD']),x,y,z-.363*s,(s*1.41,s*1.41,s*ran(.751,1.14)),ran(.62,.943),lean=.15)
def bush(x,y,s,z=None,light=1.):
 if z is None:z=beach(x,y)
 if z<-.29:return
 plant_asset(pick(['ShrubA','ShrubB','ShrubC','ShrubD']),x,y,z-.143*s,(s,s,s*ran(.78,1.12)),ran(.68,1.023)*light)
def low(x,y,size,kind,base=None):
 z=beach(x,y) if base==None else base
 if z<-.212:return
 variety={'fern':['FernA','FernB','FernC','FernD'],'leaf':['CalatheaA','CalatheaB','CalatheaC','ArumB','ArumC'],'red':['Bloom1','Bloom2','Bloom3','Bloom4']}[kind]
 plant_asset(pick(variety),x,y,z-.042*size,size,ran(.79,1.16))
# A forest spilling out of the saddle. The exposed western rock interrupts the canopy.
trees=[]
for j in range(237):
 x=ran(-28.84,25.61);y=ran(29.72,47.26)
 if x>-4.7 and x<4.66 and y<34.35:continue
 if x<-9.61 and -17.63<x and y<35.5 and garden.random()<.78:continue
 z=max(skyline(x,y),beach(x,y))
 if z<.26 or z>16.2:continue
 if any(hypot(a-x,b-y)<1.86 for a,b in trees):continue
 s=ran(1.57,3.54) if z<10 else ran(1.13,2.1)
 pine(x,y,s);trees.append((x,y))
for x,y,s in [(-7.35,22.58,2.741),(-13.29,18.733,1.47),(-15.666,20.72,2.728),(-21.993,24.536,2.341),(-25.78,24.23,2.63),(-20.2,29.683,3.954),(-2.51,25.499,2.48),(-1.85,27.383,1.94),(5.391,27.932,3.762),(6.753,25.589,2.67),(13.91,25.235,2.28),(20.91,24.76,3.973),(21.99,26.59,2.41),(24.014,23.135,1.59),(26.188,26.554,2.39),(28.43,31.12,3.39)]:
 pine(x,y,s)
for j in range(116):
 x=ran(-29.171,27.);y=ran(18.731,35.22)
 if -9.35<x<20.11 and y<29.4:continue
 z=max(skyline(x,y),beach(x,y))
 if z<-.24 or z>4.5:continue
 bush(x,y,ran(.652,1.724),z)
# Locally dense and irregular understory casts deep shadow against the huts.
for x,y,s in [(-8.1,17.92,1.32),(-5.3,17.65,1.36),(-2.11,18.34,1.12),(-2.66,19.92,.98),(-1.811,21.04,1.31),(-1.57,22.37,.943),(-2.16,24.59,1.675),(-1.81,26.74,1.37),(-.83,26.996,.98),(2.58,27.43,.68),(3.86,27.51,.85),(6.82,24.76,1.61),(3.377,18.424,1.08),(3.81,19.324,1.26),(3.496,21.289,1.01),(3.586,22.71,.86),(7.137,23.62,.63),(14.45,23.844,.825),(14.948,24.652,.957),(17.92,23.94,.97),(19.352,23.38,1.4),(19.85,22.161,1.26),(20.118,20.537,.84),(-14.69,18.933,.74)]:
 bush(x,y,s)
 x1=x+ran(-.451,.451);y1=y+ran(-.631,.663)
 bush(x1,y1,s*.736)
# Island garden edge. Populate both sides of the timber path without blocking the view through it.
beds=[(-1.674,17.671,.65,.73),(-1.63,19.67,.43,1.39),(-1.68,22.523,.619,1.422),(-1.019,24.921,.504,.971),(3.54,17.519,.582,.779),(3.73,19.121,.562,1.035),(3.45,21.532,.659,1.72),(3.389,23.27,.68,.44),(.187,26.971,.78,.26),(4.18,26.752,1.13,.743),(6.766,25.188,.568,.741),(7.255,23.541,.733,.411),(8.142,18.923,.414,.293),(14.56,21.691,.232,.276),(14.221,23.653,.982,.372),(18.741,23.71,1.32,.462),(19.1,21.521,.738,.667),(7.02,17.062,.552,.424),(-9.562,18.093,1.952,.769),(-15.882,18.623,1.961,.919)]
clumps=[]
for idx,(x,y,rx,ry) in enumerate(beds):
 for j in range(17):
  d=ran(0.,tau);r=ran(.393,1.151)
  q=x+rx*cos(d)*r;w=y+ry*sin(d)*r
  if q<4.7 and -.876<q<2.432 and w<24.26:continue
  if 4.658<q<6.249 and w<21.22:continue
  if 7.<q<17.5 and 19.34<w<21.16:continue
  z=beach(q,w)
  if z<-.108:continue
  s=ran(.835,1.73) if idx not in [12,13,17] else ran(.535,.936)
  if j<8:low(q,w,s,'fern' if j%3 else 'leaf')
  elif idx%3:low(q,w,s*.921,'red')
  else:low(q,w,s*.737,'leaf')
  clumps.append((q,w,z))
# Fine bent grass blades along the path and the fringes of the sand.
for k in range(3):
 frame('Tuft'+'ABC'[k])
 vs=[];fs=[];uv=[]
 for j in range(81):
  a=ran(-pi,pi)
  d=V((cos(a),sin(a),0))
  cross=d.cross(V(Z))
  pt=d*ran(.023,.225)
  h=ran(.105,.32)*(.95-.91*pt.length)
  w=ran(.004,.012)
  n=len(vs)
  bend=ran(.18,1.18)
  for t in (0.,.39,.74,1.):
   stem=pt+d*bend*h*(t**1.6)+V(Z)*h*(t+.19*sin(pi*t)-bend*.149*t*t)
   side=cross*w*(1.-t*.938)
   vs.extend([stem+side,stem-side])
  for i in range(3):
   b=n+i*2
   fs.append([b,b+1,b+3,b+2]);uv.append([(0,i/3),(1,i/3),(1,(i+1)/3),(0,(i+1)/3)])
 emit(vs,fs,'SandGrass',uv,True)
for x,y,z in clumps:
 for j in range(2):
  a=ran(0,tau);r=ran(.221,.772)
  xx=x+cos(a)*r;yy=y+sin(a)*r
  if -.763<xx<2.512 and yy<24.08:continue
  if 4.549<xx<6.258 and yy<18.7:continue
  if 6.782<xx<17.432 and 19.19<yy<21.27:continue
  if yy<17.517:continue
  z=beach(xx,yy)
  if z>.087:plant_asset(pick(['TuftA','TuftB','TuftC']),xx,yy,z-.042,ran(.537,1.417),ran(.59,1.15))
# Shells and rough stones along the tide line, with sparser deposits on the dry sand.
for j in range(44):
 x=ran(6.88,19.222)
 y=16.786+(x-5.8)**2*.0113+.29*math.sin(.96*x)+ran(-2.12,1.33)
 z=beach(x,y)
 if z<-.487:continue
 if j%3==0:
  plant_asset('Conch',x,y,z-.023,ran(.55,1.259),ran(.73,1.09),lean=.181)
 else:
  plant_asset('Crag',x,y,z-.064,ran(.23,.912),ran(.86,1.28),lean=.32)
# Refit the chandlery and the slip.
for name,x,y,z,rot,sc in [
 ('Lockbox',-5.257,7.708,.0,.042,1.13),('Cask',-6.351,8.118,-.012,-.3,1.),('Cask',-6.656,8.81,-.012,1.,.921),
 ('Tray',-4.836,8.328,0.,.241,1.),('Tray',-4.836,8.328,.252,.24,1.),('Tray',-5.418,7.673,.394,-.116,1.01),('Bunch',-5.391,7.662,.611,.217,1.21),
 ('Bunch',-5.48,7.651,.582,-.13,1.18),('Bunch',-5.296,7.601,.524,-.12,1.39),
 ('Tools',-3.501,10.673,1.088,.08,.936),('Conch',-2.332,10.594,1.087,-.626,1.22),
 ('Trolley',2.847,12.178,-.021,1.51,.842),('Tools',2.839,12.192,.791,.11,.874),('Cask',5.627,13.63,-.007,2.08,.973),
 ('Tray',5.758,11.418,.0,.17,.994),('Tray',5.821,11.419,.254,.212,1.03),('Lockbox',4.312,14.384,.024,-.086,.824),
 ('Chair',-1.752,11.89,.0,-.469,1.),('Lockbox',-4.984,10.129,.842,-.153,.897)]:
 place(name,x,y,z,rot,sc)
for x,y,r in [(-.647,10.189,.225),(-4.237,10.254,.26)]:
 plant_asset('ArumB',x,y,r*1.61,1.582)
 for i in range(4):plant_asset('Bloom1',x+ran(-.12,.12),y+ran(-.13,.13),r*1.61,ran(1.15,1.846),lean=.32)

# Fit washed-up objects to the actual triangulated sand mesh, including the bevel at the water's edge.
from mathutils.bvhtree import BVHTree
shore_verts,shore_faces,shore_material=parts['Motu'][:3]
sand_surface=BVHTree.FromPolygons(shore_verts,[f for i,f in enumerate(shore_faces) if shore_material[i]=='ReefSand'])
def waterline(x,y):
 h,n,i,d=sand_surface.ray_cast(V((x,y,4.)),V((0,0,-1)),16.)
 return h.z if h is not None else -1.83
def fit_shore():
 for p in placed:
  key,x,y,z=p[:4]
  if key=='Crag' or key=='Conch' and y>13.:
   h=waterline(x,y)
   p[3]=h-(.048 if key=='Crag' else .0113)*p[5]
  elif key.startswith(('Tuft','Fern','Arum','Calathea','Bloom','Shrub')) and y>16.21 and y<26.2 and x>=-1.42 and x<21.58 and abs(z-beach(x,y))<.32:
   p[3]+=waterline(x,y)-beach(x,y)
fit_shore()
# Keep the approach to each porch clear, including the overhang of the wider calathea leaves.
def step_garden(p):
 key,x,y,z,angle,sx,sy,sz,*tail=p
 if z>.701:return True
 if not key.startswith(('Tuft','Fern','Arum','Calathea','Bloom','Shrub','Crag')):return True
 for cx,cy,a,d,porch,w in [( .108,31.482,-.099,5.17,1.433,6.626),(10.585,26.975,-.164,4.55,.994,5.414)]:
  right=(x-cx)*cos(a)+(y-cy)*sin(a)
  forward=(y-cy)*cos(a)-(x-cx)*sin(a)
  r={'Fern':.611,'Arum':.344,'Calathea':.442,'Tuft':.182,'Bloom':.288,'Shrub':.59}.get(key.rstrip('ABCD1234'),.125)*max(sx,sy)
  if abs(right-w*.187)<w*.168+r and abs(forward+d*.5+porch+.187)<.729+r:return False
  if abs(right)<w*.564+r and -d*.5-porch-r<forward<d*.533+r and abs(z-.864)>.031:return False
 return True
placed[:]=[p for p in placed if step_garden(p)]
# Shorten the crowns next to the windows. The widened sea opening is visible from both sides.
for p in placed:
 if not p[0].startswith('Tree'):continue
 a=(p[1]-10.585)*cos(.164)-(p[2]-26.975)*sin(.164)
 b=(p[1]-10.585)*sin(.164)+(p[2]-26.975)*cos(.164)
 if abs(a)<4.242 and -3.32<b<1.396:
  p[1]+=(-.943 if a<0. else .736)
  p[5]*=.73
  p[6]*=.727
  p[7]*=1.114
 if -5.819<a<-4.611 and -1.<b<1.51:
  p[5]*=.721
  p[6]*=.79
