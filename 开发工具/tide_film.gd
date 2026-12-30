extends "res://开发工具/surf_tricks_views.gd"
# godot --write-movie /absolute/tide.avi --fixed-fps 60 --resolution 1600x900 --script 开发工具/tide_film.gd -- sandbox
# godot --headless --fixed-fps 60 --script 开发工具/tide_film.gd -- sandbox logic
# MovieWriter takes the game's own stereo mix. Do not enable speakers for a
# rehearsal, or change Master gain, the audio buses, the journal or the HUD.

const PIER:=336
const PASSAGE:=372
var frames:=0
var peak_db:=-200.

func run() -> void:
 var args:=OS.get_cmdline_user_args()
 var driver:=AudioServer.get_driver_name()
 var movie:=Engine.get_write_movie_path()
 logic_only=args==PackedStringArray(["sandbox","logic"]) and DisplayServer.get_name()=="headless" and movie.is_empty()
 var recording:=args==PackedStringArray(["sandbox"]) and not movie.is_empty() and DisplayServer.get_name()!="headless"
 if not (logic_only or recording) or driver not in ["Dummy","MovieWriter","Movie Writer"]:
  push_error("Expected --write-movie ... -- sandbox or --headless ... -- sandbox logic, with offline audio. Driver "+driver)
  quit(2)
  return
 if recording and root.size!=SIZE:
  push_error("Expected --resolution 1600x900")
  quit(2)
  return
 print("TIDE FILM 60 Hz  ",driver,"  ",movie)
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 nav=g.nav
 if not g.diary.read_only:
  push_error("A read-only game is required")
  await g.leave_scene(2)
  return
 await pier()
 await crossing()
 await surfing(false)
 await surfing(true)
 if frames!=PIER+PASSAGE+520+325:errors.append("Incomplete film")
 if not logic_only and peak_db< -80.:errors.append("No mix detected")
 print("TIDE FILM ",frames," frames, ",frames*STEP,"s before fade, mix peak ",peak_db," dB, failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)

func mix_game(enabled:bool) -> void:
 g.quiet=not enabled
 g.soundscape.sync()

func draw_frame(index:int,count:int,final:=false) -> void:
 var edge:=index if final else mini(index,count-1-index)
 g.dimmer.modulate.a=1.-smoothstep(0.,11.,edge)
 frames+=1
 await process_frame
 peak_db=maxf(peak_db,maxf(AudioServer.get_bus_peak_volume_left_db(0,0),AudioServer.get_bus_peak_volume_right_db(0,0)))

func pier() -> void:
 g.weather.select(g.weather.Mode.CLEAR,true)
 place(nav.BERTH[0],6.7,false,true)
 mix_game(true)
 for i in PIER:
  # A short look across the dock. Y changes presets via the normal HUD.
  g.yaw=lerpf(.39,-.18,smoothstep(.0,1.,float(i)/PIER))
  if i in [32,78]:tap(KEY_Y)
  step()
  await draw_frame(i,PIER)
 print("TIDE PIER rain=",g.weather.rain," gain=",g.soundscape.rain.volume_linear)
 if g.weather.rain<.55 or not g.soundscape.rain.playing:errors.append("Rain did not arrive")

func crossing() -> void:
 var reef=g.surf.sea.spots[1]
 # Aim the normal helmsman's chase camera through the seventh crest.
 # The route holds throttle, leaving hull forces and camera spring live.
 g.weather.select(g.weather.Mode.STORM,true)
 place(reef.at(128.,-36.),reef.arrival(7,128.)-2.,true)
 sail(reef.side)
 # The benchmark's default target is a fishing ground. Set a return leg
 # to Mana so the helm displays the Tern's speed without a fishing cue.
 nav.target=0
 nav.route.append(nav.waypoint(0))
 nav.speed=17.
 g.motion.sync(nav,g.ocean,g.clock)
 var hit:=.0
 var flash:=-1
 var thunder:=-1
 for i in PASSAGE:
  step()
  hit=maxf(hit,g.motion.impact)
  if flash<0 and g.weather.flash>0.:
   flash=i
   if not g.camera.is_position_in_frustum(g.weather.bolt_position):errors.append("Offscreen lightning")
  if thunder<0 and g.weather.thunder_id>0 and g.soundscape.thunder.playing:thunder=i
  await draw_frame(i,PASSAGE)
 print("TIDE TERN impact=",hit," flash=",flash," thunder=",thunder," delay=",(thunder-flash)*STEP)
 if hit<.4 or not nav.cruise:errors.append("Tern missed the crest")
 if flash<0 or thunder<=flash:errors.append("Lightning / thunder sequence")

func board(outer:bool) -> bool:
 # Match the stops reached by 6 and 7 in surf_tricks_views. Only the
 # voyage and the first paddle strokes are cut, never an active trick.
 mix_game(false)
 var reef=g.surf.sea.spots[1 if outer else 0]
 g.weather.select(g.weather.Mode.RAIN if outer else g.weather.Mode.CLEAR,true)
 if outer:
  place(Vector2(199.15956,79.14519),51.+58.*STEP)
  nav.course=-1.78735644
 else:
  place(Vector2(-70.45982,-18.2201),11.+10.*STEP)
  nav.course=1.32430188
 g.motion.sync(nav,g.ocean,g.clock)
 g.surf.face_board(reef)
 g._process(.0)
 tap(KEY_E)
 if not g.surf.active or g.surf.spot!=reef:return false
 step(90)
 key(KEY_W,true)
 step(91 if outer else 164)
 mix_game(true)
 return true

func controls(t:int,outer:bool,jump_at:int) -> void:
 if t==0:
  key(KEY_W,false)
  key(KEY_SHIFT,true)
 if t==51:key(KEY_D,true)
 if t==(106 if outer else 117):key(KEY_D,false)
 if not outer:
  match t:
   148:key(KEY_A,true)
   179:key(KEY_A,false)
   206:key(KEY_D,true)
   251:key(KEY_D,false)
 if t==jump_at:
  tap(KEY_SPACE)
  key(KEY_SHIFT,false)
 if t==jump_at+8:
  key(KEY_E,true)
  key(KEY_D,true)
 if t==jump_at+48:
  key(KEY_D,false)
  key(KEY_E,false)

func surfing(outer:bool) -> void:
 if not board(outer):
  errors.append("Could not board at "+("outer reef" if outer else "South Bay"))
  return
 var r=g.surf.run
 var jump_at:=138 if outer else 285
 var count:=325 if outer else 520
 var drag:=.0
 var grab:=.0
 var height:=.0
 var cut:=false
 var lip:=false
 for i in count:
  var t:=i-(35 if outer else 90)
  controls(t,outer,jump_at)
  step()
  drag=maxf(drag,r.hand_drag)
  grab=maxf(grab,r.grab)
  height=maxf(height,r.height)
  cut=cut or (r.carve>.8 and r.glide>.65 and r.side_speed<0.)
  lip=lip or r.lip_launch
  # Ease in for the grab at South Bay. Restore the gameplay lens before
  # the next simulation step. The offshore run keeps the player's view.
  var cam:Camera3D=g.camera
  var view:=cam.global_transform
  var lens:=cam.fov
  if not outer:
   var zoom:=smoothstep(191.,285.,t)*(1.-smoothstep(356.,421.,t))
   var aim:Vector3=g.surf.rig.global_position+Vector3.UP*.69
   cam.global_transform=view.interpolate_with(view.looking_at(aim),zoom*.85)
   cam.fov=lerpf(lens,39.,zoom)
  await draw_frame(i,count,outer)
  cam.global_transform=view
  cam.fov=lens
 print("TIDE SURF ",g.surf.spot.index," drag=",drag," cut=",cut," grab=",grab," height=",height,
  " turn=",r.last_rotation," chain=",r.chain," landing=",r.landing_quality)
 if not lip or drag<.8 or grab<.9 or height<1. or r.last_rotation!=360 or r.landing_quality<.57:
  errors.append("Incomplete 360 at "+str(g.surf.spot.index))
 if not outer and (not cut or r.chain<4):errors.append("Missing cutback")
