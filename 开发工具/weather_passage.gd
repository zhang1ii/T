extends SceneTree
# godot --headless --script 开发工具/weather_passage.gd -- sandbox
# Exercise two complete automatic fronts on the actual raft. Accelerate
# scene time, not the audio device. This checks event order and bounded
# pools. Audio levels and real render times are measured separately.
const STEP:=.05
const Weather=preload("res://weather_system.gd")
var errors:Array[String]=[]

func _initialize():
 if OS.get_cmdline_user_args()!=PackedStringArray(["sandbox"]) or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,message:String):
 if not ok and not errors.has(message):errors.append(message)

func run():
 var g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 if not g.diary.read_only:
  await g.leave_scene(2)
  return
 g.quiet=false
 g.soundscape.sync()
 var w:Weather=g.weather
 var fx=g.weather_fx
 var drops:MultiMesh=fx.drops.multimesh
 var bolts:MultiMesh=fx.bolt.multimesh
 var voices:int=g.soundscape.voices.size()
 var initial:float=g.clock
 var start:Vector2=g.nav.point
 var steps:=roundi(w.PERIOD/STEP)
 check(w.mode==w.Mode.AUTO and voices>0 and g.anchored(),"start at anchor in automatic weather")
 for cycle in 2:
  var peak:=Vector3.ZERO
  var previous:=w.bolt_id
  var rain_frames:=0
  for i in steps:
   g._process(STEP)
   peak=Vector3(maxf(w.rain,peak.x),maxf(w.storm,peak.y),maxf(w.wind.length(),peak.z))
   if fx.drops.visible:rain_frames+=1
   check(fx.drops.visible==(w.rain>.001),"rain visibility")
   check(fx.bolt.visible==(w.flash>.001),"lightning visibility")
   check(w.bolt_id-w.thunder_id in [0,1] and g.soundscape.last_thunder==w.thunder_id,"light and sound order")
   check(g.camera.global_transform.is_finite() and g.nav.point.is_finite() and w.wind.is_finite(),"finite camera and weather")
   check(fx.drops.multimesh==drops and fx.bolt.multimesh==bolts and g.soundscape.voices.size()==voices,"reused pools")
   if i%240==0:await process_frame
  check(peak.x>.5 and rain_frames>0,"rain arrived")
  check(w.rain==0. and w.cloud==0. and g.ocean.squall==Vector4.ZERO and not g.env.fog_enabled,"front cleared")
  check(w.bolt_id==w.thunder_id and ((w.bolt_id>previous and peak.y>.72) if cycle==0 else (w.bolt_id==previous and peak.y==0.)),"two distinct fronts")
  print("PASS ",cycle+1," rain frames ",rain_frames," strikes ",w.bolt_id-previous," peaks rain/storm/wind ",peak)
 check(absf(g.clock-initial-w.seconds)<.00001,"wave and weather clocks")
 check(g.nav.point.distance_to(start)<.001,"anchor holds")
 print("WEATHER PASSAGE ",steps*2," frames, ",w.seconds," sim seconds, ",voices," voices, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)
