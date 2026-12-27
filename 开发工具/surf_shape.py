"""Build the south bay longboard, surfer and marker floats. Local metres, nose toward -Z.
Run with Blender --background --factory-startup --python surf_shape.py.
Uses the original deckhand script's millimetre loft and stitching helpers.
"""
from pathlib import Path
import runpy
src=Path(__file__).with_name('grip.py').read_text(encoding='utf-8-sig')
helpers,marker,_=src.partition('# Rolled waxed')
if not marker:raise RuntimeError("Cannot find the end of the mesh helper section in grip.py")
exec(helpers)
def mat(k,hexcolor,finish):
 m=bpy.data.materials.new(k)
 m.diffuse_color=tuple((n/255.)**2.2 for n in bytes.fromhex(hexcolor))+(1.,)
 m.use_nodes=True
 sh=m.node_tree.nodes.get('Principled BSDF')
 sh.inputs['Base Color'].default_value=m.diffuse_color
 sh.inputs['Roughness'].default_value=finish
 mats[k]=m
for k,h in dict(Rash='ed5026',Fold='bd321c',Sand='fff2c9',Trim='ffc44f',Teal='123b50',
                Lagoon='167385',Jet='172630',Hair='291b1a',Lock='442927',Wood='b57343',
                SurfBlue='0c536c',SeaGlass='15a9ae',Lacquer='ec4725',Pearl='ffedbf',Sun='ffb126',
                Skin='ba724e',Lips='8d4735',Nails='dc9674',Ear='a4533b',Lens='13434f',Foam='f9fcdf').items():
 mat(k,h,.34 if k in ['SurfBlue','SeaGlass','Lacquer','Pearl','Sun','Lens'] else .66)
def oval(p,r,k,n=24,b=13,turn=None):
 rings=[]
 for i in range(b+1):
  a=pi*((i+.002)/(b+.004)-.5)
  ring=[]
  for j in range(n):
   angle=tau*j/n
   q=V((r[0]*cos(a)*cos(angle),r[1]*sin(a),r[2]*cos(a)*sin(angle)))
   ring.append(V(p)+(turn@q if turn else q))
  rings.append(ring)
 loft(rings,k)
def loop(r,x,y,z,k,w):
 wire([(x+r*cos(i*tau/64),y+r*sin(i*tau/64),z) for i in range(65)],w,k,7)
def seamline(p,q,w,k):
 wire([p,q],w,k,8,(1,0,0) if abs(p[2]-q[2])>abs(p[0]-q[0]) else (0,0,1))
part='Jersey'
horizontal([(0,-96,0,118,98),(0,-67,3,169,116),(0,-22,4,170,119),(0,22,0,158,108),(0,68,0,144,102)],'Teal',.026)
horizontal([(0,12,4,152,106),(0,23,4,169,118),(0,57,4,166,123),(0,69,5,161,119),
 (0,85,6,167,121),(0,104,3,159,118),(0,133,2,151,111),(0,177,0,150,107),
 (0,226,0,170,116),(0,288,-3,190,123),(0,334,-6,202,119),(0,372,-5,209,115),
 (0,401,-2,201,106),(0,423,3,187,97),(0,446,5,146,86),(0,460,6,115,76),(0,474,4,73,62)],'Rash',.034)
horizontal([(0,454,5,90,71),(0,466,5,86,70),(0,478,4,73,65),(0,483,4,68,58)],'Teal')
horizontal([(0,466,4,62,60),(0,503,0,56,56),(0,561,-10,54,51)],'Skin')
for y in [34,44]:strap(0,y,4,170,125,2,'Sand',1.)
for s in [-1,1]:
 wire([(s*x,y,z) for x,y,z in [(182,252,0),(194,312,18),(183,390,54),(116,445,64),(79,462,38)]],3,'Fold')
 wire([(s*x,y,z) for x,y,z in [(153,182,14),(166,209,1),(178,246,11),(171,267,65)]],2.2,'Sand')
# Printed sunset and rolling lines, on the rounded back of the rash guard.
def panel_point(x,y,d=0):
 return (x,y,123-.00141*x*x-.00097*(y-267)**2+d)
def panel_line(pts,r,k,d=0):
 wire([panel_point(x,y,d) for x,y in pts],r,k,7)
panel_line([(89*cos(i*tau/84),286+89*sin(i*tau/84)) for i in range(85)],4,'Sand',2.)
panel_line([(44*cos(i*pi/30),289+44*sin(i*pi/30)) for i in range(31)],7,'Trim',2.)
for i in range(7):
 a=.24+i*(pi-.48)/6
 panel_line([(r*cos(a),289+r*sin(a)) for r in [58,71]],3.,'Sand',2.)
for j in range(3):
 w=67-j*9
 panel_line([(x,282-j*18+7*sin(x*.055)) for x in range(-w,w+1,3)],4.5,'Sand',3.)
oval((-68,325,-114),(30,30,3),'Sand')
oval((-68,325,-118),(17,17,3),'Sun')
part='Head'
# Origin at the base of the neck. Profile of chin, jaw, cheekbones and brow.
horizontal([(0,39,-65,17,27),(0,43,-53,39,48),(0,57,-40,56,62),(0,80,-26,67,76),
 (0,100,-17,74,90),(0,126,-11,80,98),(0,149,-8,81,96),(0,164,-7,83,98),
 (0,203,-5,82,92),(0,226,1,73,84),(0,246,1,54,62),(0,260,1,9,20)],'Skin',.003)
oval((0,122,-104),(12,24,11),'Skin')
oval((0,110,-114),(15,11,11),'Skin')
wire([(-23,86,-99),(-12,82,-104),(0,81,-105),(13,83,-104),(23,88,-99)],2.9,'Lips')
for s in [-1,1]:
 oval((s*79,123,0),(15,24,13),'Skin')
 oval((s*86,124,-10),(7,15,6),'Ear')
 rot=Matrix.Rotation(-.34*s,3,'Y')
 oval((s*36,147,-96),(37,24,6),'Jet',turn=rot)
 oval((s*36,148,-100),(32,19,5),'Lens',turn=rot)
 wire([(s*63,154,-88),(s*78,154,-66),(s*85,148,-20),(s*82,143,9)],3.7,'Jet')
 wire([(s*16,156,-106),(s*39,156,-105),(s*54,155,-99)],1.4,'Lagoon')
seamline((-11,150,-105),(11,150,-105),3.,'Jet')
# Dark, windblown locks below the cap.
oval((0,150,45),(82,79,63),'Hair')
for j in range(34):
 a=(j/33.-.5)*3.76
 x,z=sin(a),cos(a)
 y=74+39*abs(x)+rng.uniform(-16,12)
 cylinder([(x*64,171,z*83+12,18),(x*76,140,z*88+13,17),(x*86,y+19,z*91+13,12),
           (x*93-9,y,z*94+22,2)],'Lock' if j%4==0 else 'Hair',11)
horizontal([(0,165,1,91,108),(0,176,1,96,111),(0,205,2,92,110),(0,231,3,85,99),
 (0,254,3,68,82),(0,270,3,39,51),(0,275,3,4,8)],'Trim',.009)
horizontal([(0,165,1,93,109),(0,173,1,95,112),(0,180,1,96,112)],'Teal')
oval((0,275,3),(10,6,10),'Teal')
for a in [j*tau/6+.52 for j in range(6)]:
 wire([(rx*cos(a),y,rz*sin(a)+3) for rx,rz,y in [(96,112,179),(92,111,205),(86,100,231),(68,83,254),(39,52,270),(4,8,275)]],1.25,'Wood',7)
# Curved peak and its light piping.
def peak(a,t):
 x=87*sin(a)
 return (x,181-12*t-19*(x/86)**2,-37-72*cos(a)-t*(33+48*cos(a)))
for j in range(24):
 a=-1.38+2.76*j/24
 b=a+2.76/24
 mesh([peak(a,0),peak(a,1),peak(b,1),peak(b,0)],[(0,1,2,3)],'Teal')
wire([peak(-1.38+2.76*j/36,1) for j in range(37)],3,'Sand')
oval((0,213,-105),(22,22,4),'Sand')
oval((0,213,-109),(14,14,3),'Lacquer')
part='Sleeve'
horizontal([(0,61,0,12,19),(0,46,0,50,56),(0,16,0,73,82),(0,-36,0,77,81),(0,-102,0,67,69),
 (0,-144,0,65,68),(0,-178,0,68,68),(0,-189,0,64,65)],'Rash',.021)
for y in [-131,-150]:
 horizontal([(0,y,0,70,73),(0,y-10,0,70,73)],'Sand')
horizontal([(0,-175,0,69,70),(0,-190,0,68,68)],'Teal')
# A single strip of skin crosses each hinge. The two sides share the same elbow loops.
horizontal([(0,-162,0,56,57),(0,-192,0,58,60),(0,-224,1,50,53),(0,-246,1,48,49),
 (0,-262,1,45,47),(0,-275,2,44,46),(0,-288,3,45,47),(0,-301,2,46,47),
 (1,-316,1,50,49),(2,-330,0,52,52),(3,-365,0,48,49),(2,-412,0,43,44),
 (0,-454,0,36,38),(0,-515,0,28,31),(0,-538,0,27,29),(0,-554,0,26,28),(0,-570,0,23,24)],'Skin')
part='Fingers'
horizontal([(0,25,0,19,26),(0,3,0,23,29),(0,-26,0,24,41),(0,-57,0,20,44),(0,-82,0,14,40),(0,-93,0,11,30)],'Skin')
digit_start=[]
for i in range(4):
 digit_start.append(len(parts[part][0]))
 z=-30+i*20
 h=[81,87,79,65][i]
 t=z*1.58
 cylinder([(0,-72,z,10.9),(1,-89,z*1.1,10),(-2,-76-h*.56,z*1.31,8.9),(-10,-72-h*.85,t,8),(-18,-72-h,t,5),(-20,-76-h,t,1)],'Skin',11)
 oval((-6,-66-h,t),(2,7,4.8),'Nails',10,6)
digit_start.append(len(parts[part][0]))
cylinder([(-3,-24,-29,16),(-10,-42,-53,14),(-24,-58,-71,12),(-33,-72,-76,10),(-36,-77,-76,4)],'Skin',14)
part='Shorts'
horizontal([(0,61,0,57,75),(0,17,0,86,106),(0,-27,0,94,108),(0,-83,1,96,111),
 (0,-164,4,87,102),(0,-235,4,82,94),(0,-285,3,83,95),(0,-308,3,79,94)],'Teal',.038)
horizontal([(0,-269,3,85,97),(0,-278,3,86,98)],'Lagoon')
horizontal([(0,-289,3,86,99),(0,-303,3,85,99)],'Trim')
wire([(88,-5,2),(97,-72,4),(92,-156,7),(84,-245,6),(86,-280,6)],3,'Lagoon')
horizontal([(0,-261,0,70,81),(0,-316,1,70,76),(0,-356,1,65,67),(0,-379,0,61,65),
 (0,-398,-2,59,63),(0,-411,-3,58,62),(0,-424,-3,59,63),(0,-437,-1,57,60),
 (0,-450,3,54,57),(0,-470,9,53,56),(0,-513,13,60,66),(0,-558,16,61,68),
 (0,-608,12,53,55),(0,-658,8,41,44),(0,-713,4,32,37),(0,-791,0,31,36),
 (0,-812,0,35,36),(0,-829,0,37,36),(0,-845,0,32,33)],'Skin')
part='Ankle'
horizontal([(0,-317,2,38,42),(0,-323,2,41,43),(0,-372,1,42,42),(0,-378,0,40,42)],'Jet')
horizontal([(0,-341,1,42,44),(0,-350,1,43,45)],'Sun')
part='Foot'
horizontal([(0,4,-52,28,98),(0,8,-62,44,121),(0,19,-63,49,125),(0,30,-57,49,113),
 (0,45,-36,43,90),(0,60,-14,36,59),(0,74,0,35,39),(0,93,0,30,29)],'Skin')
for j in range(5):
 x=-40+j*20
 z=-183+j*j*1.6
 oval((x,15,z),(12.2-j*.94,11.8-j*.64,26-j*1.6),'Skin',16,8)
 oval((x,25-j*.61,z-7),(7-j*.77,1.4,9-j*.6),'Nails',12,6)


# A glassed 2.69 m longboard with the studio board's pinstripes, rocker and tapered rails.
part='Longboard'
def deck(t,x,side=1):
 width=311*pow(max(0.0001,sin(pi*(.031+.9688*t))),.416)*(.926+.12*t)
 rise=155*t**5+76*(1-t)**4
 deep=(.324+.676*pow(max(0,sin(pi*t)),.53))*(.26+.74*sqrt(max(0,1-x*x)))
 return (x*width,rise+side*53*deep,(.5-t)*2686)
xs=[-1.,-.992,-.963,-.923,-.864,-.606,-.577,-.486,-.429,-.091,-.062,-.014,.014,.062,.091,.429,.486,.577,.606,.864,.923,.963,.992,1.]
for k in range(96):
 a=k/96.
 b=(k+1)/96.
 for s in [1,-1]:
  mesh([deck(a,s,1),deck(a,s,-1),deck(b,s,-1),deck(b,s,1)],[(0,1,2,3)],'Wood')
  for l,r in zip(xs,xs[1:]):
   x=abs((l+r)*.5)
   col='Pearl'
   if x>.96:col='Wood'
   elif x>.923:col='Lacquer'
   elif x>.864:col='Pearl'
   elif x>.606:col='SurfBlue'
   elif x>.577:col='SeaGlass'
   elif x>.486:col='Lacquer'
   elif x>.429:col='Pearl'
   elif x<.014:col='Wood'
   elif x<.062:col='Sun'
   elif x<.091:col='SurfBlue'
   if k in [9,11,12,13,79,80,81,82,86] and x<.925:col='Lacquer'
   if k in [8,10,14,78,83,85,87] and x<.925:col='Pearl'
   if k<8 or k>=88:col='Lacquer' if x<.925 else col
   mesh([deck(a,l,s),deck(b,l,s),deck(b,r,s),deck(a,r,s)],[(0,1,2,3)],col)
for t in [0.,1.]:
 for l,r in zip(xs,xs[1:]):
  mesh([deck(t,l,-1),deck(t,l,1),deck(t,r,1),deck(t,r,-1)],[(0,1,2,3)],'Wood')
# Laminated fins, leash plug and circular sun stamp.
for x in [-137,0,137]:
 z=898 if x else 1028
 l=1. if x==0 else .64
 horizontal([(x,-3,z,12,131*l),(x,-51*l,z+10,10,113*l),(x,-103*l,z+32,9,87*l),
             (x,-160*l,z+71,7,53*l),(x,-184*l,z+108,5,26*l),(x,-188*l,z+112,2,10*l)],'SurfBlue',0.,24)
oval((0,77,1120),(21,7,21),'Jet')
def stamp(x,z,offset):
 t=.5-z/2686
 width=deck(t,1)[0]
 return (x,deck(t,x/width)[1]+offset,z)
for radius,k,h in [(102,'SurfBlue',1),(93,'Pearl',2),(76,'Sun',3)]:
 rings=[]
 for radial,lift in [(radius,-9),(radius,h),(.01,h)]:
  rings.append([stamp(radial*cos(i*tau/52),-662+radial*sin(i*tau/52),lift) for i in range(52)])
 loft(rings,k)
for j in range(3):
 wire([stamp(x,-652+j*15+7*sin(x*.06),4) for x in range(-63,64,4)],4.2,'SurfBlue',7,(0,1,0))
# Soft rounded marker, white mast, rope collar. The pennant is animated in the game.
part='Float'
horizontal([(0,-244,0,90,90),(0,-139,0,213,213),(0,-16,0,241,241),(0,126,0,222,222),
 (0,229,0,173,173),(0,267,0,118,118)],'Lacquer',0.,28)
horizontal([(0,74,0,234,234),(0,152,0,216,216)],'Pearl',0.,28)
strap(0,24,0,241,241,12,'SurfBlue')
horizontal([(0,240,0,99,99),(0,283,0,93,93),(0,302,0,51,51)],'SurfBlue',0.,24)
horizontal([(0,291,0,22,22),(0,1561,0,16,16)],'Pearl',0.,12)
for y in [350,463,576]:horizontal([(0,y,0,23,23),(0,y+43,0,23,23)],'Lacquer',0.,12)
oval((0,1553,0),(36,36,36),'Sun',12,8)
# Shared materials, with per-corner dye to keep the draw count down.
categories={'Skin':'Skin','Ear':'Skin','Lips':'Skin','Nails':'Skin','Lens':'Gloss'}
for tag in ['Sun','SurfBlue','Lacquer','Pearl','SeaGlass','Wood']:categories[tag]='Resin'
groups={}
for cat in ['Fabric','Skin','Gloss','Resin']:
 m=bpy.data.materials.new('Bay'+cat)
 m.use_nodes=True
 m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1,1,1,1)
 groups[cat]=m
rigging=runpy.run_path(str(Path(__file__).with_name('surf_armature.py')))
skin=rigging['bind_geometry'](parts,digit_start)
for k,(vs,fs,ms) in parts.items():
 me=bpy.data.meshes.new(k)
 me.from_pydata(vs,[],fs)
 order=list(dict.fromkeys(ms))
 for key in order:me.materials.append(mats[key])
 for face,key in zip(me.polygons,ms):
  face.material_index=order.index(key)
  face.use_smooth=len(face.vertices)<5
 me.update()
 bm=bmesh.new()
 bm.from_mesh(me)
 if k=='Longboard':
  # Share the vertices of the laminate panels before calculating outward normals.
  bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001)
 bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
 bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
 bm.to_mesh(me)
 bm.free()
 me.update()
 dye=me.color_attributes.new(name='Pigment',type='BYTE_COLOR',domain='CORNER')
 mapping=list(dict.fromkeys([categories.get(key,'Fabric') for key in order]))
 for f in me.polygons:
  key=order[f.material_index]
  for i in f.loop_indices:dye.data[i].color=mats[key].diffuse_color
  f.material_index=mapping.index(categories.get(key,'Fabric'))
 for j,cat in enumerate(mapping):me.materials[j]=groups[cat]
 while len(me.materials)>len(mapping):me.materials.pop(index=len(me.materials)-1)
 me.update()
 obj=bpy.data.objects.new(k,me)
 bpy.context.collection.objects.link(obj)
 print(k,len(vs),len(fs))
rig=rigging['make_skeleton'](bpy.data.objects['Surfer'],skin)
actions=rigging['animate'](rig)
bpy.ops.export_scene.gltf(filepath=str(root/'assets'/'south_break.glb'),export_format='GLB',export_yup=True,
                          export_materials='EXPORT',export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_cameras=False,
                          export_skins=True,export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True,
                          export_frame_range=False,export_anim_slide_to_zero=True,export_rest_position_armature=True)
rigging['studio'](rig)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/'美术源文件'/'SouthBreak.blend'),compress=True)
