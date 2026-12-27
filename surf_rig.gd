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
var leash=ImmediateMesh.new()
var frame_origin=Vector3.ZERO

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
  var name_=skeleton.get_bone_name(i).get_slice("_",0)
  var rate=25.
  if name_ in ["Clavicle","UpperArm"]:rate=18.
  elif name_ in ["Forearm","Wrist"]:rate=15.
  elif name_ in ["Hand","Thumb","Index","Middle","Ring","Little"]:rate=12.
  lag.append(rate)
  target.append(Quaternion.IDENTITY)
  smoothed.append(Quaternion.IDENTITY)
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

func make_float(holder):
 var buoy=marker.duplicate()
 holder.add_child(buoy)
 return buoy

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

func pose(run,dt,snap):
 if not snap and dt<=0.:return
 var riding=run.phase==run.Phase.RIDING
 var fallen=run.phase==run.Phase.FALLEN
 var done=run.phase==run.Phase.FINISHED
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
 balance=balance.lerp(up,1.-exp(-dt*8.3)).normalized()
 pressure=lerpf(pressure,run.bank,1.-exp(-dt*10.5))
 gaze=lerpf(gaze,intent,1.-exp(-dt*12.))
 drive=lerpf(drive,pumping,1.-exp(-dt*5.1))
 time+=dt*(.78+run.speed*.027)
 var ready=1.-smoothstep(.0,.66,run.elapsed)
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
 if done:
  var finish=t if t<2.4 else 2.4+fposmod(t-2.4,1.2)
  layer("Celebrate",finish,smoothstep(0.,.59,t),false)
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
 frame_origin=center if snap else frame_origin.lerp(center,1.-exp(-dt*32.))
 for i in target.size():
  var q=target[i] if snap else smoothed[i].slerp(target[i],1.-exp(-dt*lag[i]))
  smoothed[i]=q.normalized()
  skeleton.set_bone_pose_rotation(i,smoothed[i])
 plant(hold)
 fall_motion(run,t if fallen else 0.)

func plant(amount):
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
  var knee=g.body.joint(hip,heel,pole,leg.a,leg.b)
  var x=(heel-hip).cross(pole).normalized()
  var thigh=(knee-hip).normalized()
  var shin=(heel-knee).normalized()
  var a=Basis(x,thigh,x.cross(thigh)).orthonormalized()
  var b=Basis(x,shin,x.cross(shin)).orthonormalized()
  fix(leg.upper,pelvis.transposed()*a,amount)
  fix(leg.lower,a.transposed()*b,amount)
  fix(leg.foot,b.transposed()*leg.fixed,amount)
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
