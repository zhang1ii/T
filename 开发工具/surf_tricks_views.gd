extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --script 开发工具/surf_tricks_views.gd -- sandbox shots /absolute/output
# godot --headless --fixed-fps 60 --script 开发工具/surf_tricks_views.gd -- sandbox logic
# Replay the same physical key events in both modes. The game clock stays still
# while the renderer resolves a shot, including the clear / shower pair.

var logic_only:=false
var ticks:=0
var events: Array[Dictionary]=[]

func run() -> void:
 var args:=OS.get_cmdline_user_args()
 if args==PackedStringArray(["sandbox","logic"]) and DisplayServer.get_name()=="headless":
  logic_only=true
  seed(91277)
  g=load("res://sea.tscn").instantiate()
  root.add_child(g)
  g.set_process(false)
  g.set_process_unhandled_input(false)
  nav=g.nav
  if g.diary.read_only:await shots()
  if results.size()!=shot_count():errors.append("Incomplete replay")
  print("SURF REPLAY ",results.size()," checkpoints, ",errors.size()," failures ",errors)
  await g.leave_scene(0 if errors.is_empty() else 1)
 elif args.size()==3 and args[1]=="shots":
  await super.run()
 else:
  push_error("Expected -- sandbox shots /absolute/output or --headless ... -- sandbox logic")
  quit(2)

func shot_count() -> int:
 return 24

func key(code:Key,down:bool) -> void:
 var event:=InputEventKey.new()
 event.physical_keycode=code
 event.pressed=down
 events.append({"tick":ticks,"key":OS.get_keycode_string(code),"pressed":down})
 g._unhandled_input(event)

func tap(code:Key) -> void:
 key(code,true)
 key(code,false)

func step(count:=1) -> void:
 for i in count:
  g._process(STEP)
  ticks+=1

func settle() -> void:
 # The seat change is a scene tween, independent of the water simulation.
 for i in 240:
  if not g.changing_seat:break
  await process_frame
 step(8)

func capture(id:String,valid:bool,side:=Vector2.ZERO,focus_height:=.54) -> void:
 if not valid:errors.append("Unexpected action at "+id)
 var cam:Camera3D=g.camera
 var view:=cam.global_transform
 var fov:=cam.fov
 var hud:bool=g.voyage.hud.visible
 var close:=side!=Vector2.ZERO
 var surf=g.surf
 if close:
  # Offsets are metres along the reef and across it, relative to the board.
  var deck:Vector3=surf.rig.global_position
  var offset:Vector2=surf.spot.line*side.x+surf.spot.side*side.y
  var eye:Vector3=deck+nav.world(offset,1.04)
  eye.y=maxf(eye.y,g.surface_y(Vector2(eye.x,eye.z))+.6)
  cam.look_at_from_position(eye,deck+Vector3.UP*focus_height)
  cam.fov=40.
  g.voyage.hud.visible=false
  g.reflection.tick()
 var data:=state()
 data.merge({"tick":ticks,"seed":91277,"input_since_previous":events.duplicate(),
  "view":"side" if close else "player","hud":g.voyage.hud.visible,"panel":g.voyage.panel,
  "weather":g.weather.label(),"rain":g.weather.rain,"cloud":g.weather.cloud,"valid":valid})
 events.clear()
 if surf.active:
  var r=surf.run
  var pos:Vector3=surf.rig.global_position
  data.merge({"spot":surf.spot.NAMES[surf.spot.index],"board":[pos.x,pos.y,pos.z],
   "crest":r.front.w,"wave_m":r.wave.y,"across_m":r.cross_wave,"elapsed_s":r.elapsed,
   "charge":r.charge,"hand_drag":r.hand_drag,"carve":r.carve,"grab":r.grab,
   "compression":r.compression,"spin_rad":r.spin,"spin_rate_rad_s":r.spin_rate,
   "height_m":r.height,"lip_launch":r.lip_launch,"last_rotation_deg":r.last_rotation,
   "landing_quality":r.landing_quality,"landings":r.landings,"chain":r.chain,
   "action":r.action_text,"action_time":r.action_time})
  if r.hand_drag>.5 or r.grab>.5:
   var tip:Vector3=surf.rig.trail_fingertip()
   data.finger_to_water_m=tip.y-g.surface_y(Vector2(tip.x,tip.z))
 if not logic_only:
  for j in 18:await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(id+".png"))!=OK:
   errors.append("Capture failed "+id)
  else:
   data.black_pixels=black_pixels(img)
   if data.black_pixels>8:errors.append("%s has %d pure black pixels"%[id,data.black_pixels])
 results[id]=data
 print("SURF ",id," t=",snappedf(g.clock,.001)," ",data.get("action","")," valid=",valid)
 if close:
  cam.global_transform=view
  cam.fov=fov
  g.voyage.hud.visible=hud
  g.reflection.tick()

func catch_wave(document:=false) -> void:
 var r=g.surf.run
 key(KEY_W,true)
 for i in 700:
  step()
  if r.phase==r.Phase.RIDING:break
  if i==29 and document:
   await capture("02_paddle",r.phase==r.Phase.PADDLING and r.paddle_speed>0.)
 step(24)
 if document:
  await capture("03_pop_up",r.phase==r.Phase.RIDING and r.elapsed<r.STAND)
 step(41)
 key(KEY_W,false)

func climb() -> void:
 var r=g.surf.run
 key(KEY_D,true)
 for i in 120:
  step()
  if r.cross_wave>-.035:break
 key(KEY_D,false)

func approach() -> void:
 for i in 4400:
  if not nav.steering or g.changing_seat:break
  step()
 await settle()

func jump(outer:=false) -> void:
 var r=g.surf.run
 tap(KEY_SPACE)
 key(KEY_SHIFT,false)
 for i in 15:
  step()
  if r.height>.05:break
 await capture("21_outer_lip" if outer else "09_lip",r.lip_launch and r.height>.05)
 key(KEY_E,true)
 key(KEY_D,true)
 for i in 90:
  step()
  if i==14 and not outer:await capture("10_grab",r.grab>.85 and r.height>1.)
  if i==27:
   if outer:await capture("22_outer_spin",r.spin>PI and r.grab>.85 and r.height>2.)
   else:await capture("11_spin_side",r.spin>PI and r.grab>.85,Vector2(-1.8,-2.7))
  if r.spin>5.35:break
 key(KEY_D,false)
 key(KEY_E,false)
 for i in 80:
  step()
  if r.height<=0.:break
 step(6)
 var landed:bool=r.last_rotation==360 and r.landing_quality>.57 and r.compression>.5
 await capture("23_outer_360" if outer else "12_360",landed and r.chain>=(2 if outer else 3))

func shots() -> void:
 step(6)
 tap(KEY_E)
 await settle()
 tap(KEY_6)
 await approach()
 var mooring:Vector2=nav.point
 await capture("00_south",g.voyage.action=="surf")
 tap(KEY_E)
 if not g.surf.active:
  errors.append("Could not board at South Bay")
  return
 var r=g.surf.run
 step(90)
 tap(KEY_H)
 step(2)
 await capture("01_help",g.voyage.panel==g.voyage.HELP)
 tap(KEY_ESCAPE)
 await catch_wave(true)
 key(KEY_SHIFT,true)
 step(51)
 await capture("04_charge",r.charge>.9 and r.hand_drag>.85)
 await capture("05_hand_side",r.hand_drag>.85,Vector2(3.,1.1))
 climb()
 await capture("06_climb",r.carve>.8 and r.side_speed>1.)
 step(31)
 key(KEY_A,true)
 for i in 60:
  step()
  if r.glide>.65:break
 key(KEY_A,false)
 await capture("07_cutback",r.carve>.8 and r.side_speed<0. and r.chain>=2)
 await capture("08_cutback_side",r.glide>.65,Vector2(2.4,2.7),.37)
 step(27)
 climb()
 step(34)
 await jump()
 step(36)
 await capture("13_clear",r.phase==r.Phase.RIDING and g.weather.rain==0.)
 var clear_view:Transform3D=g.camera.global_transform
 g.weather.select(3,true)
 g._process(.0)
 g.camera.global_transform=clear_view
 g.reflection.tick()
 await capture("14_rain",g.weather.rain>.5 and g.clock==results["13_clear"].time_s)
 # Purposely leave the board broadside on the second jump. Wait for the
 # in-game recovery before paddling onto a different crest.
 var first:float=r.caught_id
 tap(KEY_SPACE)
 step(9)
 key(KEY_D,true)
 for i in 42:
  step()
  if r.spin>2.7:break
 key(KEY_D,false)
 await capture("15_off_axis",r.spin>2.7 and r.height>0.)
 for i in 110:
  step()
  if r.phase==r.Phase.FALLEN:break
 step(30)
 await capture("16_wipeout",r.phase==r.Phase.FALLEN)
 step(71)
 await capture("17_reboard",r.phase==r.Phase.PADDLING)
 await catch_wave()
 await capture("18_ride_again",r.phase==r.Phase.RIDING and r.caught_id!=first)
 tap(KEY_R)
 await settle()
 await capture("19_back",not g.surf.active and nav.point.distance_to(mooring)<.1)
 # Depart from the same boat via the chart. Repeat in the rain offshore.
 tap(KEY_7)
 tap(KEY_TAB)
 tap(KEY_SPACE)
 await settle()
 await approach()
 tap(KEY_E)
 if not g.surf.active or g.surf.spot.index!=1:
  errors.append("Could not board at the outer reef")
  return
 step(90)
 await catch_wave()
 r=g.surf.run
 await capture("20_outer_rain",r.phase==r.Phase.RIDING and g.weather.rain>.5)
 key(KEY_SHIFT,true)
 step(51)
 climb()
 step(32)
 await jump(true)
 tap(KEY_R)
 await settle()
 if g.surf.active:errors.append("Did not return to deck")
