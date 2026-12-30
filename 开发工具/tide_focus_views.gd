extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --script 开发工具/tide_focus_views.gd -- sandbox shots /absolute/output
# godot --headless --script 开发工具/tide_focus_views.gd -- sandbox logic /absolute/output
# Simulate at 60 Hz without changing the live lens. Only the selected poses
# wait for TAA and readback. Use sea_benchmark.gd separately for timing.
const SKY:=["clear","storm"]
const PORT:={90:"day",120:"left",150:"right",180:"dusk"}
const COURSE:={120:"approach",211:"sky",310:"climb",351:"crest",375:"impact"}
const BOOST:={114:"entry",142:"landing",176:"lip"}
const SETTLE:=18
const COLUMNS:=[
 "game_s","x","z","heading","speed","heave","pitch","roll","vertical","pitch_rate","roll_rate",
 "yaw_rate","drift_x","drift_z","impact","side_hit","contact","slope","projection",
 "h1","h2","h3","h4","h5","h6","h7","contact1","contact2","contact3","contact4","contact5","contact6","contact7",
 "eye_x","eye_y","eye_z","back_x","back_y","back_z","up_x","up_y","up_z","fov","dusk",
 "wind_x","wind_z","cloud","rain","storm","flash","bolts","thunder","weather_s","strike_x","strike_y","strike_z",
 "light_energy","fog","rain_count","rain_x","rain_z","wake_count","spray_count"]
var tracks:={}
var logic:=false

func run()->void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=3 or args[0]!="sandbox" or args[1] not in ["shots","logic"] or not args[2].is_absolute_path():
  push_error("Expected -- sandbox shots|logic /absolute/output")
  quit(2)
  return
 if args[1]=="shots":
  await super.run()
  return
 logic=true
 output=args[2]
 if DisplayServer.get_name()!="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
  quit(2)
  return
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 nav=g.nav
 if g.diary.read_only:await shots()
 if results.size()!=shot_count():errors.append("Incomplete replay")
 print("TIDE FOCUS ",results.size()," cases, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

func shot_count()->int:
 return SKY.size()*(PORT.size()+COURSE.size()+BOOST.size())

func frame()->Array:
 var m=g.motion
 var t:Transform3D=g.camera.global_transform
 var w=g.weather
 var r=g.weather_fx
 var data:=[g.clock,nav.point.x,nav.point.y,nav.course,nav.speed,m.heave,m.pitch,m.roll,
  m.vertical,m.pitch_rate,m.roll_rate,m.yaw_rate,m.drift.x,m.drift.y,m.impact,m.side_hit,m.contact,m.grade,m.projected]
 data.append_array(Array(m.heights))
 data.append_array(Array(m.contacts))
 data.append_array([t.origin.x,t.origin.y,t.origin.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,
  t.basis.y.x,t.basis.y.y,t.basis.y.z,g.camera.fov,int(g.evening),
  w.wind.x,w.wind.y,w.cloud,w.rain,w.storm,w.flash,w.bolt_id,w.thunder_id,w.seconds,
  w.bolt_position.x,w.bolt_position.y,w.bolt_position.z,g.light.light_energy,g.env.fog_density,
  r.drops.multimesh.visible_instance_count,r.advection.x,r.advection.y,g.wake.count,g.wake.pool.visible_instance_count])
 return data

func capture(track:String,tick:int,label:String)->void:
 var name:=track+"_"+label
 var frozen:=state()
 var info:=frozen.duplicate()
 info.track=track
 info.tick=tick
 info.weather=g.weather.label()
 info.rain=g.weather.rain
 info.flash=g.weather.flash
 info.heave=g.motion.heave
 info.pitch=g.motion.pitch
 info.roll=g.motion.roll
 info.impact=g.motion.impact
 info.rain_count=g.weather_fx.drops.multimesh.visible_instance_count
 if not logic:
  for j in SETTLE:await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(name+".png"))!=OK:
   errors.append("Capture failed "+name)
   return
  info.black_pixels=black_pixels(img)
  if info.black_pixels>8:errors.append("%s has %d black pixels"%[name,info.black_pixels])
  if state()!=frozen:errors.append(name+" camera advanced during readback")
 results[name]=info
 print("TIDE ",name," t=",g.clock," heave=",info.heave," impact=",info.impact," flash=",info.flash)

func pass_scene(kind:String,storm:bool,steps:int,picks:Dictionary)->void:
 var name:String=kind+"_"+SKY[int(storm)]
 var reef=g.surf.sea.spots[1]
 g.weather.select(g.weather.Mode.STORM if storm else g.weather.Mode.CLEAR,true)
 match kind:
  "mana":place(nav.BERTH[0],6.7,false,true)
  "tern":
   place(reef.at(128.,-60.),49.,true)
   sail(reef.side)
  "boost":
   place(reef.at(128.,0.)-reef.side*nav.TERN_BOOST*2.,reef.arrival(7,128.)-2.,true)
   nav.unmoor()
   nav.course=nav.angle(reef.side)
   g.motion.sync(nav,g.ocean,g.clock)
   g.voyage.helm_view()
 var rows:=[]
 var peak:=0.
 var height:=-INF
 for tick in range(1,steps+1):
  if kind=="mana" and tick>90:
   g.yaw=deg_to_rad(66.)*(smoothstep(90.,120.,tick)-2.*smoothstep(120.,150.,tick)+smoothstep(150.,180.,tick))
   if tick==151:g.set_sun(true)
  if kind=="boost":nav.speed=nav.TERN_BOOST # same helm protocol as boat_occlusion.gd
  g._process(STEP)
  var row:=frame()
  if row.size()!=COLUMNS.size() or not g.camera.global_transform.is_finite():
   errors.append("Bad trace "+name)
   return
  rows.append(row)
  peak=maxf(peak,g.motion.impact)
  height=maxf(height,g.motion.heave)
  if tick in picks:
   if g.weather_fx.drops.visible!=storm:errors.append(name+" rain mismatch")
   if kind=="tern" and tick==211 and g.weather_fx.bolt.visible!=storm:errors.append(name+" lightning mismatch")
   await capture(name,tick,picks[tick])
 if kind=="mana" and nav.moored!=0:errors.append(name+" mooring lost")
 if kind=="tern" and (not nav.cruise or peak<.65 or height<6.):errors.append(name+" missed crest")
 tracks[name]=rows
 print("TRACE ",name," peak=",peak," heave=",height," count=",rows.size())

func shots()->void:
 g.voyage.hud.visible=false
 for storm in [false,true]:
  await pass_scene("mana",storm,180,PORT)
  await pass_scene("tern",storm,390,COURSE)
  await pass_scene("boost",storm,210,BOOST)
 var trace:=FileAccess.open(output.path_join("trace.json"),FileAccess.WRITE)
 if not trace:
  errors.append("Cannot write trace.json")
  return
 trace.store_string(JSON.stringify({"step_s":STEP,"columns":COLUMNS,"tracks":tracks},"",true,true))
 trace.close()
