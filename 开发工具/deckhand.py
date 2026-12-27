"""First-person articulated deckhand. Joints and garment dimensions are in millimetres."""
from pathlib import Path
src=Path(__file__).with_name('grip.py').read_text(encoding="utf-8-sig")
exec(src.split("# Rolled waxed")[0])
def tint(k,h):
 m=bpy.data.materials.new(k)
 rgba=tuple((x/255)**2.2 for x in bytes.fromhex(h))+(1.,)
 m.diffuse_color=rgba
 m.use_nodes=True
 sh=m.node_tree.nodes.get('Principled BSDF')
 sh.inputs['Base Color'].default_value=rgba
 sh.inputs['Roughness'].default_value=.58
 mats[k]=m
for k,h in {'Denim':'475158','Sea':'284353','Salt':'d6bc8a','Oak':'9d6243','Skin':'ab6746','Palm':'d59470','Leaf':'415247','Tab':'d49b50','Face':'102536','Lume':'e2dcbd','Steel':'aab7bf','Flax':'ece0bd','Tread':'846041','Toe':'85523a','Gum':'caae7b','Blue':'264657','Bag':'516158','Navy':'153647'}.items():tint(k,h)
def oval(p,r,k,n=24,b=11,rot=None):
 loops=[]
 for i in range(b+1):
  a=-pi/2+.001+(pi-.002)*i/b
  vs=[]
  for j in range(n):
   t=tau*j/n
   q=V((r[0]*cos(a)*cos(t),r[1]*sin(a),r[2]*cos(a)*sin(t)))
   if rot is not None:q=rot@q
   vs.append(V(p)+q)
  loops.append(vs)
 loft(loops,k)
def slab(p,sz,k,r=2,rot=None):
 bm=bmesh.new()
 bmesh.ops.create_cube(bm,size=1)
 for q in bm.verts:q.co=V([q.co[i]*sz[i] for i in range(3)])
 if r:bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(min(sz)*.44,r),segments=3,affect='EDGES')
 bm.verts.index_update()
 mesh([V(p)+(rot@q.co if rot else q.co) for q in bm.verts],[[v.index for v in f.verts] for f in bm.faces],k)
 bm.free()
def tube(p,q,r,k,n=20):
 a=V(q)-V(p)
 wire([p,q],r,k,n,(0,1,0) if abs(a.z)>abs(a.y) else (0,0,1))
def discz(x,y,z,r,h,k,n=36):
 tube((x,y,z-h/2),(x,y,z+h/2),r,k,n)
def cuff(p,y,rx,rz,r,k):
 strap(p[0],y,p[1],rx,rz,r,k,.3)
part="Jacket"
horizontal([(0,-105,2,134,94),(0,-89,4,162,112),(0,-22,5,157,113),(0,12,2,152,109),(0,55,2,151,108)],"Denim",.037)
horizontal([(0,3,1,156,111),(0,38,1,155,111)],"Grain",.017)
slab((0,21,-113),(64,35,9),'Rim',5)
slab((0,21,-119),(45,24,4),'Grain',3)
for s in [-1,1]:
 slab((s*78,17,-97),(23,52,10),'Denim',3,Matrix.Rotation(-s*.42,3,'Y'))
horizontal([(0,34,4,161,116),(0,48,4,160,119),(0,70,6,170,125),(0,83,4,156,116),(0,96,0,167,119),(0,119,1,164,119),(0,146,4,155,116),(0,182,4,157,118),(0,229,4,175,124),(0,275,4,183,121),(0,322,5,188,119),(0,386,5,196,104),(0,426,12,183,91),(0,453,12,149,82),(0,487,11,101,63)],"Sea",.053)
horizontal([(0,40,4,162,123),(0,60,4,163,122)],'Blue',.019)
for j in range(2):
 strap(0,47+j*6,4,162,123,1.3,'Salt')
for x in [-8,8]:
 wire([(x,60,-122),(x,130,-120),(x,182,-116),(x,292,-123),(x,380,-103),(x,439,-82)],4,'Navy')
for j in range(47):
 y=j*6+63
 slab((0,y,-123-2*cos(y*.027)),(8,3,3),'Rim',.7)
# Thigh and shin are authored around the hip and knee pivots.
part='Thigh'
horizontal([(0,49,0,64,69),(0,16,0,86,103),(0,-15,1,91,107),(0,-81,-1,90,105),(0,-111,-2,88,102),(0,-128,-3,91,103),(0,-178,-4,88,94),(0,-201,-5,84,89),(0,-274,-7,79,82),(0,-301,-6,75,77),(0,-325,-6,77,80),(0,-359,-5,71,72),(0,-380,-1,69,69),(0,-404,0,67,68),(0,-426,-2,61,63),(0,-443,-3,51,55),(0,-457,-2,36,39),(0,-465,0,18,22),(0,-467,0,6,7)],'Denim',.051)
wire([(84,-38,0),(90,-111,1),(87,-218,0),(76,-295,0),(72,-364,4)],2.3,'Bag')
slab((75,-184,-29),(20,141,104),'Bag',9,Matrix.Rotation(.348,3,'Y'))
slab((83,-143,-28),(26,58,115),'Leaf',6,Matrix.Rotation(.348,3,'Y'))
slab((87,-149,-58),(12,26,17),'Tab',3)
seam([(95,-114,-1),(97,-163,-3),(91,-229,-3)],.85,'Wax',6.)
part='Shin'
horizontal([(0,66,2,5,6),(0,63,2,21,24),(0,55,2,37,42),(0,42,3,53,56),(0,27,3,63,68),(0,8,2,68,74),(0,0,2,70,76),(0,-32,7,70,75),(0,-56,8,66,70),(0,-118,6,68,72),(0,-163,8,67,71),(0,-206,9,65,68),(0,-252,7,59,61),(0,-270,6,62,64),(0,-299,1,58,60),(0,-311,1,59,57),(0,-332,3,58,55),(0,-347,2,51,53),(0,-402,0,45,46)],'Denim',.061)
for j in range(2):
 horizontal([(0,-301-27*j,3,61,62),(0,-305-27*j,3,63,65),(0,-326-27*j,2,62,64),(0,-332-27*j,1,57,59)],'Blue',.048)
 strap(0,-324-27*j,2,62,64,1.7,'Bag',.52)
horizontal([(0,-349,0,43,43),(0,-409,0,43,41)],'Flax',.023)
for y in [-358,-366]:strap(0,y,0,44,43,2,'Navy')

# Boat shoes with a flexible sole, hide tongue, brass eyelets and tied laces.
part='DeckShoe'
def profile(x,y,z,rx,rz,a,f=1.):
 return (x+cos(a)*rx*(1.-.071*sin(a)+.061*sin(a*3.))*f-.079*rx*max(0,-sin(a)),y,z+rz*sin(a)*f)
def shoe(rows,k):
 curves=[]
 for x,y,z,rx,rz in rows:
  curves.append([profile(x,y,z,rx,rz,tau*j/50) for j in range(50)])
 loft(curves,k)
shoe([(0,2,-59,53,138),(0,6,-59,57,143),(0,15,-59,58,144)],'Tread')
shoe([(0,12,-59,58,144),(0,16,-59,60,145),(0,27,-59,59,144),(0,30,-59,55,142)],'Gum')
shoe([(0,27,-59,55,142),(0,36,-59,57,143),(0,53,-59,56,139),(0,64,-58,54,130),(0,71,-50,52,115),(0,77,-27,50,91),(1,86,-6,50,70),(1,106,0,50,65),(0,115,3,46,61)],'Toe')
shoe([(0,93,0,52,70),(0,105,1,55,72),(0,112,3,53,68),(0,115,3,51,65),(0,108,3,47,63)],'Grain')
oval((-4,60,-125),(49,13,64),'Oak')
edge=[(-5+45*cos(t),67.+3*sin(t),-116+63*sin(t)) for t in [-pi+.24+(pi-.48)*j/38 for j in range(39)]]
wire(edge,2.4,'Oak')
seam(edge,.77,'Wax',4.5)
slab((0,84,-68),(47,11,101),'Grain',5,Matrix.Rotation(-.445,3,'X'))
for j in range(5):
 for s in [-1,1]:
  y=76+j*6.92
  z=-111+j*13.7
  x=s*(25-j*1.1)
  tube((x,y-4,z),(x,y+3,z),5,'Hem',13)
  if j<4:wire([(x,y+4,z),(s*2,y+7,z+5),(-x,y+10,z+13)],2.61,'Flax')
for s in [-1,1]:
 wire([(0,113,-53),(s*24,117,-36),(s*36,119,-48),(s*32,118,-56),(s*15,115,-58),(0,112,-51),(s*29,104,-68),(s*44,78,-85)],2.43,'Salt')
part='Upper'
horizontal([(0,49,0,40,47),(0,39,0,59,68),(0,17,0,73,80),(0,-26,1,79,85),(0,-84,2,75,79),(0,-98,1,70,72),(0,-138,1,72,76),(0,-173,0,65,66),(0,-189,0,63,64),(0,-225,0,55,55),(0,-239,0,48,48)],'Sea',.062)
horizontal([(0,-167,0,73,73),(0,-178,0,75,73),(0,-198,0,73,72),(0,-226,0,69,68),(0,-245,0,67,67),(0,-251,0,65,64)],'Cuff',.025)
strap(0,-219,0,71,70,2.8,'Hem',.35)
strap(0,-231,0,69,68,1.8,'Hem',.35)
strap(0,-248,0,65,65,2.8,'Blue',.35)
oval((0,-267,0),(56,65,56),'Skin')
part='Fore'
horizontal([(0,31,0,41,38),(0,18,0,47,43),(0,-3,0,51,51),(0,-43,0,55,53),(0,-74,1,54,51),(0,-119,-1,50,44),(0,-165,0,42,37),(0,-211,0,36,32),(0,-232,0,35,30),(0,-269,0,37,29),(0,-287,0,28,21)],'Skin',.007,48)
# Short sailing glove, nylon loop and salt-faded tab
horizontal([(0,-216,0,37,33),(0,-222,0,39,34),(0,-242,0,38,33),(0,-249,0,41,33),(0,-268,0,42,32),(0,-279,0,39,31)],'Grain',.017)
for y in [-219,-225]:strap(0,y,0,38,33,1.64,'Cord')
strap(0,-253,0,40,32,1.9,'Slate')
slab((24,-234,-25),(26,16,6),'Hide',2.,Matrix.Rotation(-.65,3,'Y'))
part='Watch'
horizontal([(0,-151,0,47,42),(0,-185,0,45,38)],'Navy',.011)
for s in [-1,1]:slab((0,-168+s*22,-41),(30,12,8),'Steel',3)
for z,r,h,k in [(-40,25,11,'Grain'),(-47,24,5,'Rim'),(-50,22,3,'Navy'),(-52,18,1,'Face')]:discz(0,-168,z,r,h,k)
for j in range(12):
 a=tau*j/12.
 slab((17*sin(a),-168+17*cos(a),-53),(1.6,4,.9),'Lume',.22,Matrix.Rotation(-a,3,'Z'))
wire([(0,-168,-53),(-9,-161,-53)],1.26,'Flax')
wire([(0,-168,-53),(7,-156,-53)],.94,'Lume')
wire([(-2,-168,-54),(14,-175,-54)],.5,'Cord')
discz(0,-168,-54,2.3,1.5,'Hem')

# Right hand in repose. Back of hand towards +X, thumb on the forward side.
part='Loose'
horizontal([(0,23,0,24,34),(0,4,0,26,37),(0,-13,-2,28,44),(0,-41,-3,25,48),(1,-66,-1,22,44),(2,-79,-2,19,40),(1,-88,0,15,36)],'Grain',.011)
oval((1,-43,-35),(25,33,23),'Hide')
wire([(21,-4,-12),(26,-31,-14),(22,-62,-14)],1.66,'Slate')
for i in range(4):
 z=-31+i*20
 y=-73+2*(i-1)**2
 h=[66,73,65,57][i]
 x=3-abs(i-1)*2
 p=V((x,y,z))
 q=V((x-8,y-h*.51,z+2))
 t=V((x-24,y-h*.91,z+4))
 cylinder([(*p,11.86),(*q,10.45)],'Grain',24)
 cylinder([(*p.lerp(q,.88),10.18),(*q,10.14),(*q.lerp(t,.28),9.2),(*q.lerp(t,.68),8.36),(*t,7.6),(t.x-5,t.y-3,t.z,4.)],'Skin',22)
 oval(t,(7.7,7.4,8.1),'Thumb',18)
cylinder([(-3,-29,-38,16),(-7,-57,-54,15),(-14,-72,-59,13)],'Hide')
cylinder([(-14,-69,-59,13),(-22,-81,-63,12),(-33,-95,-61,9),(-36,-97,-61,4)],'Thumb')
# Grip the outside of a wheel of 44 mm section. The middle of the rim is the origin.
part='Fist'
cylinder([(22,-15,94,29,34),(18,-7,81,34,41),(13,-1,66,33,44),(3,0,55,31,45),(-12,1,42,29,46),(-24,1,33,21,44),(-34,1,18,16,42)],'Grain',32,guide=(0,1,0),rug=.021)
oval((9,4,59),(31,39,22),'Hide')
# Covered knuckles and short folds where the fingers clutch the rim
for i in range(4):
 y=31-20.2*i
 oval((-16,y,51.3),(19.6,11.7,14.4),'Deckhand')
 wire([(-32,y+4,53),(-24,y+6,63),(-9,y+6,63.4)],.82,'Slate',7)
for t in range(7):
 wire([(2+2*t,13-t*4.4,81),(9+2*t,9-t*4.4,81)],.79,'Grain',7)
wire([(-28,37,42),(-21,32,55),(-4,30,68),(11,28,75),(27,25,69)],1.69,'Slate')
seam([(-27,37,43),(-21,33,58),(-4,30,70),(11,28,77),(24,25,71)],.59,'Salt',3.3)
for j in range(4):
 y=32.4-j*21.6
 q=-.96*(j-1)**2
 r=11.6-.42*(j-1)**2
 cylinder([(-19,y,41+q,r+2),(-32,y,27,r+.7),(-36,y,12,r+.5),(-36,y,-4,r*.96),(-31,y,-17,r*.93)],'Grain',24,(0,1,0))
 cylinder([(-32,y,-12,r*.947),(-28,y,-20,r*.948),(-19,y,-28,r*.88),(-6,y,-32,r*.83),(9+q,y,-31,r*.782),(16+q,y,-29,r*.557),(18+q,y,-28,r*.256)],'Thumb',22,(0,1,0))
 wire([(-36.5,y+7,27),(-39.5,y+7,11),(-39.7,y+7,-7)],1.04,'Slate')
cylinder([(25,10,57,18),(33,29,46,19),(36,41,23,17),(28,50,5,14)],'Hide',28,guide=(1,0,0))
cylinder([(31,48,13,16),(28,51,5,16),(22,49,-2,15)],'Grain',26,guide=(1,0,0))
cylinder([(24,49,1,14),(15,53,-5,13),(4,54,-8,12),(-8,53,-8,11),(-16,53,-5,8),(-19,52,-4,4)],'Thumb',28)
oval((-4,54,1.3),(9.,7.4,1.8),'Nail',24)
for i in range(3):wire([(10+i*1.6,47,5.9),(10.7+i*1.6,51,6.1),(11+i*1.6,57,5.6)],.365,'Skinfold')
# Additional pinned page grip in the same asset. Its wrist cuff disappears past the lower frame edge.
part='PaperHand'
exec(src[src.index("# Rolled waxed"):])
cylinder([(1,10,14,12.3,12.2),(8,16,14,12.1,12.1),(15,21,13.4,12.4,11.9),(20.5,24.5,12,11.6,11.3),(27,28,11,11.9,10.7),(33,31.9,10,11.9,10.6),(39,35.6,9,10.5,9.3),(43,38.2,8.2,8.1,7.2),(46,40,7.9,4.4,4.9),(47.6,40.5,7.5,1.6,2.1)],'Thumb',38)
oval((33.6,32.1,19.65),(10.2,7.4,1.83),'Nail',28,12,Matrix.Rotation(.539,3,'Z')@Matrix.Rotation(.213,3,'Y'))
for i in range(2):wire([(23+i*2,16.3,20.8),(20+i*2,22,23.5),(16+i*2,27,22.95)],.275,'Skinfold')
layout={'DeckShoe':(.12,.0,0),'Shin':(.12,0,.524),'Thigh':(.12,0,.925),'Jacket':(0,0,.925),'Upper':(.205,0,1.313),'Fore':(.261,0,1.047),'Watch':(.261,0,1.047),'Loose':(.26,0,.782),'Fist':(.6,0,.91),'PaperHand':(-.54,0,.98)}
for k,(vs,fs,ms) in parts.items():
 me=bpy.data.meshes.new(k)
 me.from_pydata(vs,[],fs)
 order=list(dict.fromkeys(ms))
 for key in order:me.materials.append(mats[key])
 for face,key in zip(me.polygons,ms):
  face.material_index=order.index(key)
  face.use_smooth=len(face.vertices)<5
 me.update()
 bm=bmesh.new();bm.from_mesh(me)
 bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
 bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
 bm.to_mesh(me);bm.free();me.update()
 obj=bpy.data.objects.new(k,me)
 bpy.context.collection.objects.link(obj)
 print(k,len(vs),len(fs))
bpy.ops.export_scene.gltf(filepath=str(root/'assets'/'deckhand.glb'),export_format='GLB',export_yup=True,export_materials='EXPORT',export_cameras=False)
for obj in bpy.context.scene.objects:obj.location=layout[obj.name]
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'美术源文件'/'Deckhand.blend'),compress=True)

