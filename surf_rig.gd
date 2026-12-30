extends Node3D
# The Blender armature owns the motion. Blend its clips in board space, then
# plant the feet again after the rider balances against the moving surface.
const PACK=preload("res://assets/south_break.glb")
const SURFACE=preload("res://break_kit.gdshader")
const ANKLES=[Vector3(-.032,.131,-.353),Vector3(-.071,.127,.478)]
const STANCE=[-.86,-1.555]
var g
var paints={}
var marker
var rider
var deck
var skeleton:Skeleton3D
var clips={}
var hips:int
var spine:int
var neck:int
var legs=[]
var target=[]
var smoothed=[]
var lag=[]
var center=Vector3.ZERO
var balance=Vector3.UP
var pressure=0.
var drive=0.
var gaze=0.
var time=0.
var joints={}
var prone=1.
var paddling=0.
var stroke=0.
var leash=ImmediateMesh.new()
var frame_origin=Vector3.ZERO
var arm_rotations:Dictionary[int,Quaternion]={}
var clasp:=0.
var finger_curl:Dictionary[int,float]={}

func setup(host):
 g=host
 var scene=PACK.instantiate()
 add_child(scene)
 skeleton=scene.get_node("SurferRig/Skeleton3D")
 rider=skeleton.get_node("Surfer")
 deck=scene.get_node("Longboard")
 marker=scene.get_node("Float")
 marker.visible=false
 for obj in [rider,deck,marker]:
  for i in obj.mesh.get_surface_count():
   var key=obj.mesh.surface_get_material(i).resource_name
   if not paints.has(key):
    var surf=ShaderMaterial.new()
    surf.shader=SURFACE
    surf.set_shader_parameter("finish",["BayFabric","BaySkin","BayResin","BayGloss"].find(key))
    surf.set_shader_parameter("weave",g.tex("cord.png"))
    surf.set_shader_parameter("fleck",g.tex("surf.png"))
    paints[key]=surf
   obj.set_surface_override_material(i,paints[key])
 hips=skeleton.find_bone("Hips")
 spine=skeleton.find_bone("Spine")
 neck=skeleton.find_bone("Neck")
 for i in skeleton.get_bone_count():
  joints[String(skeleton.get_bone_name(i))]=i
  var name_=skeleton.get_bone_name(i).get_slice("_",0)
  var rate=25.
  if name_ in ["Clavicle","UpperArm"]:rate=18.
  elif name_ in ["Forearm","Wrist"]:rate=15.
  elif name_ in ["Hand","Thumb","Index","Middle","Ring","Little"]:rate=12.
  if skeleton.get_bone_name(i) in [&"UpperArm_R",&"Forearm_R",&"Wrist_R",&"Hand_R"]:
   arm_rotations[i]=skeleton.get_bone_pose_rotation(i)
  lag.append(rate)
  target.append(Quaternion.IDENTITY)
  smoothed.append(Quaternion.IDENTITY)
 finger_curl={joints.Index_R:.78,joints.Middle_R:.78,joints.Ring_R:.72,
  joints.Little_R:.62,joints.Thumb_R:.895}
 for suffix in ["_L","_R"]:
  var upper=skeleton.find_bone("Thigh"+suffix)
  var lower=skeleton.find_bone("Shin"+suffix)
  var foot=skeleton.find_bone("Foot"+suffix)
  legs.append({"upper":upper,"lower":lower,"foot":foot,
   "offset":skeleton.get_bone_rest(upper).origin,
   "a":skeleton.get_bone_rest(lower).origin.length(),"b":skeleton.get_bone_rest(foot).origin.length(),
   "fixed":Basis(Vector3.UP,STANCE[legs.size()])*skeleton.get_bone_global_rest(foot).basis})
 var player=scene.get_node("AnimationPlayer")
 for key in player.get_animation_list():
  var anim=player.get_animation(key)
  var tracks=PackedInt32Array()
  tracks.resize(skeleton.get_bone_count())
  tracks.fill(-1)
  var root_track=-1
  for i in anim.get_track_count():
   var bone=skeleton.find_bone(anim.track_get_path(i).get_subname(0))
   if anim.track_get_type(i)==Animation.TYPE_ROTATION_3D:tracks[bone]=i
   elif bone==hips and anim.track_get_type(i)==Animation.TYPE_POSITION_3D:root_track=i
  clips[String(key)]={"anim":anim,"tracks":tracks,"root":root_track}
 player.active=false
 var line=MeshInstance3D.new()
 line.mesh=leash
 var cord=StandardMaterial3D.new()
 cord.albedo_color=Color("132b31")
 cord.cull_mode=BaseMaterial3D.CULL_DISABLED
 cord.roughness=.38
 line.material_override=cord
 line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(line)

func layer(key,t,amount=1.,repeat=true):
 if amount<=.0001:return
 var clip=clips[key]
 var anim:Animation=clip.anim
 t=fposmod(t,anim.length) if repeat else clampf(t,0.,anim.length)
 var p=anim.position_track_interpolate(clip.root,t)
 center=p if amount>=1. else center.lerp(p,amount)
 for i in target.size():
  var id=clip.tracks[i]
  var q=anim.rotation_track_interpolate(id,t) if id>=0 else skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
  target[i]=q if amount>=1. else target[i].slerp(q,amount)

# The imported actions start on two feet. Before the catch, lay the same
# skeleton on its board and alternate the reach, pull and recovery of each arm.
func fold(index,frame,amount):
 target[index]=target[index].slerp(frame.get_rotation_quaternion(),amount)

func paddle_pose(amount,press):
 var rocking=.087*paddling*sin(stroke)
 var arch=.11+.008*sin(time*2.2)+press*.14
 var pitch=Basis(Vector3.RIGHT,-PI*.5)
 center=center.lerp(Vector3(.0,.19+press*.088,.106-press*.076),amount)
 fold(hips,pitch,amount)
 for part in [spine,joints.Ribs,joints.Chest]:
  fold(part,Basis(Vector3.RIGHT,arch)*Basis(Vector3.UP,rocking/3.),amount)
 fold(neck,Basis(Vector3.RIGHT,.48-.2*press),amount)
 fold(joints.Head,Basis(Vector3.RIGHT,.40-.15*press),amount)
 var chest=Basis(Vector3.RIGHT,-PI*.5+3.*arch)*Basis(Vector3.UP,rocking)
 for i in 2:
  var side=i*2.-1.
  var suffix="_L" if i==0 else "_R"
  var phase=stroke+PI*i
  var leg=legs[i]
  fold(leg.upper,Basis(Vector3.RIGHT,.07)*skeleton.get_bone_rest(leg.upper).basis,amount)
  fold(leg.lower,Basis(Vector3.RIGHT,-.16+.072*sin(phase)*paddling),amount)
  fold(leg.foot,Basis(Vector3.RIGHT,-1.17)*skeleton.get_bone_rest(leg.foot).basis,amount)
  var collar=joints["Clavicle"+suffix]
  var upper=joints["UpperArm"+suffix]
  var lower=joints["Forearm"+suffix]
  var wrist=joints["Wrist"+suffix]
  var hand=joints["Hand"+suffix]
  var reach=Vector3(side*(.205-.143*sin(phase)),-.22-.252*sin(phase),-.426*cos(phase))
  var rest=Vector3(side*.13,-.247,-.12)
  reach=rest.lerp(reach,paddling).lerp(Vector3(side*.052,-.47,.14),press).limit_length(.55)
  var elbow=g.body.joint(Vector3.ZERO,reach,Vector3(side*.78,1.,.43),.288,.272)
  # Swing from the outstretched arm, then bend about the elbow. Using
  # world down for both would flip the wrist at the top of a stroke.
  var out=Vector3.RIGHT*side
  var bind=Basis(Vector3.BACK,side*.881)*skeleton.get_bone_global_rest(upper).basis
  var arm=Basis(Quaternion(out,elbow.normalized()))*bind
  var fore=Basis(Quaternion(elbow.normalized(),(reach-elbow).normalized()))*arm
  var shoulder=chest*skeleton.get_bone_global_rest(collar).basis
  fold(collar,skeleton.get_bone_rest(collar).basis,amount)
  fold(upper,shoulder.transposed()*arm,amount)
  fold(lower,arm.transposed()*fore,amount)
  fold(wrist,Basis.IDENTITY,amount)
  fold(hand,Basis(Vector3.RIGHT,-.18),amount)

# The mixer owns the feet and takeoff. Add torso counterrotation from the
# turn, not the camera. The board's full spin is already applied by Surf.
func athletic_pose(run,drag:float,grab:float):
 var coil:float=run.charge
 var impact:float=run.compression
 var cut:float=run.carve*(pressure*.65+gaze*.35)
 var spin:=clampf(run.spin_rate/7.,-1.,1.)
 var compress:=maxf(coil,impact*.46)
 center.y=lerpf(center.y,.455+.041*absf(pressure),coil)
 center.y=maxf(.416,center.y-.061*impact)
 center.z+=.056*coil-.033*impact
 target[hips]*=Quaternion(Vector3.RIGHT,-.18*compress)
 target[spine]*=Quaternion(Vector3.RIGHT,-.16*compress)
 target[joints.Ribs]*=Quaternion(Vector3.UP,-.19*cut-.17*spin)
 target[joints.Chest]*=Quaternion(Vector3.UP,-.15*cut-.15*spin)
 target[neck]*=Quaternion(Vector3.RIGHT,.17*compress)*Quaternion(Vector3.UP,-.24*spin)
 # The lead arm opens to balance a compression or a reach. A fast spin
 # draws both elbows back in, while the eyes lead the shoulders.
 var reach:=maxf(drag,grab)
 var spread:=maxf(compress,reach)
 target[joints.Clavicle_L]*=Quaternion(Vector3.RIGHT,.31*spread-.19*absf(spin))
 target[joints.Clavicle_R]*=Quaternion(Vector3.RIGHT,.18*absf(spin))
 if reach<=.0:return
 # Fold through the hips, lumbar spine and ribs. Angles here describe
 # absolute body frames relative to the deck. The head stays up.
 var rail:=grab/reach
 var sink:=Vector3(.148+.023*cut,.447+.008*sin(time*4.),.065-.021*cut)
 center=center.lerp(sink.lerp(Vector3(.014,.417,.045),rail),reach)
 var pelvis:=Basis.from_euler(Vector3(-.684,-1.35-.075*cut,.032))
 var chest:=Basis.from_euler(Vector3(-1.28,-1.32-.14*cut,-.46))
 var face:=Basis.from_euler(Vector3(-.23,-.57-.28*spin-.27*cut,-.15))
 fold(hips,pelvis,reach)
 var bend:=pelvis.transposed()*pelvis.slerp(chest,1./3.)
 for part in [spine,joints.Ribs,joints.Chest]:fold(part,bend,reach)
 var lift:=chest.transposed()*chest.slerp(face,.5)
 fold(neck,lift,reach)
 fold(joints.Head,lift,reach)
 # Sweep the leading arm toward the nose, clear of the bent knee.
 var lead:int=joints.Clavicle_L
 var down:=Basis(Vector3.BACK,.69)*skeleton.get_bone_global_rest(joints.UpperArm_L).basis
 var swing:=Basis(Quaternion(Vector3.DOWN,Vector3(-.64,.07-.12*spin+.19*cut,-.71).normalized()))*down
 var lead_fore:=Basis(Quaternion(Vector3.DOWN,Vector3(-.18+.18*spin,.245+.19*cut,-.896).normalized()))*down
 var palm:=Basis(Quaternion(Vector3.DOWN,Vector3(-.12,-.136,-.97).normalized()))*down
 fold(lead,skeleton.get_bone_rest(lead).basis,reach)
 fold(joints.UpperArm_L,(chest*skeleton.get_bone_global_rest(lead).basis).transposed()*swing,reach)
 fold(joints.Forearm_L,swing.transposed()*lead_fore,reach)
 fold(joints.Wrist_L,Basis.IDENTITY,reach)
 fold(joints.Hand_L,lead_fore.transposed()*palm,reach)
 var collar:int=joints.Clavicle_R
 fold(collar,Basis(Vector3.BACK,-.19)*skeleton.get_bone_rest(collar).basis,reach)

# Right middle fingertip for the ribbon of spray, including bone roll.
func trail_fingertip()->Vector3:
 return skeleton.global_transform*(skeleton.get_bone_global_pose(joints.Middle_R)*Vector3(0.,.081,.0))

# Solve after the planted hips and spine have settled. The trailing hand
# skims the wave or wraps around the starboard rail between the two feet.
func reach_hand(drag:float,grab:float):
 var weight:=maxf(drag,grab)
 if weight<=.0:return
 var rail:=grab/weight
 var aim:=Vector3(.613,.144,.249)
 if drag>.0:
  # Project vertical error along the board normal. A straight vertical
  # correction would overshoot the uphill side of a steep face.
  var tip:=to_global(aim-Vector3(.016,.155,.015))
  var level:float=g.surface_y(Vector2(tip.x,tip.z))
  aim.y+=clampf((level-tip.y)*maxf(.55,global_basis.y.y),-.076,.25)
  aim.y+=.115*(1.-smoothstep(.32,.94,weight))
 # At this station the 2.69 m longboard is 0.61 m wide. The base of
 # each finger rests outside the wooden rail, then curls underneath.
 aim=aim.lerp(Vector3(.344+.247*(1.-clasp),.08,.108),rail)
 var upper:=int(joints.UpperArm_R)
 var lower:=int(joints.Forearm_R)
 var shoulder:=skeleton.get_bone_global_pose(upper).origin
 aim.x+=lerpf(.075,.16,rail)*sin(weight*PI)
 var wrist:=shoulder+(aim-shoulder).limit_length(.551)
 var pole:=Vector3(-.614,.0,1.)
 var elbow:Vector3=g.body.joint(shoulder,wrist,pole,.288,.272)
 var down:=Basis(Vector3.BACK,-.69)*skeleton.get_bone_global_rest(upper).basis
 # Match the elbow plane of surf_armature.py, keeping twist at the
 # forearm and allowing just the final flex at the wrist.
 var axis:=pole.cross(wrist-shoulder).normalized()
 var bicep:=(shoulder-elbow).normalized()
 var ulna:=(elbow-wrist).normalized()
 var humerus:=Basis(axis,bicep,axis.cross(bicep))*down
 var forearm:=Basis(axis,ulna,axis.cross(ulna))*down
 var clavicle:=skeleton.get_bone_global_pose(joints.Clavicle_R).basis
 fix(upper,clavicle.transposed()*humerus,weight)
 fix(lower,humerus.transposed()*forearm,weight)
 var roll:=forearm.transposed()*Basis(Quaternion(Vector3.UP,ulna))*down
 fix(joints.Wrist_R,roll,weight)
 fix(joints.Hand_R,roll.transposed()*forearm.transposed()*down,weight)
 # Thumb stays above the rail. The shorter outer fingers wrap less
 # tightly so the palm can open without passing through the underside.
 var hinge:=down.transposed()*Vector3.BACK
 for digit in finger_curl:
  var curl:=Basis(hinge,-finger_curl[digit]*clasp)
  fix(digit,curl*skeleton.get_bone_rest(digit).basis,weight)

func pose(run,dt,snap):
 if not snap and dt<=0.:return
 var riding=run.phase==run.Phase.RIDING
 var fallen=run.phase==run.Phase.FALLEN
 var t=run.result_time
 var up=basis.transposed()*Vector3.UP
 var intent=g.surf.held(KEY_D,KEY_RIGHT)-g.surf.held(KEY_A,KEY_LEFT) if riding else 0.
 var pumping=g.surf.held(KEY_W,KEY_UP) if riding else 0.
 if snap:
  balance=up
  drive=0.
  pressure=0.
  gaze=0.
  time=0.
  prone=1. if not riding else 0.
  paddling=0.
  stroke=0.
 balance=balance.lerp(up,1.-exp(-dt*8.3)).normalized()
 pressure=lerpf(pressure,run.bank,1.-exp(-dt*10.5))
 gaze=lerpf(gaze,intent,1.-exp(-dt*12.))
 drive=lerpf(drive,pumping,1.-exp(-dt*5.1))
 time+=dt*(.78+run.speed*.027)
 var ready=1.-smoothstep(.0,.57,run.elapsed)
 layer("Trim",time)
 layer("Balance",run.age,ready)
 layer("Pump",time,drive*(1.-.42*absf(pressure)))
 layer("Toe" if pressure>0. else "Heel",time,absf(pressure))
 if run.takeoff>0.:
  var crouch=1.-run.takeoff/run.CROUCH
  layer("Air",crouch*4./30.,smoothstep(0.,.65,crouch),false)
 elif run.height>0. and run.launch_speed>0.:
  var u=clampf(.5-.5*run.vertical/run.launch_speed,.0,1.)
  layer("Air",lerpf(4.,32.,u)/30.,1.,false)
 elif run.landing>0.:
  var recover=1.-run.landing
  layer("Air",lerpf(32.,48.,recover)/30.,1.-smoothstep(.39,1.,recover),false)
 if fallen:layer("SpillLeft" if run.fall_side<0 else "SpillRight",t,smoothstep(.0,.18,t),false)
 # The eyes lead the turn. The hips shift across the board, and the spine
 # absorbs the roll. Hands follow more slowly than the upper arms.
 var hold=1.-smoothstep(.0,.17,t) if fallen else 1.
 var gravity=Quaternion(Vector3.UP,balance)
 center+=Vector3(balance.x*.284,.0,balance.z*.119)*hold
 target[hips]=Quaternion.IDENTITY.slerp(gravity,hold*.24)*target[hips]
 var local=target[hips].inverse()*gravity*target[hips]
 target[spine]=Quaternion.IDENTITY.slerp(local,hold*.56)*target[spine]
 target[neck]=Quaternion(Vector3.UP,-.26*(gaze-pressure)*hold)*target[neck]
 var drag:=.0
 var grab:=.0
 if riding and run.elapsed>=run.STAND:
  drag=run.hand_drag
  grab=run.grab
  athletic_pose(run,drag,grab)
 # Press palms onto the rails just before bringing the feet forward.
 var paddling_now=run.phase==run.Phase.PADDLING
 var rise=smoothstep(.12,.65,run.elapsed)
 if riding:prone=1.-rise
 elif fallen:prone=smoothstep(.78,1.28,t)
 elif not snap:prone=move_toward(prone,1.,dt*2.)
 if prone>0.:
  var moving=paddling_now and (absf(run.speed)+absf(run.paddle_speed)>.38 or g.surf.held(KEY_W,KEY_UP)>0.)
  paddling=move_toward(paddling,1. if moving else 0.,dt*5.)
  stroke+=dt*(.84+4.51*paddling)
  paddle_pose(prone,smoothstep(.0,.16,run.elapsed) if riding else .0)
  # Give the leading knee clearance while both feet swing under the hips.
  if not fallen:center.y+=.225*sin(prone*PI)
 # A quick release just before landing should not snap the pelvis up.
 var origin=frame_origin.lerp(center,1.-exp(-dt*32.))
 frame_origin=center if snap else frame_origin.move_toward(origin,dt*2.55)
 for i in target.size():
  var q=target[i] if snap else smoothed[i].slerp(target[i],1.-exp(-dt*lag[i]))
  smoothed[i]=q.normalized()
  skeleton.set_bone_pose_rotation(i,smoothed[i])
 plant(hold*(1.-prone),not fallen and prone>0.,maxf(grab,drag))
 var latch:=smoothstep(.94,1.,grab)
 clasp=latch if snap else move_toward(clasp,latch,dt*11.)
 reach_hand(drag,grab)
 # Unwind the shoulder over several frames even if the board catches
 # abruptly and the simulation releases the grip in a single update.
 for i in arm_rotations:
  var current:=skeleton.get_bone_pose_rotation(i)
  if not snap:
   var last:Quaternion=arm_rotations[i]
   var angle:=last.angle_to(current)
   if angle>dt*16.:
    current=last.slerp(current,dt*16./angle).normalized()
    skeleton.set_bone_pose_rotation(i,current)
  arm_rotations[i]=current
 fall_motion(run,t if fallen else 0.)

func plant(amount,stepping,reach_amount:=.0):
 var origin=frame_origin
 var pelvis=Basis(smoothed[hips])
 if amount>0.:
  for j in 2:
   var leg=legs[j]
   var offset=pelvis*leg.offset
   var horizontal=origin+offset-ANKLES[j]
   horizontal.y=0.
   var reach=leg.a+leg.b-.012
   var ceiling=ANKLES[j].y-offset.y+sqrt(maxf(.001,reach*reach-horizontal.length_squared()))
   if origin.y>ceiling:origin.y=lerpf(origin.y,ceiling,amount)
 skeleton.set_bone_pose_position(hips,origin)
 if amount<=0.:return
 for j in 2:
  var leg=legs[j]
  var hip=origin+pelvis*leg.offset
  var heel=ANKLES[j]
  var pole=pelvis*Basis(smoothed[leg.upper]).y
  if reach_amount>.0:
   pole=pole.lerp(Vector3(.83,.17,-.57) if j==0 else Vector3(1.,.16,.12),reach_amount)
  var ankle=leg.fixed
  if stepping:
   # Draw the feet in under the rising hips. Solve the knee all the way
   # through the step so the shin cannot cut through the board.
   var toe=Vector3(leg.offset.x,.25,.885)
   heel=toe.lerp(heel,amount)+Vector3(.064 if j==0 else .125,.084,0.)*sin(amount*PI)
   var hinge=Vector3(.5,-.42,.73) if j==0 else Vector3(.0,.34,.94)
   var axis=Vector3.RIGHT.lerp(hinge,smoothstep(.0,.88,amount))
   var draw=axis.cross(heel-hip).normalized()
   pole=draw.lerp(pole,smoothstep(.87,1.,amount))
   var extended=Basis(Vector3.RIGHT,-PI*.5-1.26)*skeleton.get_bone_global_rest(leg.foot).basis
   ankle=extended.slerp(ankle,amount)
  var knee=g.body.joint(hip,heel,pole,leg.a,leg.b)
  var x=(heel-hip).cross(pole).normalized()
  var thigh=(knee-hip).normalized()
  var shin=(heel-knee).normalized()
  var a=Basis(x,thigh,x.cross(thigh)).orthonormalized()
  var b=Basis(x,shin,x.cross(shin)).orthonormalized()
  var weight=1. if stepping else amount
  fix(leg.upper,pelvis.transposed()*a,weight)
  fix(leg.lower,a.transposed()*b,weight)
  fix(leg.foot,b.transposed()*ankle,weight)
func fix(index,frame,amount):
 var q=frame.get_rotation_quaternion()
 skeleton.set_bone_pose_rotation(index,q if amount>=1. else smoothed[index].slerp(q,amount))

func fall_motion(run,t):
 var fall=smoothstep(.04,.74,t)
 rider.visible=fall<.995 or run.height>.12
 deck.rotation.z=run.fall_side*sin(fall*PI)*.59
 deck.rotation.x=sin(fall*PI)*.31
 deck.position.x=-run.fall_side*fall*.34
 leash.clear_surfaces()
 if fall>.89:return
 var cuff=skeleton.get_bone_global_pose(legs[1].lower)*Vector3(-.032,.345,-.014)
 var plug=deck.transform*Vector3(.0,.086,1.12)
 leash.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
 for i in 20:
  var u=i/19.
  var p=cuff.lerp(plug,u)
  p.x-=sin(u*PI)*(.154+.018*sin(run.age*4.31))
  p.y+=sin(u*TAU)*.035
  leash.surface_set_normal(Vector3.UP)
  leash.surface_add_vertex(p+Vector3(-.007,.004,.0))
  leash.surface_add_vertex(p+Vector3(.007,-.004,.0))
 leash.surface_end()
