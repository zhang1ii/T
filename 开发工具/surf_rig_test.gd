extends SceneTree
# Measures poses in board space so moving waves do not mask a sliding foot.
var g
var s
var rig
var bones
var previous={}
var faults=[]
var count=0
var worst=0.
var twist=0.
var worst_bone=""
var root_step=0.
var samples=0
var min_hip=2.
var max_hip=0.
var high=0.
var low=0.
func _initialize():call_deferred("start")
func check(ok,label):
 count+=1
 if not ok:faults.append(label)
func at(k):return bones.get_bone_global_pose(bones.find_bone(k))
func measure(grounded=true):
 samples+=1
 if grounded:
  for j in 2:
   var leg=rig.legs[j]
   var foot=bones.get_bone_global_pose(leg.foot)
   worst=maxf(worst,foot.origin.distance_to(rig.ANKLES[j]))
   if foot.basis.y.distance_to(leg.fixed.y)>.001:faults.append("foot roll")
 var p=at("Hips").origin
 min_hip=minf(min_hip,p.y)
 max_hip=maxf(max_hip,p.y)
 if previous.has("origin"):root_step=maxf(root_step,p.distance_to(previous.origin))
 previous.origin=p
 for i in bones.get_bone_count():
  var q=bones.get_bone_pose_rotation(i)
  if not q.is_finite() or not q.is_normalized():
   faults.append("invalid "+bones.get_bone_name(i))
   return
  if previous.has(i):
   var step=rad_to_deg(previous[i].angle_to(q))
   if step>twist:
    twist=step
    worst_bone=str(bones.get_bone_name(i)," @ ",samples)
  previous[i]=q
func advance(n):
 for j in n:
  g._process(1./30.)
  measure(s.run.phase!=s.Ride.Phase.FALLEN)
func turn(code,ticks):
 s.key(code,true)
 advance(ticks)
 s.key(code,false)
func start():
 if not OS.get_cmdline_user_args().has("sandbox"):
  push_error("Run with -- sandbox")
  quit(2)
  return
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 s=g.surf
 s.begin()
 rig=s.rig
 bones=rig.skeleton
 check(bones.get_bone_count()==34 and rig.rider.skin!=null,"skinned rig")
 check(rig.rider.skin.get_bind_count()==34,"binds for all bones")
 for key in ["Balance","Trim","Pump","Heel","Toe","Air","SpillLeft","SpillRight","Celebrate"]:
  var clip=rig.clips.get(key)
  check(clip and clip.root>=0 and clip.anim.length>1. and not clip.tracks.has(-1),"Blender action "+key)
 advance(132)
 check(max_hip-min_hip>.036,"breathing and shifts of weight")
 var paused=at("Hand_L")
 s.key(KEY_SPACE,true)
 advance(12)
 s.key(KEY_P,true)
 paused=at("Hand_L")
 advance(14)
 check(at("Hand_L").is_equal_approx(paused),"hold every bone in photo mode")
 s.key(KEY_P,true)
 turn(KEY_D,15)
 high=at("Ribs").origin.x
 turn(KEY_A,30)
 low=at("Ribs").origin.x
 check(high-low>.22,"rider leans into both turns")
 turn(KEY_D,16)
 advance(16)
 s.key(KEY_W,true)
 advance(16)
 s.key(KEY_SPACE,true)
 advance(3)
 check(s.run.height==0. and s.run.takeoff>0.,"compression before pop")
 var crouch=at("Hips").origin.y
 advance(5)
 check(s.run.height>.15 and at("Hips").origin.y>crouch+.08,"extend on takeoff")
 var launch=at("Hips").origin.y
 advance(10)
 check(s.run.height>.6 and at("Hips").origin.y<launch-.06,"tuck at apex")
 for i in 26:
  advance(1)
  if s.run.landings==1:break
 var landing=at("Hips").origin.y
 advance(5)
 check(landing-at("Hips").origin.y>.07,"knees absorb contact")
 advance(14)
 check(s.run.phase==s.Ride.Phase.RIDING and s.run.landings==1,"complete jump")
 for i in 5:
  turn(KEY_A,11)
  turn(KEY_D,11)
  turn(KEY_D,7)
  turn(KEY_A,7)
 check(s.run.phase==s.Ride.Phase.RIDING,"rapid reversals")
 check(worst<.001,"planted contacts")
 check(twist<33.,"continuous joint rotations")
 check(root_step<.094,"continuous hip")
 print("RIG ",samples," frames  max foot drift ",worst*1000.," mm   root step ",root_step," m   max angle ",twist,"° / frame at ",worst_bone,"   rail span ",high-low)
 for side in [-1.,1.]:
  previous.clear()
  s.begin()
  s.key(KEY_SPACE,true)
  turn(KEY_A if side<0 else KEY_D,103)
  check(s.run.phase==s.Ride.Phase.FALLEN and not rig.rider.visible and rig.deck.visible,"board separates")
 previous.clear()
 s.begin()
 s.run.launch()
 s.run.distance=s.run.LENGTH-.04
 s.run.next_gate=s.run.GATES.size()
 advance(154)
 check(at("Hand_L").origin.y>at("Head").origin.y and at("Hand_R").origin.y>at("Head").origin.y,"raise arms at finish")
 check(worst<.001,"contact through celebration")
 print("RIG RESULT ",count," checks ",faults.size()," issues ",faults.slice(0,8))
 await g.leave_scene()
 quit(1 if faults else 0)
