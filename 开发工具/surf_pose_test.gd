extends SceneTree
# Run the actual session, input, imported skeleton and moving ocean together.
# Measure feet in deck space, the trailing fingertip against the world surface.
const DT=1./30.
# Distances from the finger roots to the tips in surf_armature.py.
const FINGERS={"Index_R":.077,"Middle_R":.081,"Ring_R":.075,"Little_R":.063,"Thumb_R":.062}
var g
var surf
var rig
var run
var bones:Skeleton3D
var deck:TriangleMesh
var previous={}
var checks:=0
var faults=[]
var drift:=.0
var twist:=.0
var step:=.0
var clearance:=1.
var contacts:=0
var contact_error:=.0
var wrapped:=0
var crosses_deck:=false
var valid:=true

func _initialize():call_deferred("start")

func check(ok:bool,label:String):
 checks+=1
 if not ok:faults.append(label)

func joint(key:String)->Vector3:
 return bones.get_bone_global_pose(rig.joints[key]).origin

func sample():
 g._process(DT)
 var hip:=joint("Hips")
 if previous.has("hip"):step=maxf(step,hip.distance_to(previous.hip))
 previous.hip=hip
 for i in bones.get_bone_count():
  var q:=bones.get_bone_pose_rotation(i)
  valid=valid and q.is_finite() and q.is_normalized()
  if previous.has(i):twist=maxf(twist,rad_to_deg(previous[i].angle_to(q)))
  previous[i]=q
 for j in 2:
  var foot:=bones.get_bone_global_pose(rig.legs[j].foot)
  drift=maxf(drift,foot.origin.distance_to(rig.ANKLES[j]))
  valid=valid and foot.basis.is_equal_approx(rig.legs[j].fixed)
 clearance=minf(clearance,minf(joint("Shin_L").y,joint("Shin_R").y))
 var tip:Vector3=rig.trail_fingertip()
 var local_tip:Vector3=rig.to_local(tip)
 # Test every finger against the imported board, including tapered rails.
 if joint("Hand_R").y<.25:
  for digit in FINGERS:
   var finger:=bones.get_bone_global_pose(rig.joints[digit])
   var end:Vector3=finger.origin+finger.basis.y*FINGERS[digit]
   if not deck.intersect_segment(finger.origin,end).is_empty():crosses_deck=true
 if run.hand_drag>.9 and local_tip.x>.48:
  var surface:float=g.surface_y(Vector2(tip.x,tip.z))
  contact_error+=absf(tip.y-surface)
  contacts+=1
 # At the grab point the board is 61 cm wide. The knuckles stay out,
 # fingertips turn underneath, and the other arm points past the front foot.
 if run.grab>.99 and joint("Middle_R").x>.31 and joint("Hand_L").z<-.36:
  if local_tip.x<.302 and local_tip.y<-.025 and absf(local_tip.z)<.19:wrapped+=1

func start():
 if not OS.get_cmdline_user_args().has("sandbox"):
  push_error("Run with -- sandbox")
  quit(2)
  return
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 surf=g.surf
 g.nav.point=g.nav.waypoint(g.nav.FIRST_BREAK)
 g.nav.course=g.nav.angle(g.nav.point)
 g.clock=6.
 g._process(DT)
 surf.begin()
 run=surf.run
 rig=surf.rig
 bones=rig.skeleton
 deck=rig.deck.mesh.generate_triangle_mesh()
 check(not deck.intersect_segment(Vector3.UP,Vector3.DOWN).is_empty(),"deck in skeleton space")
 surf.key(KEY_W,true)
 for i in 360:
  g._process(DT)
  if run.elapsed>.7:break
 surf.key(KEY_W,false)
 check(run.phase==run.Phase.RIDING and rig.prone==0.,"stood up")
 var trim:=joint("Hips")
 surf.key(KEY_SHIFT,true)
 for i in 32:sample()
 check(run.charge>.99 and trim.y-joint("Hips").y>.14,"deep crouch under load")
 check(contacts>=8 and contact_error/contacts<.045,"trailing fingers skim real water")
 var finger:Vector3=rig.trail_fingertip()
 rig.pose(run,.0,false)
 check(finger.is_equal_approx(rig.trail_fingertip()),"pose stays frozen without a delta")
 surf.key(KEY_SHIFT,false)
 surf.key(KEY_SPACE,true)
 surf.key(KEY_SPACE,false)
 surf.key(KEY_E,true)
 surf.key(KEY_D,true)
 for i in 75:
  sample()
  if run.spin>5.35:surf.key(KEY_D,false)
  if run.landings>0:break
 surf.key(KEY_E,false)
 surf.key(KEY_D,false)
 check(not crosses_deck,"hand reaches around the rail without crossing the deck")
 check(wrapped>=5,"fingers curl beneath the rail during a spin")
 check(run.phase==run.Phase.RIDING and run.last_rotation==360,"land a full rotation")
 var touchdown:=joint("Hips")
 for i in 5:sample()
 var bent:=joint("Hips")
 check(touchdown.y-bent.y>.09 and run.compression>.4,"absorb impact through knees")
 for i in 18:sample()
 check(joint("Hips").y-bent.y>.11,"extend after landing")
 check(valid and drift<.001,"rotations and foot contact stay valid")
 check(clearance>.13,"knees stay clear of deck")
 check(twist<33. and step<.094,"continuous joints and hip during trick transitions")
 print("SURF POSE ",checks," checks, ",faults.size()," issues ",faults,
  " touch frames ",contacts," mean error ",contact_error/maxi(1,contacts),
  " grip frames ",wrapped," foot drift ",drift," knee height ",clearance,
  " hip step ",step," angle ",twist)
 await g.leave_scene(1 if faults else 0)
