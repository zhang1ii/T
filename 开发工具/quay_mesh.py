import bpy,bmesh,math,random,os
from pathlib import Path
from math import sin,cos,pi,tau,atan2,sqrt
from mathutils import Vector as V, Euler, Matrix as M
rng=random.Random(137)
u=rng.uniform
root=Path(__file__).parents[1]
out=root/'美术源文件'
assets=root/'assets'
bpy.ops.wm.read_factory_settings(use_empty=True)
mats={}
def mat(k,h):
 m=bpy.data.materials.new(k)
 rgb=tuple((i/255)**2.2 for i in bytes.fromhex(h))+(1,)
 m.use_nodes=True
 bs=m.node_tree.nodes.get('Principled BSDF')
 bs.inputs['Base Color'].default_value=rgb
 bs.inputs['Roughness'].default_value=.65
 m.diffuse_color=rgb
 m.roughness=.69
 mats[k]=m
for k,h in dict(Deck='a8947e',Oak='a87e54',Spar='815d3e',Timber='735340',Pitch='392c29',Rope='c7a576',Line='ced3b7',Iron='655952',Nails='53453a',Black='181d22',Zinc='adb6b4',Brass='bc8141',Buoy='d94516',Chalk='e0dcc5',Paint='156a70',Faded='568784',Rubber='1d242a',Stripe='cf5122',Glass='203434',Led='ffaa3c',Signal='dc4516',Canvas='ddcfad',Stencil='e8dbae',Lamp='e3e1cf',Burner='7a593a',Flame='ffc344').items():mat(k,h)
parts={}
group='Hull'
global_pos=V((0,0,0));global_R=M.Identity(3)
def frame(name,p=(0,0,0),z=0):
 global group,global_pos,global_R
 group=name;global_pos=V(p);global_R=M.Rotation(z,3,'Z')
def emit(verts,faces,k,uv=None,sm=False,light=1):
 a,b,c,e,g,l=parts.setdefault(group,[[],[],[],[],[],[]])
 base=len(a)
 a.extend([global_pos+global_R@V(v) for v in verts])
 for i,f in enumerate(faces):
  b.append(tuple(j+base for j in f)); c.append(k if isinstance(k,str) else k[i])
  e.extend(uv[i] if uv is not None else [(0,0)]*len(f))
  g.append(sm if type(sm)==bool else sm[i])
  l.extend([(light,light,light,1.0)]*len(f))
def box(p,d,k,be=.005,rot=(0,0,0),rng_uv=True,bright=1):
 bm=bmesh.new();bmesh.ops.create_cube(bm,size=1)
 for v in bm.verts:v.co=V([v.co[i]*d[i] for i in range(3)])
 if be:
  bmesh.ops.bevel(bm,geom=list(bm.edges),offset=min(be,min(d)*.39),segments=2,affect='EDGES',profile=.5)
 bm.normal_update();bm.verts.index_update()
 r=Euler(rot).to_matrix() if not isinstance(rot,M) else rot
 verts=[r@v.co+V(p) for v in bm.verts];fs=[];uv=[]; du,dv=(rng.random(),rng.random()) if rng_uv else (0,0)
 for f in bm.faces:
  fi=[v.index for v in f.verts];fs.append(fi)
  axis=max(range(3),key=lambda j:abs(f.normal[j]))
  a,b=sorted((j for j in range(3) if j!=axis),key=lambda j:d[j])
  uv.append([(du+v.co[a]*1.36,dv+v.co[b]*.66) for v in f.verts])
 emit(verts,fs,k,uv,False,bright);bm.free()
def beam(a,b,w,k,be=.004):
 a=V(a);b=V(b)
 box((a+b)*.5,(w[0],w[1],(b-a).length),k,be,(b-a).to_track_quat('Z','Y').to_matrix())
def sweep(pts,r,k,n=14,closed=False,twist=False,cap=True,bri=1):
 pts=list(map(V,pts));l=len(pts)
 rr=r if isinstance(r,list) else [r]*l
 verts=[];fs=[];uv=[];sm=[];dist=0;ds=[0]
 for i in range(l):
  t=(pts[(i+1)%l if closed else min(l-1,i+1)]-pts[(i-1)%l if closed else max(0,i-1)]).normalized()
  if not i:
   ax=V((0,0,1)) if abs(t.z)<.92 else V((0,1,0))
  else:
   dist+=(pts[i]-pts[i-1]).length;ds.append(dist)
  ax=(ax-t*ax.dot(t)).normalized();ay=t.cross(ax).normalized()
  for j in range(n):
   a=tau*j/n
   rad=rr[i]*(1+.048*cos(3*a-dist*3.0/rr[i])) if twist else rr[i]
   verts.append(pts[i]+(ax*cos(a)+ay*sin(a))*rad)
 if closed:ds.append(dist+(pts[-1]-pts[0]).length)
 for i in range(l if closed else l-1):
  scale=1/(max(rr[i],.001)*tau) if k in ['Line','Rope'] else .72
  scale2=1.0 if k in ['Line','Rope'] else tau*rr[i]*1.8
  for j in range(n):
   row=[(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
   fs.append([ii%l*n+jj%n for ii,jj in row])
   uv.append([(jj/n*scale2,ds[ii]*scale) for ii,jj in row]);sm.append(True)
 if cap and not closed:
  fs.extend([tuple(reversed(range(n))),tuple(range((l-1)*n,l*n))])
  for f in fs[-2:]:
   uv.append([(.5+.13*cos(tau*j/n),.5+.13*sin(tau*j/n)) for j in f]);sm.append(False)
 emit(verts,fs,k,uv,sm,bri)
def rod(a,b,r,k,n=16):
 sweep([a,b],r,k,n)
def disc(p,axis,r,h,k,n=16):
 center=V(p);a=V(axis).normalized()*h*.5
 rod(center-a,center+a,r,k,n)
Z=(0,0,1);Y=(0,1,0);X=(1,0,0)
def ring(p,R,r,k,axis=Z,n=48,m=12):
 q=V(Z).rotation_difference(V(axis))
 sweep([V(p)+q@V((R*cos(i*tau/n),R*sin(i*tau/n),0)) for i in range(n)],r,k,m,True)
def rope(pts,r=.014,k='Rope',slack=.06):
 path=[]
 for a,b in zip(pts,pts[1:]):
  a=V(a);b=V(b);n=max(2,min(138,int((a-b).length/(r*.99))))
  for j in range(n):
   t=j/n;path.append(a.lerp(b,t)-V((0,0,slack*4*t*(1-t))))
 sweep(path+[V(pts[-1])],r,k,12,False,True)
def lash(x,y,z,r,turns=4,cord=.012,k='Rope',phase=0):
 n=turns*38
 sweep([(x+(r+cord*.83)*cos(i*tau/38+phase),y+(r+cord*.83)*sin(i*tau/38+phase),z+i*cord*1.94/38+sin(i*.18)*.002) for i in range(n+1)],cord,k,12,False,True)
def nail(x,y,z,r=.008):
 disc((x,y,z-.0005),Z,r*1.2,.0014,'Nails',10)
 disc((x,y,z+.0009),Z,r,.002,'Iron',8)
def winding(x,y,z,turns=6,r=.012,sx=1.32):
 pts=[]
 for j in range(turns*72):
  a=j*tau/72;rr=.068+j/72*r*2.12
  pts.append((x+sx*rr*cos(a)+.008*sin(3*a+.4),y+rr*sin(a)+.009*sin(2*a),z+r+.003*sin(4*a)))
 sweep(pts,r,'Rope',12,False,True)
 return pts[-1]
def roundish(pos,rad,k,rot=(0,0,0),n=14,vn=9):
 R=Euler(rot).to_matrix();verts=[];fs=[]
 for j in range(vn+1):
  a=(j/vn-.5)*(pi-.015)
  for i in range(n):
   b=i*tau/n
   verts.append(V(pos)+R@V((rad[0]*cos(a)*cos(b),rad[1]*cos(a)*sin(b),rad[2]*sin(a))))
   if j>0:
    l=(j-1)*n+i;m=(j-1)*n+(i+1)%n
    fs.append((l,m,m+n,l+n))
 fs.extend([tuple(reversed(range(n))),tuple(range(vn*n,(vn+1)*n))])
 emit(verts,fs,k,sm=True)
def screw(p,axis,r=.004,k='Zinc'):
 p=V(p);t=V(axis)
 disc(p,t,r*1.35,.0016,'Gunmetal',20)
 disc(p+t*.0015,t,r,.0025,k,10)
 disc(p+t*.00284,t,r*.47,.00025,'Black',6)
def tube(p,axis,r,h,k,n=20):disc(p,axis,r,h,k,n)
def board(x,y,z,dx,dy,dz,k='Oak',b=.008):box((x,y,z),(dx,dy,dz),k,b)
def plant(x,y,z,r,h):
 sweep([(x,y,z),(x,y,z+r*1.53),(x,y,z+r*1.59)],[r*.71,r*.95,r],'Pot',20)
 tube((x,y,z+r*1.56),Z,r*1.05,r*.21,'Pot')
 tube((x,y,z+r*1.68),Z,r*.91,.012,'Soil')
 if h<=0:return
 for i in range(22):
  a=i*2.39+u(-.15,.15)
  p=V((x+u(-.4,.4)*r,y+u(-.4,.4)*r,z+r*1.66))
  up=V(Z);d=V((cos(a),sin(a),0));side=d.cross(up);vs=[];fs=[]
  length=h*u(.33,1.02);reach=u(.17,.8);w=u(.049,.138)*length
  for j in range(8):
   t=j/7; rad=w*(.018+sin(pi*t)**.86)
   b=p+d*length*t*reach+up*length*(t*(1.-reach)+.288*sin(t*2.87))
   vs.extend([b-side*rad,b+up*rad*.28,b+side*rad])
   if j:
    k=j*3;fs.extend([[k-3,k,k+1,k-2],[k-2,k+1,k+2,k-1]])
  emit(vs,fs,rng.choice(['Fresh','Shade','Olive','Lime']),sm=True,light=u(.64,1))
def cup(x,y,z,k='Cup',r=.051):
 tube((x,y,z+.009),Z,r*1.58,.013,'Cup')
 tube((x,y,z+.053),Z,r,.083,k,28)
 tube((x,y,z+.095),Z,r*.89,.001,'Coffee',28)
 ring((x,y,z+.095),r*.95,.004,'Cup',Z,24,7)
 ring((x+r,y,z+.059),r*.51,.006,k,Y,20,7)
def bottle(x,y,z,k='Bottle',r=.039):
 sweep([(x,y,z+v*r) for v in [0,.16,3.8,4.14,4.57,5.83]],[r*a for a in [.84,1,1,.93,.41,.42]],k,16)
 tube((x,y,z+2.18*r),Z,r*1.02,r*1.83,'Cup',16)
 tube((x,y,z+2.89*r),Z,r*1.03,r*.28,'Stripe',16)
 tube((x,y,z+5.88*r),Z,.49*r,r*.37,'Brass',14)
def string(a,b,count,slack):
 a=V(a);b=V(b)
 def point(t):return a.lerp(b,t)-V(Z)*slack*4*t*(1-t)
 sweep([point(i/32) for i in range(33)],.005,'Black',7)
 for j in range(count):
  p=point((j+.5)/count)
  rod(p,p-V(Z)*.064,.014,'Black',9)
  roundish(p-V(Z)*.082,(.032,.032,.044),'Bulb',n=10,vn=7)

def assemble():
 
 for key,(vs,fs,ms,uv,sm,light) in parts.items():
  mesh=bpy.data.meshes.new(key);mesh.from_pydata(vs,[],fs)
  names=list(dict.fromkeys(ms))
  for k in names:mesh.materials.append(mats[k])
  for p,k,s in zip(mesh.polygons,ms,sm):
   p.material_index=names.index(k);p.use_smooth=s
  mesh.update()
  layer=mesh.uv_layers.new(name='SurfaceUV')
  layer.data.foreach_set('uv',[x for v in uv for x in v])
  layer=mesh.color_attributes.new('Sunfade','BYTE_COLOR','CORNER')
  layer.data.foreach_set('color',[x for v in light for x in v])
  bm=bmesh.new();bm.from_mesh(mesh)
  bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
  bm.to_mesh(mesh);bm.free();mesh.update()
  ob=bpy.data.objects.new(key,mesh);bpy.context.collection.objects.link(ob)
  print(key,len(vs),len(fs))