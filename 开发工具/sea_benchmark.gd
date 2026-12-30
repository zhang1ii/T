extends SceneTree
# Run these separately. Screenshots involve a GPU readback and must not enter frame statistics.
# godot --resolution 1600x900 --script 开发工具/sea_benchmark.gd -- sandbox shots /absolute/output
# godot --resolution 1600x900 --script 开发工具/sea_benchmark.gd -- sandbox frames /absolute/output
# godot --resolution 1600x900 --script 开发工具/sea_benchmark.gd -- sandbox focus /absolute/output
# godot --resolution 1600x900 --script 开发工具/sea_benchmark.gd -- sandbox harbor /absolute/output
# To measure the full soundscape without external playback use --audio-driver Dummy
# with -- sandbox clear_mix or storm_mix and an output directory.
# tide runs both focus cases in both weathers with audio mixed to Dummy.
# tide_harbor runs the same comparison for camera pans and dusk.
# wharf pairs the same forward berth view in daylight and after sunset.
# wharf_switch warms up in daylight and includes the switch in frame 1.
# Focus measures only mana and tern, keeping the frames.json schema and frame settings.
# For uncapped diagnostics add --disable-vsync --max-fps 0 before --script and use a new folder.

const SIZE := Vector2i(1600, 900)
const STEP := 1.0 / 60.0
const WARMUP := 90
const SAMPLES := 300
const CASES := ["spawn", "mana", "open", "far", "outer", "tern", "surf"]
const HARBOR_CASES := ["mana_pan", "mana_dusk"]
const WHARF_CASES := ["mana", "mana_dusk"]
const FOCUS_CASES := ["mana", "tern"]
const DISTANT := Vector2(12288., -4096.)
var g
var nav
var output: String
var mode: String
var results := {}
var errors: Array[String] = []

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size()!=3 or args[0]!="sandbox" or args[1] not in ["frames","shots","focus","harbor","clear_mix","storm_mix","tide","tide_harbor","wharf","wharf_switch"] or not args[2].is_absolute_path():
  push_error("Expected -- sandbox shots|frames|focus|harbor|clear_mix|storm_mix|tide|tide_harbor|wharf|wharf_switch /absolute/output")
  quit(2)
  return
 if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
  push_error("Requires a real Forward+ display")
  quit(2)
  return
 output=args[2]
 var cases: Array = FOCUS_CASES if args[1]=="focus" else CASES
 if args[1]=="harbor":cases=HARBOR_CASES
 var paired:=args[1] in ["tide","tide_harbor","wharf","wharf_switch"]
 if paired:
  var lenses: Array = FOCUS_CASES if args[1]=="tide" else HARBOR_CASES
  if args[1]=="wharf":lenses=WHARF_CASES
  if args[1]=="wharf_switch":lenses=["mana_switch"]
  cases=[]
  for condition in ["clear","storm"]:
   for lens in lenses:
    cases.append(lens+"_"+condition)
 mode="shots" if args[1]=="shots" else "frames"
 if DirAccess.make_dir_recursive_absolute(output)!=OK:
  push_error("Cannot create "+output)
  quit(2)
  return
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 # Drive exactly one simulation frame per draw. Only wall time between draws enters the FPS.
 g.set_process(false)
 g.set_process_unhandled_input(false)
 nav=g.nav
 for j in 20:await RenderingServer.frame_post_draw
 if not g.diary.read_only or root.size!=SIZE or root.get_texture().get_size()!=Vector2(SIZE):
  push_error("Expected a sandbox and 1600x900 backing surface, got %s / %s"%[root.size,root.get_texture().get_size()])
  quit(2)
  return
 var setup := {
  "godot":Engine.get_version_info().string,"platform":OS.get_name(),"os_version":OS.get_version(),
  "cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name(),
  "driver":RenderingServer.get_current_rendering_driver_name(),"renderer":RenderingServer.get_current_rendering_method(),
  "window_px":[root.size.x,root.size.y],"scale_3d":root.scaling_3d_scale,"taa":root.use_taa,
  "ssao":g.env.ssao_enabled,"glow":g.env.glow_enabled,"vsync":DisplayServer.window_get_vsync_mode(),
  "fps_limit":Engine.max_fps,"sandbox":g.diary.read_only,"mode":mode,"step_s":STEP,
 }
 # Later cases run after the first front would have formed. Pin ordinary
 # comparisons to clear weather without changing older reference projects.
 if "weather" in g and args[1] not in ["clear_mix","storm_mix"]:
  g.weather.select(g.weather.Mode.CLEAR,true)
 if paired or args[1] in ["clear_mix","storm_mix"]:
  if AudioServer.get_driver_name()!="Dummy" or not "soundscape" in g:
   push_error("Mixed weather benchmarks require the soundscape and --audio-driver Dummy")
   await g.leave_scene(2)
   return
  var stormy:=args[1]=="storm_mix"
  g.weather.select(g.weather.Mode.STORM if stormy else g.weather.Mode.CLEAR,true)
  g.quiet=false
  g.soundscape.sync()
  setup.audio_driver=AudioServer.get_driver_name()
  setup.weather="晴朗 / 雷暴" if paired else g.weather.label()
 print("SEA BENCH ",JSON.stringify(setup))
 if mode=="shots":
  await shots()
 else:
  setup.warmup=WARMUP
  setup.samples=SAMPLES
  for id in cases:
   if paired:
    var storm:bool=id.ends_with("_storm")
    g.weather.select(g.weather.Mode.STORM if storm else g.weather.Mode.CLEAR,true)
    var lens:String=id.trim_suffix("_storm").trim_suffix("_clear")
    await measure(lens)
    if results.has(lens):
     results[id]=results[lens]
     results.erase(lens)
   else:await measure(id)
 if results.size()!=(shot_count() if mode=="shots" else cases.size()):errors.append("Incomplete run")
 var file:=FileAccess.open(output.path_join(mode+".json"),FileAccess.WRITE)
 if file:
  file.store_string(JSON.stringify({"settings":setup,"results":results,"errors":errors},"  "))
  file.close()
 else:errors.append("Cannot write report")
 print("SEA ",mode," ",results.size()," cases, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

func shot_count() -> int:
 return 28

func place(p:Vector2,t:float,tern:=false,docked:=false) -> void:
 if g.surf.active:g.surf.leave()
 g.set_sun(false)
 nav.stop()
 if "anchored" in nav:nav.anchored=true
 nav.tern=tern
 nav.moored=-1
 nav.point=p
 nav.course=0.
 if docked:nav.moor(0)
 nav.find_nearby()
 g.clock=t
 g.voyage.reset_position()
 g.site.refresh()
 g._process(.0)

func sail(direction:Vector2) -> void:
 # A straight test leg outside the ports, using the game's autopilot and throttle.
 nav.steering=true
 if "anchored" in nav:nav.anchored=false
 nav.course=nav.angle(direction)
 nav.target=3
 nav.route=[nav.point+direction.normalized()*250.]
 nav.cruise=true
 g.voyage.helm_view()

func ride() -> bool:
 var spot=g.surf.sea.spots[0]
 place(spot.at(48.,-12.5),6.)
 g.surf.begin()
 if not g.surf.active:return false
 g.surf.key(KEY_W,true)
 for i in 750:
  g._process(STEP)
  if g.surf.run.elapsed>.95:
   g.surf.key(KEY_W,false)
   return true
 return false

func state() -> Dictionary:
 var cam:Vector3=g.camera.global_position
 var aim:Vector3=-g.camera.global_basis.z
 var state_ := {
  "time_s":g.clock,"eye":[cam.x,cam.y,cam.z],"direction":[aim.x,aim.y,aim.z],"fov":g.camera.fov,
  "boat":[nav.point.x,nav.point.y],"course_rad":nav.course,"speed_m_s":nav.speed,
  "tern":nav.tern,"moored":nav.moored,"dusk":g.evening,"reflection":g.reflection.enabled,
 }
 if g.surf.active:
  state_.surf_phase=g.surf.run.phase
  state_.surf_speed=g.surf.run.speed
  state_.tube=g.surf.run.tube
 return state_

func black_pixels(img:Image) -> int:
 # A depth/colour mismatch on displaced water shows as clusters of (0,0,0).
 # None of the controlled views has black bars or an intentionally black sky.
 if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
 var data:=img.get_data()
 var total:=0
 var at:=data.find(0)
 while at>=0:
  at-=at%4
  if data[at]==0 and data[at+1]==0 and data[at+2]==0:total+=1
  at=data.find(0,at+4)
 return total

func pair(id:String,eye:Vector3,aim:Vector3,fov:=65.) -> void:
 # Lock both world-space camera and time. Allow TAA and reflection buffers to settle.
 for dusk in [false,true]:
  g.set_sun(dusk)
  g._process(.0)
  g.camera.look_at_from_position(eye,aim)
  # External cameras see the whole deckhand. Keep the first-person mask in the cabin.
  g.camera.set_cull_mask_value(g.body.HEAD_LAYER,id in ["raft","south","outer","crossing","wake","tube","mana","beach"])
  g.camera.fov=fov
  g.reflection.tick()
  for j in 18:await RenderingServer.frame_post_draw
  var name:=id+("_dusk" if dusk else "_day")
  var img:=root.get_texture().get_image()
  if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(name+".png"))!=OK:
   errors.append("Capture failed "+name)
   continue
  results[name]=state()
  var count:=black_pixels(img)
  results[name].black_pixels=count
  if count>8:errors.append("%s has %d pure black pixels"%[name,count])
  print("SHOT ",name," t=",g.clock)

func shots() -> void:
 g.voyage.hud.visible=false
 place(Vector2.ZERO,3.7)
 await pair("spawn",Vector3(.065,2.,1.445),Vector3(.065,.24,-10.95))
 place(nav.BERTH[0],6.7,false,true)
 await pair("mana",Vector3(1.28,2.21,-51.2),Vector3(5.95,.98,-62.1),61.)
 await pair("beach",Vector3(20.32,1.84,-72.45),Vector3(9.3,.32,-68.9),62.)
 place(Vector2(111.,-171.),8.1)
 await pair("reef",Vector3(127.,2.86,-167.),Vector3(143.,.56,-193.),56.)
 place(Vector2(17.,-13.),11.5)
 await pair("nearshore",Vector3(15.,2.2,-18.),Vector3(1.,.28,-55.),54.)
 place(Vector2(944.,521.),13.2)
 await pair("open",Vector3(944.,2.36,516.),Vector3(962.,.1,477.),58.)
 await pair("raft",Vector3(949.6,1.11,517.4),Vector3(944.,.45,521.),49.)
 place(DISTANT,13.2)
 await pair("far",nav.world(DISTANT+Vector2(0.,-5.),2.36),nav.world(DISTANT+Vector2(18.,-44.),.1),58.)
 var south=g.surf.sea.spots[0]
 var outer=g.surf.sea.spots[1]
 place(south.at(110.,-23.),11.268)
 await pair("south",nav.world(south.at(95.,-31.),3.4),nav.world(south.at(131.,-.4),4.),54.)
 place(outer.at(96.,-18.),53.81)
 await pair("outer",nav.world(outer.at(109.,-28.),3.5),nav.world(outer.at(136.,-2.),5.9),57.)
 await pair("tube",nav.world(outer.at(123.,-2.4),3.),nav.world(outer.at(144.,-1.7),3.15),75.)
 place(outer.at(128.,-60.),49.,true)
 sail(outer.side)
 for i in 289:g._process(STEP)
 await pair("crossing",nav.world(outer.at(115.,-14.),4.7),nav.world(outer.at(128.,-1.),3.1),59.)
 place(Vector2(944.,521.),7.,true)
 sail(Vector2.UP)
 for i in 300:g._process(STEP)
 await pair("wake",Vector3(956.,6.4,473.),Vector3(944.,.52,463.),61.)
 if ride():
  for i in 200:g._process(STEP)
  # Original south ride at 13.9333 s. Do not move the comparison lens
  # when the board follows the new offshore swell.
  var base_eye:=Vector3(-87.14756,1.8942093,15.479317)
  await pair("rider",base_eye,base_eye+Vector3(-.4258802,.06253525,.9026159),66.7607)
 else:errors.append("Cannot ride the southern break")

func measure(id:String) -> void:
 var outer=g.surf.sea.spots[1]
 match id:
  "spawn":place(Vector2.ZERO,3.7)
  "mana":place(nav.BERTH[0],6.7,false,true)
  "mana_pan","mana_dusk","mana_switch":
   place(nav.BERTH[0],6.7,false,true)
   g.yaw=0.
   if id=="mana_dusk":g.voyage.sunset()
  "open","far":
   place(DISTANT if id=="far" else Vector2(944.,521.),13.2)
   sail(Vector2.UP)
  "outer":
   place(outer.at(105.,-17.),50.5)
   nav.course=nav.angle(outer.at(135.,.0)-nav.point)
  "tern":
   place(outer.at(128.,-60.),49.,true)
   sail(outer.side)
  "surf":
   if not ride():
    errors.append("Cannot ride the southern break")
    return
 for i in WARMUP:
  g._process(STEP)
  await RenderingServer.frame_post_draw
 var initial:=state()
 var durations:=PackedInt64Array()
 durations.resize(SAMPLES)
 var draws:=0.
 var primitives:=0.
 var objects:=0.
 var slow:=0
 var stutters:=0
 var started:=Time.get_ticks_usec()
 var previous:=started
 if id=="mana_switch":g.voyage.sunset()
 for i in SAMPLES:
  # A continuous look left and right from the moored raft. Cross sector
  # boundaries at normal speed without modifying the hull or the lens.
  if id=="mana_pan":g.yaw=deg_to_rad(72.)*sin(TAU*float(i+1)/SAMPLES)
  g._process(STEP)
  await RenderingServer.frame_post_draw
  var now:=Time.get_ticks_usec()
  var us:=now-previous
  durations[i]=us
  previous=now
  if us>33333:slow+=1
  if us>50000:stutters+=1
  draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
  primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
  objects+=Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
 var mean:=(previous-started)*.001/SAMPLES
 var sorted:=durations.duplicate()
 sorted.sort()
 var result:={
  "fps":1000./mean,"mean_ms":mean,"p95_ms":sorted[ceili(.95*SAMPLES)-1]*.001,
  "max_ms":sorted[-1]*.001,"over_33ms":slow,"over_50ms":stutters,
  "draw_calls":draws/SAMPLES,"primitives":primitives/SAMPLES,"objects":objects/SAMPLES,
  "initial":initial,"final":state(),
 }
 if root.size!=SIZE or draws<=0. or primitives<=0.:errors.append("Invalid render "+id)
 if id=="mana_switch" or id=="mana_dusk":
  if initial.dusk!=(id=="mana_dusk") or not g.evening or not g.lit:errors.append("Wrong lighting transition")
  for fixture in g.site.lamp_points:
   if not fixture.visible:errors.append("Dark fixture "+str(fixture.get_path()))
 if id=="surf" and g.surf.run.phase!=g.surf.run.Phase.RIDING:errors.append("Ride interrupted")
 if id in ["open","far","tern"] and not nav.cruise:errors.append("Drive interrupted "+id)
 print("FRAMES ",id," ",JSON.stringify(result))
 result.frame_us=Array(durations)
 results[id]=result
