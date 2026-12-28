"""Skinned, hand-weighted south bay rider. Called by surf_shape.py inside Blender.
The bind, contact points and choreography use Godot Y-up metres. Only the Blender
boundary converts to Z-up. The local arm and leg mesh profiles run down -Y.
"""
from math import sin,cos,pi,tau,sqrt
from bisect import bisect_right
import bpy
from mathutils import Matrix,Vector as V,Quaternion
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
I=Matrix.Identity(3)
C=Matrix(((1,0,0),(0,0,-1),(0,1,0)))
def rx(a):return Matrix.Rotation(a,3,'X')
def ry(a):return Matrix.Rotation(a,3,'Y')
def rz(a):return Matrix.Rotation(a,3,'Z')
def unit(a):return max(0.,min(1.,a))
def smooth(lo,hi,value):
 u=unit((value-lo)/(hi-lo))
 return u*u*(3.-2.*u)
def mix(a,b,t):return a*(1.-t)+b*t
def weights(a,b,t):
 if t<.001:return {a:1.}
 if t>.999:return {b:1.}
 return {a:1.-t,b:t}
def share(dist,key,t):
 if t<=.001:return dist
 return {**{k:v*(1.-t) for k,v in dist.items()},key:t}
SIDES=[(-1,'_L'),(1,'_R')]
DIGITS=['Index','Middle','Ring','Little','Thumb']
H=Y*.912
SCAP=H+.386*Y
UPPER=.288
LOWER=.272
THIGH=.425
SHIN=.414
ARCH=.073
NAPE=H+Y*.482-Z*.007
BONES={}
def bone(name,a,b,parent=None):
 BONES[name]=(a,b,parent)
bone('Hips',H,H+.105*Y)
bone('Spine',H+.105*Y,H+.226*Y,'Hips')
bone('Ribs',H+.226*Y,H+.346*Y,'Spine')
bone('Chest',H+.346*Y,H+.464*Y,'Ribs')
bone('Neck',H+.464*Y,H+.541*Y-.007*Z,'Chest')
bone('Head',H+.541*Y-.007*Z,H+.742*Y-.009*Z,'Neck')
for sign,side in SIDES:
 A=rz(sign*.69)
 collar=SCAP+sign*X*.049
 shoulder=SCAP+sign*X*.186
 elbow=shoulder-A@Y*UPPER
 wrist=elbow-A@Y*LOWER
 twist=elbow-A@Y*.132
 hip=H+X*(.098*sign)
 knee=hip-Y*THIGH
 ankle=knee-Y*SHIN
 toe=ankle-Y*.050-Z*.130
 bone('Clavicle'+side,collar,shoulder,'Chest')
 bone('UpperArm'+side,shoulder,elbow,'Clavicle'+side)
 bone('Forearm'+side,elbow,twist,'UpperArm'+side)
 bone('Wrist'+side,twist,wrist,'Forearm'+side)
 bone('Hand'+side,wrist,wrist-A@Y*.079,'Wrist'+side)
 for j,name in enumerate(DIGITS):
  if j==4:
   p=V((-.006*sign,-.031,-.041))
   q=V((-.035*sign,-.074,-.075))
  else:
   p=V((0.,-.076,-.030+.020*j))
   q=V((-.016*sign,-[.151,.157,.149,.135][j],p.z*1.55))
  bone(name+side,wrist+A@p,wrist+A@q,'Hand'+side)
 bone('Thigh'+side,hip,knee,'Hips')
 bone('Shin'+side,knee,ankle,'Thigh'+side)
 bone('Foot'+side,ankle,toe,'Shin'+side)
 bone('Toe'+side,toe,toe-Z*.065,'Foot'+side)

def fit_profile(tag,v,i,side,starts):
 x,y,z=C.transposed()@V(v)
 if tag=='Head':
  return NAPE+V((x,y,z)),{'Head':1.}
 if tag=='Jersey':
  if y<.156:w=weights('Hips','Spine',smooth(.024,.156,y))
  elif y<.271:w=weights('Spine','Ribs',smooth(.156,.271,y))
  elif y<.384:w=weights('Ribs','Chest',smooth(.271,.384,y))
  elif y<.503:w=weights('Chest','Neck',smooth(.449,.503,y))
  else:w=weights('Neck','Head',smooth(.503,.555,y))
  follow=smooth(.11,.203,abs(x))*smooth(.28,.397,y)*.67
  return H+V((x,y,z)),share(w,'Clavicle'+('_R' if x>0. else '_L'),follow)
 sign=1 if side=='_R' else -1
 q=V((sign*x,y,z))
 d=-y
 A=rz(sign*.69)
 if tag=='Sleeve':
  origin=BONES['UpperArm'+side][0]
  if d<.095:w=weights('Clavicle'+side,'UpperArm'+side,.45+.55*smooth(-.072,.095,d+.41*x))
  elif d<.361:w=weights('UpperArm'+side,'Forearm'+side,smooth(.223,.353,d))
  elif d<.517:w=weights('Forearm'+side,'Wrist'+side,smooth(.362,.507,d))
  else:w=weights('Wrist'+side,'Hand'+side,smooth(.522,.586,d))
  # Fit the rounded sleeve under the shoulder yoke. Split its deformation
  # across the clavicle and upper arm so the fabric can rise with either arm.
  cap=1.-smooth(-.026,.082,d)
  return origin+A@q-V((sign*.018,.012,0.))*cap,w
 if tag=='Fingers':
  j=bisect_right(starts,i)-1
  w=weights('Wrist'+side,'Hand'+side,smooth(-.038,.026,d))
  if j>=0:w=weights('Hand'+side,DIGITS[j]+side,smooth(.024,.063,d) if j==4 else smooth(.071,.103,d))
  return BONES['Hand'+side][0]+A@q,w
 if tag=='Shorts':
  if d<.16:w=weights('Hips','Thigh'+side,.23+.77*smooth(-.046,.141,d+.15*x))
  elif d<.64:w=weights('Thigh'+side,'Shin'+side,smooth(.354,.493,d))
  else:w=weights('Shin'+side,'Foot'+side,smooth(.791,.882,d))
  return BONES['Thigh'+side][0]+q,w
 if tag=='Ankle':return BONES['Shin'+side][0]+q,{'Shin'+side:1.}
 if tag=='Foot':
  w=weights('Foot'+side,'Toe'+side,smooth(.101,.173,-z))
  if y>.042:w=weights('Foot'+side,'Shin'+side,smooth(.042,.123,y))
  return BONES['Foot'+side][0]-Y*ARCH+q,w
 raise ValueError(tag)
def bind_geometry(parts,starts):
 verts,faces,colors,groups=[],[],[],[]
 for tag in ['Jersey','Head','Sleeve','Fingers','Shorts','Ankle','Foot']:
  vs,fs,ms=parts.pop(tag)
  sides=[''] if tag in ['Jersey','Head'] else (['_R'] if tag=='Ankle' else ['_L','_R'])
  for side in sides:
   first=len(verts)
   for i,v in enumerate(vs):
    p,w=fit_profile(tag,v,i,side,starts)
    assert 0<len(w)<=4 and abs(sum(w.values())-1)<1e-6 and all(name in BONES for name in w)
    verts.append(tuple(C@p))
    groups.append(w)
   for face in fs:
    faces.append(tuple(first+j for j in (reversed(face) if side=='_L' else face)))
   colors+=ms
 parts['Surfer']=(verts,faces,colors)
 return groups

def make_skeleton(body,weights_by_vertex):
 arm=bpy.data.armatures.new('South Break • Deform')
 rig=bpy.data.objects.new('SurferRig',arm)
 bpy.context.collection.objects.link(rig)
 bpy.context.view_layer.objects.active=rig
 rig.select_set(True)
 rig.show_in_front=True
 arm.display_type='OCTAHEDRAL'
 bpy.ops.object.mode_set(mode='EDIT')
 for name,(head,tail,parent) in BONES.items():
  b=arm.edit_bones.new(name)
  b.head=C@head
  b.tail=C@tail
  if parent:
   b.parent=arm.edit_bones[parent]
   b.use_connect=(b.parent.tail-b.head).length<.00001
 bpy.ops.object.mode_set(mode='OBJECT')
 collections={key:arm.collections.new(key) for key in ['Body','Lead arm','Rear arm','Hands','Legs']}
 for b in arm.bones:
  key=b.name.split('_')[0]
  group='Body'
  if key in DIGITS or key=='Hand':group='Hands'
  elif key in ['Foot','Shin','Toe','Thigh']:group='Legs'
  elif b.name.endswith('_L'):group='Lead arm'
  elif b.name.endswith('_R'):group='Rear arm'
  collections[group].assign(b)
  b.color.palette='THEME04' if b.name.endswith('_L') else ('THEME03' if b.name.endswith('_R') else 'THEME09')
 assert len(body.data.vertices)==len(weights_by_vertex)
 body.parent=rig
 mod=body.modifiers.new('Surf • Weighted deformation','ARMATURE')
 mod.object=rig
 mod.use_deform_preserve_volume=False
 groups={k:body.vertex_groups.new(name=k) for k in BONES}
 for i,weights_at_i in enumerate(weights_by_vertex):
  for key,value in weights_at_i.items():groups[key].add([i],value,'REPLACE')
 print('SKIN',len(arm.bones),'bones',len(body.data.vertices),'vertices',
       sum(len(w)>1 for w in weights_by_vertex),'blended')
 return rig


# Joint frames retain the bend-plane normal even in deep compression. No scaling
# is baked. Hip, spine, shoulders and head each take part of the change in heading.
def frame(y_axis,x_hint):
 y=y_axis.normalized()
 z=x_hint.cross(y).normalized()
 if z.length<.0001:raise ValueError("Degenerate limb axis")
 return Matrix((y.cross(z),y,z)).transposed()
def joint(a,c,pole,upper,lower):
 v=c-a
 d=v.length
 if not abs(upper-lower)<d<upper+lower:raise ValueError(('Unreachable',a,c,d,upper+lower))
 n=v/d
 x=(d*d+upper*upper-lower*lower)/(2*d)
 return a+n*x+(pole-n*pole.dot(n)).normalized()*sqrt(max(0.,upper*upper-x*x))
def curve(keys,f):
 if f<=keys[0][0]:return keys[0][1]
 for (a,x),(b,y) in zip(keys,keys[1:]):
  if f<=b:return mix(x,y,smooth(a,b,f))
 return keys[-1][1]
# Frames are zero-based in this table. Each interval is authored at 30 fps.
CLIPS={'Balance':120,'Trim':96,'Pump':42,'Heel':96,'Toe':96,'Air':48,
       'SpillLeft':36,'SpillRight':36,'Celebrate':108}
def choreography(action,f):
 phase=tau*f/CLIPS[action]
 ready=float(action=='Balance')
 power=float(action=='Pump')
 edge={'Heel':-1.,'Toe':1.}.get(action,0.)
 wipe={'SpillLeft':-1.,'SpillRight':1.}.get(action,0.)
 coast=float(action in ('Trim','Heel','Toe','Balance','Pump'))
 turn=edge*(.94+.06*cos(phase*2))
 breath=sin(phase)*coast
 cycle=phase if power or ready else phase*2.
 press=(.5-.5*cos(cycle-.2))*coast
 rebound=sin(cycle-.48)*coast
 jump=action=='Air'
 cheer=action=='Celebrate'
 pop=curve([(0,0),(3,-.155),(7,.105),(10,.042),(17,-.173),(24,-.092),(30,.023),
            (32,-.01),(36,-.213),(40,-.118),(45,.016),(48,0)],f) if jump else 0.
 tuck=curve([(0,0.),(8,0.),(15,1.),(21,.92),(30,0.)],f) if jump else 0.
 sweep=curve([(0,0.),(4,-.78),(10,.9),(18,.39),(24,.65),(31,.18),(37,-.8),(46,0.)],f) if jump else 0.
 rise=smooth(2.,26.,f) if cheer else 0.
 wave=sin(tau*(f-36)/36)*smooth(26.,46.,f)*rise
 slip=smooth(2.,23.,f) if wipe else 0.
 alarm=smooth(0.,8.,f) if wipe else 0.
 # On a rail the rider bends forward, sinks at the knees, then drives through
 # the front foot. The thorax opens on a heel turn and wraps into a toe turn.
 sink=press*(.158 if power else (.051 if ready else .086))
 h=.756+ready*.03-sink-.111*abs(turn)+pop+.054*rise+.016*wave-.09*alarm
 side=-.112+.044*breath+.197*turn-.026*press+.049*rebound*power+.034*rise+.14*wipe*alarm
 fore=.075+.037*breath+.047*rebound+.046*power*rebound+.059*tuck+.034*rise+.013*wave
 hips=V((side,h,fore))
 pelvic_yaw=-1.31-.161*turn+.075*breath-.073*rebound
 bias=-.085-.063*abs(turn)-.059*press-.064*tuck+.056*rise
 pelvis=rz(-.113*turn+.033*breath)@ry(pelvic_yaw)@rx(bias)
 chest_yaw=-.842-.65*turn+.155*breath-.082*rebound-.2*power*rebound+.35*rise+.12*wave
 fold=-.322-.168*press-.152*power*press-.207*tuck-.23*max(0.,turn)+.212*rise+.117*ready
 roll=-.273*turn+.078*breath+.039*rebound-.082*wave-.161*wipe*alarm
 face=ry(-.093-.609*turn+.219*breath-.12*rebound-.117*rise+.11*wave)@rx(-.09-.103*press+.107*rise-.124*tuck)
 face=rz(roll*.37-.069*rebound)@face
 chest=rz(roll)@ry(chest_yaw)@rx(fold)@rz(.119*rebound+.117*turn)
 data={}
 def put(name,rotation):
  head,_,parent=BONES[name]
  pos=hips if parent is None else data[parent][0]+data[parent][1]@(head-BONES[parent][0])
  data[name]=(pos,rotation)
  return pos
 put('Hips',pelvis)
 for name,w in [('Spine',.33),('Ribs',.71),('Chest',1.)]:
  put(name,pelvis.lerp(chest,w))
 put('Neck',chest.lerp(face,.53))
 put('Head',face)
 for sign,s in SIDES:
  # Fixed contact patches under the heel and big toe. Knees follow the toes.
  toe=-1.555 if sign>0 else -.86
  foot=ry(toe)
  heel=V((-.071,.127,.478)) if sign>0 else V((-.032,.131,-.353))
  hip=data['Hips'][0]+pelvis@(X*.098*sign)
  pole=ry(toe+sign*(-.085+.062*press)-.084*turn)@(-Z)
  knee=joint(hip,heel,pole,THIGH,SHIN)
  axis=(heel-hip).cross(pole)
  put('Thigh'+s,frame(hip-knee,axis))
  put('Shin'+s,frame(knee-heel,axis))
  put('Foot'+s,foot)
  put('Toe'+s,foot@rx(.042*tuck+.031*press))
  # Shoulder, elbow and wrist have progressively later timing. The trailing arm
  # opens away from the wave, then sweeps close to the water in a toe-side carve.
  lag=sin(cycle-.64+sign*.48)*coast
  flutter=sin(phase*3.-1.27+sign)*coast
  raise_arm=smooth(6. if sign<0 else 12.,26. if sign<0 else 36.,f) if cheer else 0.
  shoulder_rot=chest@ry(.074*lag+.12*sign*press+.14*turn)@rz(sign*(.055+.079*lag+.34*raise_arm+.29*alarm))
  put('Clavicle'+s,shoulder_rot)
  shoulder=data['Clavicle'+s][0]+shoulder_rot@(BONES['UpperArm'+s][0]-BONES['Clavicle'+s][0])
  if sign<0:
   reach=V((-.064+.336*turn-.115*breath,-.21+.097*lag-.085*press-.124*max(0.,-turn),-.452+.071*turn))
   reach+=V((.088*tuck,.305*sweep-.152*tuck,.026*tuck))
  else:
   reach=V((-.136+.22*turn+.1*breath,-.212-.095*lag-.243*turn,.441-.136*turn-.013*breath))
   reach+=V((.088*tuck,.252*sweep-.229*tuck,-.119*tuck))
  reach.y+=ready*.066+.095*power*lag+.031*flutter
  reach.x+=power*.106*lag
  reach.z+=sign*.081*power*rebound
  reach=reach.lerp(V((sign*(.292+.115*wave),.45+.03*wave,sign*.139)),raise_arm)
  reach=reach.lerp(V((sign*.17+.138*wipe,.36+.165*sin(f*.29+sign),sign*.373)),alarm)
  length=.51-.009*sign+.019*lag+.015*raise_arm+.018*alarm-.074*tuck-.035*press-.019*sign*turn
  wrist=shoulder+reach.normalized()*min(.551,length)
  pole=V((-.88,-.86,-.16*sign)) if sign<0 else V((-.97,-.57,.28))
  pole=pole.lerp(V((-.25,-.52,.82*sign)),raise_arm*.84+alarm*.92)
  elbow=joint(shoulder,wrist,pole,UPPER,LOWER)
  axis=pole.cross(wrist-shoulder)
  upper=frame(shoulder-elbow,axis)
  lower=frame(elbow-wrist,axis)
  A=rz(sign*.69)
  put('UpperArm'+s,upper@A.transposed())
  put('Forearm'+s,lower@A.transposed())
  # Ease forearm pronation into the hand rather than rotating at the wrist seam.
  # Anatomical wrist roll in the elbow frame stays continuous as palms rise
  # through vertical, where a world-space up vector would reverse suddenly.
  pronation=(-.53 if sign<0 else .24)+.163*lag+.19*turn-sign*(.39*raise_arm+.22*alarm)
  flex=.255+.087*lag+.147*turn-.102*raise_arm+.057*flutter
  hand=lower@ry(pronation)@rz(-sign*flex)@rx(.108+.073*flutter)
  put('Wrist'+s,lower@ry(pronation*.63)@A.transposed())
  put('Hand'+s,hand@A.transposed())
  for i,name in enumerate(DIGITS):
   curl=.11+.037*i+.052*flutter+.081*press-.063*raise_arm+.064*tuck
   if name=='Thumb':curl=.087+.073*lag
   put(name+s,hand@rz(-sign*curl)@rx(.035*(i-1.5)+.04*flutter)@A.transposed())
 if wipe:
  # The ankles release as the deck shoots away. Rotate around the hips and sink.
  off=V((wipe*1.13*slip,.105*sin(pi*slip)-1.64*slip*slip,.3*slip))
  rot=rz(-wipe*slip*1.91)@rx(.45*slip)@ry(.32*sin(pi*slip))
  for name,(p,mat) in data.items():data[name]=(hips+off+rot@(p-hips),rot@mat)
 return data


def animate(rig):
 sc=bpy.context.scene
 sc.render.fps=30
 rig.animation_data_create()
 rests={b.name:b.matrix_local.copy() for b in rig.data.bones}
 # Convert the desired armature-space transforms into Blender's local pose
 # rotations. Only Hips translates. Every other link keeps its rest length.
 to_local={}
 for k,(_,_,parent) in BONES.items():
  local=rests[parent].inverted()@rests[k] if parent else rests[k]
  to_local[k]=local.inverted()
 actions={}
 for action,end in CLIPS.items():
  clip=bpy.data.actions.new(action)
  clip.use_fake_user=True
  rig.animation_data.action=clip
  actions[action]=clip
  previous={}
  for f in range(0,end+1,2):
   pose=choreography(action,f)
   matrices={}
   for k,(origin,_,parent) in BONES.items():
    p,M=pose[k]
    m=Matrix.Translation(C@p)@(C@M@C.transposed()).to_4x4()@Matrix.Translation(-(C@origin))@rests[k]
    matrices[k]=m
    local=to_local[k]@(matrices[parent].inverted()@m if parent else m)
    assert not parent or local.translation.length<.0001,(k,local.translation)
    pb=rig.pose.bones[k]
    q=local.to_quaternion().normalized()
    if k in previous and previous[k].dot(q)<0.:q.negate()
    previous[k]=q
    pb.rotation_mode='QUATERNION'
    pb.rotation_quaternion=q
    pb.keyframe_insert('rotation_quaternion',frame=f+1,group=k)
    if not parent:
     pb.location=local.translation
     pb.keyframe_insert('location',frame=f+1,group=k)
  clip.use_frame_range=True
  clip.frame_start=1
  clip.frame_end=end+1
  clip.use_cyclic=action in ('Balance','Trim','Pump','Toe','Heel')
  rig.animation_data.action=None
  print('ACTION',action,clip.frame_range[:])
 rig.animation_data.action=actions['Trim']
 sc.frame_start=1
 sc.frame_end=CLIPS['Trim']+1
 sc.frame_set(12)
 return actions

def studio(rig):
 # Present the editable file on the board, with the looping glide selected.
 buoy=bpy.data.objects['Float']
 buoy.location=(1.15,1.03,.31)
 buoy.hide_render=True
 buoy.hide_set(True)
 sc=bpy.context.scene
 sc.frame_set(18)
 for m in bpy.data.materials:
  if not m.name.startswith('Bay') or not m.use_nodes:continue
  tree=m.node_tree
  bsdf=tree.nodes.get('Principled BSDF')
  attr=tree.nodes.new('ShaderNodeVertexColor')
  attr.layer_name='Pigment'
  attr.location=(-450,320)
  tree.links.new(attr.outputs['Color'],bsdf.inputs['Base Color'])
  bsdf.inputs['Roughness'].default_value={'BaySkin':.49,'BayGloss':.13,'BayResin':.27}.get(m.name,.7)
 # These are for inspecting and rendering the native file, not the exported game.
 preview=bpy.data.collections.new('Studio lights and camera')
 sc.collection.children.link(preview)
 def point(name,data,loc,aim):
  obj=bpy.data.objects.new(name,data)
  preview.objects.link(obj)
  obj.location=V(loc)
  obj.rotation_euler=(V(aim)-obj.location).to_track_quat('-Z','Y').to_euler()
  obj.hide_set(True)
  return obj
 sc.world=bpy.data.worlds.new('Bay daylight')
 sc.world.color=(.13,.205,.295)
 sc.view_settings.view_transform='AgX'
 for label,p,e,c,r in [('Window',(-3,2,4.6),490,(1.,.88,.77),4.),
                         ('Bounce',(3,4,1.8),280,(.73,.9,1.),3.5),
                         ('Rim',(2.2,-3,3.4),560,(1.,.88,.73),2.1)]:
  lamp=bpy.data.lights.new(label,'AREA')
  lamp.energy=e
  lamp.shape='DISK'
  lamp.size=r
  lamp.color=c
  point(label,lamp,p,(0.,0.,.81))
 sc.camera=point('Rider view',bpy.data.cameras.new('Rider view'),(-4.3,-2.5,2.64),(0,0,.73))
 sc.camera.data.type='ORTHO'
 sc.camera.data.ortho_scale=3.36
 sc.render.resolution_x=1600
 sc.render.resolution_y=1080
 sc.render.resolution_percentage=100
 sc.render.engine='CYCLES'
 sc.cycles.samples=16
 sc.cycles.use_denoising=True
 rig.select_set(True)
 bpy.context.view_layer.objects.active=rig
 bpy.ops.object.mode_set(mode='POSE')
 rig.data.bones.active=rig.data.bones['Hips']
 rig.data.bones['Hips'].select=True
 for screen in bpy.data.screens:
  for a in screen.areas:
   if screen.name=='Layout' and a.type=='DOPESHEET_EDITOR':
    a.ui_type='DOPESHEET'
    a.spaces.active.mode='ACTION'
    a.spaces.active.show_region_ui=False
   if a.type!='VIEW_3D':continue
   view=a.spaces.active
   view.shading.type='SOLID'
   view.shading.color_type='VERTEX'
   view.shading.show_cavity=True
   view.overlay.show_floor=False
   view.region_3d.view_location=(0.,0.,.74)
   view.region_3d.view_distance=3.31
   view.region_3d.view_rotation=V((-3.,-3.65,1.37)).to_track_quat('Z','Y')
   view.region_3d.view_perspective='ORTHO'
