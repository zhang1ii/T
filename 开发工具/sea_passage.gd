extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --audio-driver Dummy --script 开发工具/sea_passage.gd -- sandbox preview /absolute/folder
# Use "sequence" for 750 lossless frames at 30 Hz, "rehearse" with --headless
# for an isolated run without images. A final argument may name a single shot.
# Captures and playback timings are independent of performance measurements.
const PLAN={"south":120,"raft":120,"tern":120,"turn":120,"rider":150,"mana":120}
const RATE=30
const BREAK=preload("res://surf_break.gd")
var south:BREAK
var outer:BREAK
var start_point:=Vector2.ZERO
var shot:=""
var index:=0
var capturing:=false

func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size() not in [3,4] or args[0]!="sandbox" or args[1] not in ["rehearse","preview","sequence"] or not args[2].is_absolute_path() or (args.size()==4 and not PLAN.has(args[3])):
  push_error("Expected -- sandbox rehearse|preview|sequence /absolute/output [south|raft|tern|turn|rider|mana]")
  quit(2)
  return
 mode=args[1]
 output=args[2]
 capturing=mode!="rehearse"
 if capturing and (DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus"):
  push_error("Requires a real Forward+ display")
  quit(2)
  return
 if not capturing:root.size=SIZE
 if DirAccess.make_dir_recursive_absolute(output)!=OK:
  push_error("Cannot create "+output)
  quit(2)
  return
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 g.voyage.hud.visible=false
 nav=g.nav
 south=g.surf.sea.spots[0]
 outer=g.surf.sea.spots[1]
 if capturing:
  for j in 20:await RenderingServer.frame_post_draw
 if not g.diary.read_only or not g.sandbox or root.size!=SIZE or (capturing and root.get_texture().get_size()!=Vector2(SIZE)):
  push_error("Expected isolated 1600x900 scene")
  await g.leave_scene(2)
  return
 var info:={"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
   "gpu":RenderingServer.get_video_adapter_name(),"size":[SIZE.x,SIZE.y],"step_s":STEP,"fps":RATE,
   "mode":mode,"read_only":g.diary.read_only,"shots":[]}
 for id:String in PLAN:
  if args.size()==4 and args[3]!=id:continue
  var entry:=await film(id,PLAN[id])
  info.shots.append(entry)
  if not errors.is_empty():break
 info.frames=index
 info.errors=errors
 store_report("passage",info)
 print("PASSAGE ",mode," ",index," frames, ",errors.size()," errors ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

func store_report(name:String,data:Variant):
 var file:=FileAccess.open(output.path_join(name+".json"),FileAccess.WRITE)
 if file:
  file.store_string(JSON.stringify(data,"  "))
  file.close()
 else:errors.append("Cannot write "+name+".json")

func prepare()->bool:
 g.camera.set_cull_mask_value(g.body.HEAD_LAYER,false)
 g.camera.fov=65.
 match shot:
  "south":
   place(south.at(110.,-23.),9.268)
  "raft":
   # Same free-drift beam encounter as boat_motion_test. No displacement
   # or course command after this instant. The bow is across the wave.
   place(outer.at(136.,3.),outer.arrival(8,136.)-1.)
   nav.stop()
   nav.course=nav.angle((outer.line*.46-outer.side).rotated(PI*.5))
   g.motion.sync(nav,g.ocean,g.clock)
  "tern":
   var speed:float=nav.TERN_BOOST
   place(outer.at(128.,0.)-outer.side*speed*2.,outer.arrival(7,128.)-2.,true)
   nav.unmoor()
   nav.course=nav.angle(outer.side)
   nav.speed=speed
   g.motion.sync(nav,g.ocean,g.clock)
   g.voyage.helm_view()
  "turn":
   place(Vector2(944.,521.),7.,true)
   sail(Vector2.UP)
   for i in 192:g._process(STEP)
  "rider":
   if not ride():return false
   for i in 70:g._process(STEP)
  "mana":
   place(nav.BERTH[0],6.7,false,true)
   g.set_sun(true)
   g.site.lights()
   g.site.refresh()
 start_point=nav.point
 g._process(0.)
 return true

func advance(tick:int):
 if shot=="tern":
  # Supply command speed just as boat_views does. Wave drag, lateral
  # forces, heading, spring arm and water contact are still solved live.
  nav.speed=nav.TERN_BOOST
 if shot=="turn" and tick==56:nav.route=[nav.point+Vector2(143.,-36.)]
 g._process(STEP)

func aerial(eye:Vector3,aim:Vector3,lens:float):
 g.camera.look_at_from_position(eye,aim)
 g.camera.fov=lens
 g.camera.set_cull_mask_value(g.body.HEAD_LAYER,true)
 g.reflection.tick()

func frame_lens(u:float):
 match shot:
  "south":
   aerial(nav.world(south.at(93.+4.*u,-32.+2.*u),3.6-.4*u),nav.world(south.at(128.+6.*u,-.4),4.),54.)
  "raft":
   var delta:Vector2=nav.point-start_point
   # Track the open end of the roll, dipping into the pocket for the
   # impact and pulling away on release. The hull is drifting freely.
   var push:=smoothstep(.0,.56,u)
   var back:=smoothstep(.62,1.,u)
   var eye:Vector3=nav.world(outer.at(156.-7.*push,-4.6+4.*push-8.4*back)+delta*.81,5.-2.35*push+3.5*back)
   aerial(eye,nav.world(start_point+delta*.77,1.6+g.motion.heave*.73),48.)
  "turn":
   var eye:Vector3=nav.world(nav.point+Vector2(2.,14.),23.4)
   aerial(eye,nav.world(nav.point+Vector2(-4.,4.),.24),60.)
  "mana":
   aerial(Vector3(3.2-1.6*u,2.94-.52*u,-46.3-2.3*u),Vector3(5.86,.95,-61.5),56.)
  # Keep the game's actual boat and surf cameras for the other two shots.

func film(id:String,count:int)->Dictionary:
 shot=id
 var entry:={"id":id,"count":count,"duration_s":float(count)/RATE,"start_frame":index,"captures":[]}
 if not prepare():
  errors.append("Could not set up "+id)
  return entry
 frame_lens(0.)
 if capturing:
  for i in 18:await RenderingServer.frame_post_draw
 var timeline:=[]
 var peak:=-INF
 var yaw:=0.
 var course:float=nav.course
 var min_clear:=INF
 var max_tube:=0.
 var time:float=g.clock
 for j in count:
  advance(j*2)
  advance(j*2+1)
  frame_lens(float(j)/(count-1))
  if capturing:await RenderingServer.frame_post_draw
  var sample:=state()
  var lens:Vector3=g.camera.global_position
  sample.frame=index
  sample.heave=g.motion.heave
  sample.pitch=g.motion.pitch
  sample.roll=g.motion.roll
  sample.impact=g.motion.impact
  sample.wake_knots=g.wake.count
  sample.eye_clearance=lens.y-g.surface_y(Vector2(lens.x,lens.z))
  sample.anchored=g.anchored()
  sample.speed_over_ground=g.motion.velocity.length()
  timeline.append(sample)
  peak=maxf(peak,g.motion.heave)
  yaw=maxf(yaw,rad_to_deg(absf(angle_difference(course,nav.course))))
  min_clear=minf(min_clear,sample.eye_clearance)
  max_tube=maxf(max_tube,sample.get("tube",0.))
  if capturing and (mode=="sequence" or j in [0,count/4,count/2,count*3/4,count-1]):
   var img:=root.get_texture().get_image()
   var filename:="frame_%04d.png"%index if mode=="sequence" else id+"_%03d.png"%j
   if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(filename))!=OK:
    errors.append("Capture failed "+filename)
    break
   entry.captures.append(filename)
  index+=1
 var travel:float=start_point.distance_to(nav.point)
 if absf(g.clock-time-count*2.*STEP)>.0001:errors.append(id+" inconsistent sea time")
 if min_clear<.1:errors.append(id+" submerged camera")
 if shot=="raft" and (travel<10. or nav.speed!=0. or g.anchored() or yaw<8.):errors.append(id+" no beam strike")
 if shot=="tern" and (peak<8. or not nav.steering):errors.append(id+" did not cross crest")
 if shot=="turn" and (yaw<50. or g.wake.count<8):errors.append(id+" no wake in turn")
 if shot=="rider" and (max_tube<.65 or g.surf.run.phase!=1):errors.append(id+" did not ride the tube")
 if shot=="mana" and (not g.evening or nav.moored!=0):errors.append(id+" not docked")
 entry.start_s=time
 entry.end_s=g.clock
 entry.boat_travel_m=travel
 entry.max_yaw_deg=yaw
 entry.max_heave_m=peak
 entry.min_eye_clearance_m=min_clear
 entry.max_tube=max_tube
 entry.log=id+".json"
 store_report(id,timeline)
 print("SHOT %s %.2f s travel %.2f m yaw %.2f deg lift %.2f m lens %.2f m tube %.2f"%[id,entry.duration_s,travel,yaw,peak,min_clear,max_tube])
 return entry
