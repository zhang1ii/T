extends SceneTree
# Run each take in a fresh game so a fading thunderclap cannot enter the surf take.
# godot --headless --script 开发工具/ocean_audio_demo.gd -- sandbox voyage /absolute/output
# godot --headless --script 开发工具/ocean_audio_demo.gd -- sandbox surf /absolute/output
# Real-time stereo mix via the Dummy driver. No microphone or physical output.
var g
var ride:=false
var sailed:=false
var squall:=false
var popped:=false
var max_hit:=0.
var max_tube:=0.
var max_cut:=0.
var max_hand:=0.

func _initialize():call_deferred("record")

func stage()->bool:
 var n=g.nav
 var s=g.surf
 g.set_process(false)
 g.set_process_unhandled_input(false)
 g.quiet=false
 g.soundscape.sync()
 g.weather.select(g.weather.Mode.CLEAR,true)
 n.moor(0)
 g.site.refresh()
 if not ride:
  g._process(.016)
  return true
 # Start one third of a wave interval ahead of the lip. The rider still
 # needs to paddle, catch, trim and turn using the normal input handlers.
 var reef=g.ocean.spots[1]
 g.clock=lerpf(reef.arrival(0,57.),reef.arrival(-1,57.),.35)
 n.moored=-1
 n.point=reef.at(48.,-12.5)
 n.stop(true)
 g.site.refresh()
 g._process(.016)
 s.begin()
 if not s.active:return false
 var u:float=reef.sample(57.,g.clock).x-1.75
 s.run.enter(reef,reef.at(57.,u),g.clock,n.point)
 return true

func controls(t:float):
 if ride:
  var s=g.surf
  s.key(KEY_W,t<1.8 or t>5.2)
  s.key(KEY_D,t>6. and t<7.3)
  s.key(KEY_A,t>7.3 and t<8.4)
  s.key(KEY_SHIFT,t>8.8 and t<9.8)
  if t>9.8 and not popped:
   s.key(KEY_SPACE,true)
   s.key(KEY_SPACE,false)
   popped=true
  return
 if t>2.2 and not sailed:
  var n=g.nav
  n.tern=true
  n.target=n.FIRST_BREAK+1
  n.unmoor()
  n.autopilot()
  # Extend the ordinary chart route through the swell past the anchorage.
  n.route.append(g.ocean.spots[1].at(138.,90.))
  g.voyage.helm_view()
  g.site.refresh()
  sailed=true
 if t>5. and not squall:
  g.weather.select(g.weather.Mode.STORM)
  squall=true

func record():
 var args:=OS.get_cmdline_user_args()
 if DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy" or args.size()!=3 or args[0]!="sandbox" or args[1] not in ["voyage","surf"]:
  push_error("Use --headless --script 开发工具/ocean_audio_demo.gd -- sandbox voyage|surf /absolute/output")
  quit(2)
  return
 var out:=args[2]
 if not out.is_absolute_path() or "://" in out or DirAccess.make_dir_recursive_absolute(out)!=OK:
  push_error("Expected a writable absolute output folder")
  quit(2)
  return
 ride=args[1]=="surf"
 var label:="07_surf" if ride else "06_voyage"
 var duration:=14. if ride else 24.
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 if not g.diary.read_only or not stage():
  push_error("Could not prepare a read-only audio take")
  quit(1)
  return
 await create_timer(.15).timeout
 var rec:=AudioEffectRecord.new()
 var slot:=AudioServer.get_bus_effect_count(0)
 AudioServer.add_bus_effect(0,rec)
 rec.set_recording_active(true)
 var last:=Time.get_ticks_usec()
 var t:=0.
 while t<duration:
  await process_frame
  var now:=Time.get_ticks_usec()
  var dt:=float(now-last)*.000001
  if dt<.016:continue
  last=now
  dt=minf(dt,.05)
  t+=dt
  controls(t)
  g._process(dt)
  max_hit=maxf(max_hit,g.motion.impact)
  if ride:
   max_tube=maxf(max_tube,g.surf.run.tube)
   max_cut=maxf(max_cut,g.surf.run.carve)
   max_hand=maxf(max_hand,g.surf.run.hand_drag)
 rec.set_recording_active(false)
 var wav:=rec.get_recording()
 AudioServer.remove_bus_effect(0,slot)
 var valid:bool=max_tube>.5 and max_cut>.5 and max_hand>.5 if ride else max_hit>.5 and g.weather.thunder_id>0
 if not valid or not wav or wav.get_length()<.8*duration:
  push_error("Incomplete audio take "+label)
  await g.leave_scene(1)
  return
 var samples:=wav.data
 var peak:=0
 for i in range(0,samples.size(),2):peak=maxi(peak,absi(samples.decode_s16(i)))
 if peak<=0 or peak>=32767 or wav.save_to_wav(out.path_join(label+".wav"))!=OK:
  push_error("Silent, clipped or unwritable take "+label)
  await g.leave_scene(1)
  return
 print("OCEAN AUDIO DEMO ",label," seconds ",wav.get_length()," dBFS ",linear_to_db(peak/32768.)," hit ",max_hit," tube ",max_tube," cut ",max_cut," hand ",max_hand," thunder ",g.weather.thunder_id)
 await g.leave_scene()
