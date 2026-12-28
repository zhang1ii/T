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
var knees=1.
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
 if rig.prone>0. and s.run.phase==s.Ride.Phase.RIDING:
  for part in ["Shin_L","Shin_R"]:knees=minf(knees,at(part).origin.y)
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
  measure(s.run.phase==s.Ride.Phase.RIDING and rig.prone==.0)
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
 g.set_process_unhandled_input(false)
 s=g.surf
 g.nav.point=g.nav.waypoint(g.nav.FIRST_BREAK)
 g.nav.course=g.nav.angle(g.nav.point)
 g.clock=6.
 g._process(1./30.)
 s.begin()
 rig=s.rig
 bones=rig.skeleton
 check(bones.get_bone_count()==34 and rig.rider.skin!=null,"skinned rig")
 check(rig.rider.skin.get_bind_count()==34,"binds for all bones")
 for key in ["Balance","Trim","Pump","Heel","Toe","Air","SpillLeft","SpillRight","Celebrate"]:
  var clip=rig.clips.get(key)
  check(clip and clip.root>=0 and clip.anim.length>1. and not clip.tracks.has(-1),"Blender action "+key)
 advance(12)
 check(rig.prone==1. and at("Head").origin.z<at("Hips").origin.z-.5,"lying along the board")
 s.key(KEY_W,true)
 var span=0.
 for i in 29:
  advance(1)
  span=maxf(span,absf(at("Hand_L").origin.z-at("Hand_R").origin.z))
 check(span>.49,"alternate arm strokes")
 for i in 340:
  if s.run.elapsed>.7:break
  advance(1)
 s.key(KEY_W,false)
 check(rig.prone==0. and at("Hips").origin.y>.54 and at("Head").origin.y>1.,"stand on the catch")
 print("POP UP ",samples," root ",root_step," rotation ",twist," at ",worst_bone)
 check(root_step<.094 and twist<33.,"continuous push up")
 check(knees>.079,"knees clear deck")
 root_step=0.
 twist=0.
 min_hip=2.
 max_hip=0.
 advance(83)
 check(max_hip-min_hip>.036,"breathing and shifts of weight")
 s.key(KEY_P,true)
 var paused=at("Hand_L")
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
 s.key(KEY_W,false)
 for side in [-1.,1.]:
  var key=KEY_S if side<0 else KEY_D
  s.key(key,true)
  for i in 160:
   advance(1)
   if s.run.phase==s.Ride.Phase.FALLEN:break
  s.key(key,false)
  print("SPILL ",side," phase ",s.run.phase," s ",s.run.s," u ",s.run.cross_wave," time ",s.run.elapsed)
  var where=s.run.point()
  advance(24)
  check(s.run.phase==s.Ride.Phase.FALLEN and not rig.rider.visible and rig.deck.visible,"board separates")
  advance(20)
  check(rig.rider.visible and rig.prone>.99 and s.run.point().distance_to(where)<16.,"climb onto same board")
  s.key(KEY_W,true)
  for i in 410:
   advance(1)
   if s.run.elapsed>1.:break
  s.key(KEY_W,false)
  check(rig.prone==0. and s.run.phase==s.Ride.Phase.RIDING,"stand again")
 check(worst<.001,"restore contact after recovery")
 print("RIG RESULT ",count," checks ",faults.size()," issues ",faults.slice(0,8))
 await g.leave_scene(1 if faults else 0)
