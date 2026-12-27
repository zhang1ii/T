"""Editable first-person sailing glove. All profile dimensions are in mm.
Local x is across the page, y points up, z comes out of the paper toward the reader.
The model is a left hand. Mirror it at the right edge in the game."""
import bpy, bmesh, math, random
from pathlib import Path
from math import sin,cos,pi,tau,sqrt
from mathutils import Vector as V, Matrix
root=Path(__file__).parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
rng=random.Random(301)
palette={'Cuff':'134051','Hem':'c99241','Grain':'272c32','Hide':'976034','Cord':'ed6b34','Thumb':'ca835a','Nail':'df9f83','Skinfold':'a36046','Wax':'dcba87','Slate':'4f574f','Rim':'8a9b97','Deckhand':'253540'}
mats={}
for k,h in palette.items():
 m=bpy.data.materials.new(k)
 rgb=tuple((x/255)**2.2 for x in bytes.fromhex(h))+(1.,)
 m.diffuse_color=rgb
 m.use_nodes=True
 sh=m.node_tree.nodes.get('Principled BSDF')
 sh.inputs['Base Color'].default_value=rgb
 sh.inputs['Roughness'].default_value=.68
 mats[k]=m
parts={}
part='LeftGrip'
def mesh(pts,faces,k):
 a,b,c=parts.setdefault(part,[[],[],[]])
 n=len(a)
 a.extend([(p[0]*.001,-p[2]*.001,p[1]*.001) for p in pts])
 b.extend([tuple(n+i for i in f) for f in faces])
 c.extend([k]*len(faces))
def loft(loops,k,close=True):
 n=len(loops[0])
 pts=[v for curve in loops for v in curve]
 fs=[]
 for i in range(len(loops)-1):
  for j in range(n):
   a=i*n+j;b=i*n+(j+1)%n
   fs.append((a,b,b+n,a+n))
 if close:
  fs+=[tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))]
 mesh(pts,fs,k)
def cylinder(rows,k,steps=24,guide=(0,0,1),rug=.0,close=True):
 # Build cross sections perpendicular to the local path.
 pts=[V(row[:3]) for row in rows]
 loops=[]
 for i,(p,row) in enumerate(zip(pts,rows)):
  t=(pts[min(len(pts)-1,i+1)]-pts[max(i-1,0)]).normalized()
  u=t.cross(V(guide)).normalized()
  if not u.length:u=t.cross(V((0,1,0))).normalized()
  v=u.cross(t)
  r=row[3];h=row[4] if len(row)>4 else r
  loop=[]
  for j in range(steps):
   a=tau*j/steps
   f=1.+rug*(.52*cos(7*a+.5*i)+.26*sin(11*a+i*.2)+.18*cos(9*a-i*.4))
   loop.append(p+(u*cos(a)*r+v*sin(a)*h)*f)
  loops.append(loop)
 loft(loops,k,close)
 return loops
def wire(path,r,k,n=8,guide=(0,0,1)):
 cylinder([(*v,r) for v in path],k,n,guide)
def seam(path,r=.42,k="Wax",spacing=3.12):
 for a,b in zip(path,path[1:]):
  a=V(a);b=V(b)
  n=max(1,round((b-a).length/spacing))
  for i in range(n):
   wire([a.lerp(b,(i+.073)/n),a.lerp(b,(i+.79)/n)],r,k,6)
def strap(x,y,z,rx,rz,r,k,wave=0.):
 wire([(x+rx*cos(a),y+wave*sin(3*a),z+rz*sin(a)) for a in [tau*i/64 for i in range(65)]],r,k,9,(0,1,0))
def horizontal(rows,k,rug=0.,n=44):
 loops=[]
 for j,(x,y,z,rx,rz) in enumerate(rows):
  loop=[]
  for i in range(n):
   a=tau*i/n
   f=1.+rug*(.32*sin(a*7+j*.8)+.53*cos(13*a-j*.33)+.15*sin(32*a))
   loop.append(V((x+cos(a)*rx*f,y+rug*10*sin(a*4+.623*j),z+sin(a)*rz*f)))
  loops.append(loop)
 loft(loops,k)
 return loops
# Rolled waxed jacket cuff and an elastic ribbed seal
horizontal([(-89,-216,29,44,37),(-72,-173,16,43,35),(-69,-155,12,45,36),(-63,-147,10,39,33),(-55,-133,7,44,36),(-58,-128,5,39,34),(-48,-117,4,43,34),(-46,-111,3,44,35),(-47,-106,2,38,33),(-43,-97,1,42,33),(-42,-91,1,37,30),(-41,-88,1,35,29)],'Cuff',.093)
horizontal([(-41,-95,1,36,29),(-40,-91,1,39,31),(-40,-87,1,38,31),(-39,-83,1,34,27)],'Hem',.032)
horizontal([(-39,-88,1,33,26),(-39,-80,1,34,27),(-39,-75,1,32,25),(-38,-73,1,30,24)],'Grain',.02)
for j in range(5):strap(-39,-85+j*2.15,1,33-j*.3,26-j*.14,.83,'Grain',.74)
# Glove heel and palm. Open space between the palm and raised thumb takes the paper.
horizontal([(-38,-78,0,29,23),(-36,-73,0,32,25),(-35,-60,0,29,22),(-32,-50,0,28,21),(-30,-44,-1,30,23),(-25,-33,-3,32,25),(-24,-21,-5,32,25),(-22,-7,-8,28,23),(-20,5,-11,25,20),(-20,20,-13,22,18),(-17,31,-13,14,12),(-16,35,-13,9,10)],'Grain',.019)
horizontal([(-36,-72,0,32,25),(-36,-69,0,33,26),(-35,-60,0,32,25),(-34,-52,0,31,24),(-33,-50,0,30,23)],'Deckhand',.021)
strap(-36,-69,0,32,25,1.3,'Cord',.39)
strap(-34,-53,0,30,23,1.05,'Slate',.39)
for i in range(4):
 x=-15.-i*4.2
 y=29.-i*16.
 z=-22.-i*.49
 endx=67.-(i-1)**2*6.
 cylinder([(x,y,z,10.2),(x+18,y+4,-21,10),(x+35,y+6,-23,10.1),(endx-13,y+8,-22,8.4),(endx-3,y+8,-21.9,7.36),(endx,y+8,-21.5,4.7),(endx+1,y+8,-21.35,1.)],'Grain',24)
# Reinforced thumb saddle, and the rolled binding at the finger opening.
cylinder([(-31,-39,8,15,12),(-27,-27,10,21,15),(-23,-19,11,21,15),(-18,-11,13,19,15),(-12,-4,14,17,14),(-6,3,15,15,14.4),(0,9,15,14.8,14),(6.1,14.1,15,13.8,13.4)],'Hide',40,rug=.021)
wire([(-46,-27,16),(-40,-16,20.7),(-34,-6,23.1),(-26,2,23.),(-20,8,23.),(-10,14,23.7),(-4,18,22.4)],1.26,'Grain')
seam([(-43,-31,19.5),(-40,-22,22.9),(-32,-12,24.3),(-25,-3,26.),(-19,3,26.8),(-12,10,25.9),(-6,14,25.9)])
cylinder([(2.56,11.02,15,14.65,14.65),(4.59,12.61,15,15,14.55),(6.83,14.42,15,14.84,14.27),(7.81,15.46,15,13.77,13.33)],'Grain',40,rug=.024)
cylinder([(1.46,10.14,15,14.92,14.73),(2.64,11.1,15,14.88,14.76)],'Cord',40)

