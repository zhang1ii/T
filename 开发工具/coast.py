"""High volcanic shelf, wind-bent coconut palms and protective reef.
Executed in mana.py's Blender coordinate system: X east, Y inland, Z above the pier.
"""
import json
from mathutils.noise import noise as noise3d
from math import exp,hypot,floor,atan2
for k,tint in {'Peak':'504539','PalmWood':'795c37','LeafGold':'ae893d','Frond':'719646','Coco':'95813a','DryHusk':'86522b','Sprig':'639538','SandGrass':'94a453','Scree':'91836d','CloudForest':'466735'}.items():mat(k,tint)
garden=random.Random(938)
ran=garden.uniform
pick=garden.choice
placed=[]
def place(name,x,y,z,angle=0.,scale=1.,hue=1.,tx=0.,ty=0.):
 if not isinstance(scale,(tuple,list)):scale=(scale,scale,scale)
 placed.append([name]+[round(float(a),5) for a in [x,y,z,angle,*scale,hue,tx,ty]])
def randnoise(x,y,z=4.273):
 return noise3d(V((x,y,z)),noise_basis='PERLIN_NEW')
def sm(a,b,f):
 t=min(1.,max(.0,(f-a)/(b-a)))
 return t*t*(3.-2*t)
# A ridge with a windward saddle. Bulges and eroded vertical flutes follow its contours.
def skyline(x,y):
 wx=x+.81*randnoise(x*.19,y*.26,8.52)+.29*sin(2.12*y+.2*x)
 wy=y+.74*randnoise(.135*x,.137*y,2.52)+.27*sin(1.43*x+.32*y)
 rift=.0
 for a,b,W,D,H,expo in [(-14.6,36.64,11.31,9.19,19.37,2.3),(-7.3,39.6,11.58,10.64,14.01,2.7),(-19.1,34.2,9.08,7.15,10.2,1.8),(-22.8,36.32,7.36,9.48,6.91,2.1),(2.0,41.,15.,7.6,7.36,2.),(13.45,36.091,9.3,6.48,6.05,1.8),(19.67,34.502,6.25,4.52,4.8,2.2)]:
  q=hypot((wx-a)/W,(wy-b)/D)
  value=H*pow(max(0.,1.-pow(q,expo)),1.64)
  delta=abs(value-rift)
  rift=max(value,rift)+max(0.,1.-delta/1.82)**2*.36
 dist=hypot((x+3)/29.,(y-37.1)/11.5)
 foothill=max(.0,1.1-dist)*3.1
 edge=sm(26.65,32.,y)*sm(51.5,46.,y)
 edge*=sm(1.12,.93,dist)
 # Terraces of volcanic rock. Avoid straight strata and the silhouette of a smooth cone.
 block=.67*randnoise(.331*x,.49*y)+.544*randnoise(.719*x,.436*y,7.171)+.203*randnoise(x*1.611,y*1.75,2.323)
 top=rift+foothill
 weather=block*min(1.04,.343*top)+.242*sin(4.5*top+.65*x+.1*y)+.072*sin(12.37*top+.71*y)
 return (top+weather+.528)*edge-.51
def cliff():
 frame('Hills')
 vs=[];fs=[];uv=[]
 nx=244;ny=105
 for j in range(ny+1):
  for i in range(nx+1):
   x=-34.22+(i+ran(-.32,.32))*62.71/nx
   y=26.+(j+ran(-.34,.34))*24.68/ny
   p=(x,y,skyline(x,y))
   vs.append(p)
   if i*j:
    b=j*(nx+1)+i
    vs0=[b-nx-2,b-nx-1,b,b-1]
    fs.append(vs0)
    uv.append([(vs[v][0]*.15,vs[v][1]*.15) for v in vs0])
 emit(vs,fs,'Peak',uv,True)
cliff()
# The original path and the boat pier are left clear. Large rocks are embedded into the mesh.
for x,y,s,a in [(-20.37,30.,1.02,-.64),(-19.31,32.8,1.29,-.7),(-14.21,30.1,1.33,.08),(-9.635,33.172,.781,.069),(-5.43,35.6,.587,.19),(16.7,32.43,.843,.07),(21.881,33.118,.665,1.1),(-27.26,30.67,1.14,-1.31)]:
 place('Scarp',x,y,max(.01,skyline(x,y)-2.4*s),a,(s*1.14,s,s*1.67),.87,ran(-.16,.19))
# A stitched coastline of broken rock. Keep the inlet, sand cove and the navigation channel clear.
for j,(x0,y0,scale) in enumerate([(-10.92,16.98,.49),(-17.019,16.79,.87),(-22.9,19.05,1.21),(-26.93,19.94,1.52),(-30.,23.,1.12),(-33.9,27.,1.73),(-34.81,31.,1.07),(-29.,40.,1.86),(-22.,46.,1.77),(-11.,49.,1.426),(1.,50.,.85),(12.,48.,1.32),(22.,45.,1.2),(27.,42.,1.28),(32.,36.,1.26),(31.,29.,1.33),(27.,24.98,1.94),(22.03,20.87,.88),(20.,19.77,.5)]):
 for k in range(7):
  x=x0+ran(-2.39,2.39);y=y0+ran(-1.78,1.73)
  if x>0 and x<19.68 and y<24.:continue
  sc=scale*ran(.29,1.22)
  base=min(.16,beach(x,y),.038+.13*(y-22.9))
  place('Stone'+str(garden.randint(1,6)),x,y,max(-.69,base)-.415*sc,ran(-pi,pi),(sc*1.14,sc*.93,sc),ran(.64,1.09),ran(-.25,.25),ran(-.16,.16))
for x,y,s,ang in [(6.86,17.92,1.38,.47),(8.085,17.75,1.29,.2),(8.16,18.55,.93,.12),(14.6,21.51,2.79,1.23),(16.,22.49,.89,.52),(17.92,21.26,1.26,1.5),(19.96,19.91,1.38,.74),(.129,26.67,1.61,.71),(3.86,26.32,1.08,-1.329),(6.263,23.5,.84,.17),(-.949,24.047,.79,.15)]:
 z=beach(x,y)-.056
 place('Crag',x,y,z-.039*s,ang,s,1.,.04,-.03)
# Crown templates. Each leaflet curves and twists around its own midrib.
def crown(name,seed):
 frame(name)
 r=random.Random(seed)
 U=r.uniform
 up=V(Z)
 for j in range(21):
  angle=j*2.399963+U(-.107,.143)
  d=V((cos(angle),sin(angle),0))
  side=up.cross(d)
  t=j/20
  height=1.98-4.73*t
  length=(1.61+2.28*sin(t*2.71+.113))*U(.847,1.075)
  lift=U(.79,1.24)
  bend=U(-.52,.52)
  roll=U(-.27,.27)
  def spine(q):
   return up*(height*q+lift*(4.*q*(1.-q))-.37*q**4)+d*length*(1.343*q-.343*q*q)+side*bend*q*q
  dead=j>16 and r.random()<.66
  sweep([spine(i/11.) for i in range(12)],[.056*(1.-i/11.)**1.62+.006 for i in range(12)],'DryHusk' if dead else 'Coco',6)
  vs=[];fs=[];uv=[]
  base=U(.59,1.04)*(1. if j<12 else .78)
  n=r.randint(30,40)
  for sign in [-1,1]:
   for i in range(n):
    q=.121+.857*(i+U(-.15,.37))/n
    if r.random() < (.123 if dead else .039):continue
    wid=U(.022,.041)*(.51+.49*sin(pi*q)**.6)
    reach=(.043+sin(pi*q**.76)**.8*U(.523,.82))*min(length*.383,1.)
    forward=reach*(.187+1.23*q+U(-.06,.146))
    sag=reach*U(.59,1.56)
    cross=sign*roll+U(.16,.42)
    stem=spine(q);o=len(vs)
    # A herringbone, not a closed surface. Each strip has a tapered point and a little roll.
    for k in range(5):
     f=k*.25
     vec=stem+side*sign*reach*f+d*forward*f+up*(reach*cross*sin(f*pi*.96)-sag*f*f)
     tangent=(d+.24*up*cos(q*pi)+side*sign*(-q*.757)).normalized()
     w=wid*(1.-.83*f*f)
     vs.extend([vec-w*tangent,vec+w*tangent+up*wid*(.81-.95*f)])
     if k:
      b=o+k*2
      fs.append((b-2,b-1,b+1,b))
      uv.append([(0,f-.25),(1,f-.25),(1,f),(0,f)])
  emit(vs,fs,'LeafGold' if dead else 'Frond',uv,True,base)
 # Fruit, old sheaths and raised new spears under a cluster of leaves.
 for j in range(13):
  a=j*2.399
  d=V((cos(a),sin(a),0))
  p=d*U(.125,.375)-up*U(.036,.349)
  roundish(p,(.113,.124,.168),'Coco' if j%5 else 'DryHusk',(U(-.48,.46),U(-.58,.59),a),10,7)
  sweep([d*.028,d*.161+up*.16,d*.448+up*U(-.42,.253)],[.096,.072,.022],'DryHusk',6)
for i in range(3):crown('Palm'+'ABC'[i],23841+198*i)
frame('Canopy')
palms=[]
def coconut(x,y,z,h,a,size=1.,wind=None):
 p=V((x,y,z))
 up=V(Z)
 vec=V((cos(a),sin(a),0))
 tangent=up.cross(vec)
 bend=h*ran(.143,.42) if wind is None else wind
 width=ran(.124,.178)*min(1.17,h/6.4+.21)
 turn=ran(-.39,.38)
 path=[];rr=[]
 segs=int(4.27*h)
 for j in range(segs+1):
  f=j/segs
  path.append(p+up*h*f+vec*bend*(1.59*f-.59*f*f)+tangent*turn*sin(pi*f))
  rr.append(width*(1.035+.425*exp(-f*6.8)+.667*exp(-f*46)+.139*f**9+ran(-.03,.024)))
 sweep(path,rr,'PalmWood',16)
 if y<29.:
  for j in range(7):
   d=V((cos(j*2.39),sin(j*2.39),0))
   e=p+d*ran(.234,.47)
   sweep([p+up*.67,p+up*.31+d*.115,e-up*.132],[.061,.073,.028],'PalmWood',7)
 top=path[-1]
 s=ran(.76,1.08)*size
 place(pick(['PalmA','PalmB','PalmC']),*top,a,(s,s,s*ran(.88,1.02)),ran(.72,1.12),ran(-.151,.179),ran(-.19,.176))
 palms.append((x,y,h))
# A rhythmic shoreline: some crowns almost touch the water, others tower above the roofs.
for x,y,h,a,lean in [(-7.69,17.64,8.91,3.546,2.32),(-9.77,18.12,6.875,4.582,3.08),(-3.334,18.219,11.23,.73,1.6),(3.781,18.35,7.41,.84,2.14),(8.112,18.963,9.286,5.094,3.7),(14.557,21.645,6.82,5.57,3.38),(-17.68,22.69,9.221,4.32,4.02),(-21.515,23.64,6.626,2.426,2.),(20.461,22.771,11.63,.37,4.133),(21.9,23.626,7.05,4.451,3.851),(-1.78,22.492,9.31,4.07,2.11),(4.125,26.637,9.248,.886,2.49),(-24.6,22.4,8.23,3.61,4.6),(-25.58,23.8,6.03,3.89,6.213),(22.89,26.71,7.78,.41,2.57),(24.911,24.487,5.841,-.66,4.71)]:
 coconut(x,y,beach(x,y)-.194,h,a,wind=lean)
for j in range(38):
 x=ran(-27.,25.)
 y=ran(27.5,42.)
 z=max(beach(x,y),skyline(x,y))
 if z>5.3 or (y<34.3 and -3.72<x<3.96) or (y<30 and 6.<x<21.):continue
 if any(hypot(a-x,b-y)<2.57 for a,b,c in palms):continue
 coconut(x,y,z-.633,ran(4.93,11.48),ran(0,tau),.828)

