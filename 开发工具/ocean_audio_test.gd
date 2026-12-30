extends SceneTree
# Godot --headless --script 开发工具/ocean_audio_test.gd -- sandbox [wav folder]
# Exercise the actual mixer via the dummy driver. Leave the user's audio
# device, volume and journal untouched. Use a normal clock, not --fixed-fps.
var g
var mix
var out:=""
var checks:=0
var failures:=[]

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures.append(label)
  print("ISSUE ",label)

func settle(n:=25):
 for i in n:mix.tick(.04)

func capture(label:String)->float:
 # Flush the device buffer left by the previous stage. The recorder is
 # installed downstream of every voice, including the 3D panners.
 await create_timer(.12).timeout
 var rec:=AudioEffectRecord.new()
 var slot:=AudioServer.get_bus_effect_count(0)
 AudioServer.add_bus_effect(0,rec)
 rec.set_recording_active(true)
 await create_timer(.42).timeout
 rec.set_recording_active(false)
 var wav:=rec.get_recording()
 AudioServer.remove_bus_effect(0,slot)
 if not wav or wav.get_length()<.1:
  check(false,label+" empty capture")
  return 0.
 if out!="" and wav.save_to_wav(out.path_join(label+".wav"))!=OK:
  check(false,label+" saved")
 var data:=wav.data
 var peak:=0.
 var square:=0.
 for i in range(0,data.size(),2):
  var value:=data.decode_s16(i)/32768.
  peak=maxf(peak,absf(value))
  square+=value*value
 var rms:=sqrt(square*2./data.size())
 print("MIX ",label," rms=",snappedf(rms,.00001)," peak=",snappedf(peak,.00001))
 check(peak<.96,label+" peak headroom")
 return rms

func exercise()->bool:
 var v=g.voyage
 var weather=g.weather
 var m=g.motion
 var n=g.nav
 var surf=g.surf
 check(g.quiet and not mix.enabled and not g.game_audio.playing,"sandbox starts silent")
 n.moor(0)
 g.camera.global_position=n.world(n.point,1.65)
 g.quiet=false
 weather.select(weather.Mode.CLEAR,true)
 mix.sync()
 settle()
 check(mix.voices.size()==10,"fixed audio pool")
 for p in [mix.rain,mix.wind,mix.swell,mix.spray]:
  check(p.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and p.stream.loop_end>0,p.name+" loop")
 check(mix.swell.stream==mix.tube.stream and mix.spray.stream==mix.breaker.stream,"sample sharing")
 check(mix.swell.playing and mix.wind.playing and not mix.rain.playing,"fair weather")
 check(not mix.spray.playing and v.motor.volume_db< -65.,"no engine or spray at rest")
 var calm:=await capture("01_mana")
 check(calm>.001,"harbor mixed")
 var breeze:float=mix.wind.volume_linear
 var sea:float=mix.swell.volume_linear
 v.in_talk=true
 settle()
 check(mix.swell.volume_linear<sea*.5,"dialogue leaves room for speech")
 v.in_talk=false
 var f=v.fishing
 f.phase=f.FIGHT
 f.fight=f.Fight.new()
 f.fight.tension=.34
 settle(1)
 check(not mix.line.playing,"slack line")
 f.fight.tension=.71
 settle(1)
 check(mix.line.playing,"line tension transient")
 f.phase=f.IDLE
 f.fight=null
 m.relative_velocity=n.forward()*22.
 m.velocity=m.relative_velocity
 m.contact=1.
 v.rev=1.
 settle()
 check(mix.spray.playing and mix.spray.volume_linear>.15,"bow spray follows speed")
 var source:Vector3=mix.wind.global_position-g.camera.global_position
 var apparent:Vector2=mix.water.wind-m.velocity*.41
 check(v.motor.volume_linear>.15 and mix.wind.volume_linear>breeze and Vector2(source.x,source.z).dot(apparent)<0.,"engine and apparent wind")
 var loaded:float=v.motor.pitch_scale
 m.contact=0.
 settle(38)
 check(v.motor.pitch_scale>loaded and not mix.spray.playing,"airborne propeller unloads")
 m.contact=1.
 weather.select(weather.Mode.STORM,true)
 weather.strike()
 var delay:float=weather.thunder_due
 weather.tick(delay*.95)
 settle()
 check(delay>0. and not mix.thunder.playing,"light before sound")
 m.impact=.98
 m.side_hit=.86
 weather.tick(delay*.06)
 settle(1)
 check(mix.thunder.playing and mix.thunder.global_position.is_equal_approx(weather.bolt_position),"delayed spatial thunder")
 check(mix.slap.playing and mix.strain.playing and v.motor.pitch_scale<loaded,"entry, timber and engine load")
 check(mix.rain.playing and mix.rain.volume_linear>.18,"storm rain")
 var storm:=await capture("02_storm")
 check(storm>calm*1.25,"stronger storm mix")
 v.show(v.HELP)
 check(mix.suspended and mix.rain.stream_paused and mix.thunder.stream_paused and v.motor.stream_paused,"freeze on help")
 var silent:=await capture("03_pause")
 check(silent==0.,"paused mixer is quiet")
 var position:float=g.game_audio.get_playback_position()
 v.show(0)
 check(not mix.suspended and not mix.rain.stream_paused,"resume playing")
 check(position>0. and absf(g.game_audio.get_playback_position()-position)<.08,"preserve playhead")
 v.quiet(true)
 check(not mix.thunder.playing and g.game_audio.stream_paused,"M cancels one-shots")
 silent=await capture("04_mute")
 check(silent==0.,"mute reaches the output")
 m.velocity=Vector2.ZERO
 m.relative_velocity=Vector2.ZERO
 m.impact=0.
 m.side_hit=0.
 v.rev=0.
 v.quiet(false)
 settle()
 check(not mix.thunder.playing and not mix.slap.playing,"no stale cues after unmute")
 v.show(v.ALBUM)
 check(mix.suspended and mix.rain.stream_paused and v.cafe.stream_paused,"album pauses the world")
 v.show(0)
 check(not mix.suspended and mix.rain.playing and v.cafe.playing,"album resumes the world")
 weather.select(weather.Mode.CLEAR,true)
 settle(40)
 check(not mix.rain.playing,"park inaudible loops")
 var reef=g.ocean.spots[1]
 n.moored=-1
 n.point=reef.at(134.,-8.)
 g.camera.global_position=n.world(n.point,2.)
 surf.sea.update(n.point)
 settle()
 check(mix.surf_power>.045 and mix.breaker.playing,"nearby reef")
 var power:float=mix.surf_power
 g.camera.global_position=n.world(reef.at(134.,-140.),2.)
 settle(40)
 check(mix.surf_power<power*.1 and not mix.breaker.playing,"reef distance fade")
 g.camera.global_position=n.world(n.point,2.)
 surf.begin()
 if not surf.active:return false
 var run=surf.run
 run.phase=surf.Ride.Phase.RIDING
 run.speed=14.
 run.height=.0
 settle()
 var straight:float=mix.spray.volume_linear
 run.carve=.9
 run.hand_drag=.95
 run.compression=.25
 run.tube=.91
 surf.sound_state()
 settle()
 check(mix.spray.volume_linear>straight+.15 and mix.tube.volume_linear>.19,"hand, rail and barrel")
 check(surf.wind.stream==mix.wind.stream,"ride reuses wind")
 var ride:=await capture("05_barrel")
 check(ride>calm,"barrel mixed")
 run.height=1.
 settle(40)
 check(not mix.spray.playing,"dry airborne rail")
 g.paused_motion=true
 settle(1)
 check(mix.suspended and surf.wind.stream_paused and mix.tube.stream_paused,"photo freeze")
 g.paused_motion=false
 settle(1)
 check(surf.wind.playing and mix.tube.playing,"resume both ride and world")
 surf.leave()
 settle(40)
 check(not mix.tube.playing and not surf.wind.playing,"ride exit")
 return true

func run():
 var args:=OS.get_cmdline_user_args()
 if DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy" or args.size() not in [1,2] or args[0]!="sandbox":
  push_error("Use --headless --script 开发工具/ocean_audio_test.gd -- sandbox [wav folder]")
  quit(2)
  return
 if args.size()==2:
  out=args[1]
  if not out.is_absolute_path() or "://" in out or DirAccess.make_dir_recursive_absolute(out)!=OK:
   push_error("Expected a writable absolute output folder")
   quit(2)
   return
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 if not g.diary.read_only:
  push_error("The audio test requires a read-only journal")
  quit(2)
  return
 g.set_process(false)
 g.set_process_unhandled_input(false)
 mix=g.soundscape
 check(await exercise(),"completed audio scenarios")
 print("OCEAN AUDIO ",checks," checks, ",failures.size()," failures ",failures)
 await g.leave_scene(0 if failures.is_empty() else 1)
