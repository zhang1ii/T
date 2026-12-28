extends SceneTree
# Exercise the physical workshop, input focus, camera and disk using a disposable journal.
const Diary=preload("res://diary.gd")
var g
var n
var v
var d
var s
var out
var passed=0
var issues=[]
var headless
func _initialize():call_deferred("start")
func check(ok,label):
 if ok:passed+=1
 else:
  print("ISSUE ",label)
  issues.append(label)
func step(count=1):
 for i in count:g._process(1./30.)
func key(code,down):
 var e=InputEventKey.new()
 e.physical_keycode=code
 e.pressed=down
 g._unhandled_input(e)
func tap(code):
 key(code,true)
 key(code,false)
func settle():
 for i in 70:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat,"completed fade")
 step(9)
func snap(id):
 if headless or out=="sandbox":return
 for i in 6:await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK,"snapshot "+id)
func start():
 if not OS.get_cmdline_user_args().has("sandbox"):
  push_error("Run with -- sandbox <screenshot directory>")
  quit(2)
  return
 out=OS.get_cmdline_user_args()[-1]
 headless=DisplayServer.get_name()=="headless"
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 g.quiet=false
 g.stable=true
 d=g.diary
 n=g.nav
 v=g.voyage
 s=g.surf
 d.start(false,"user://surf_test_%d/"%Time.get_ticks_usec())
 check(d.ok and not d.read_only and d.base!=d.BASE,"isolated journal")
 n.moor(0)
 n.target=2
 d.land(0)
 d.chapter=1
 d.bag["keepsake"]=7
 var img=Image.create(80,45,false,Image.FORMAT_RGB8)
 img.fill(Color("fdb950"))
 check(d.take(img,"KORO",false,true,false) and d.choose(0),"select tower print")
 var pin=d.gift
 check(d.take(img,"西娜和马努",true,false,false,true),"pin portrait")
 d.chapter=4
 var pair=d.family
 check(v.save(),"write original album")
 g.site.refresh()
 var local=n.STUDIO+Vector2(.77,.33).rotated(n.STUDIO_ANGLE)
 g.pos=Vector2(local.x,-local.y)
 step(8)
 var board=g.site.studio_root.to_global(Vector3(-1.119,1.935,-1.911))
 var dir=(board-g.camera.global_position).normalized()
 g.yaw=atan2(-dir.x,-dir.z)-n.course
 g.pitch=asin(dir.y)
 step(13)
 print("Workshop ",g.pos,"  ",v.action,"  ",board,"  ",g.camera.global_position)
 check(g.walkable(g.pos) and v.visible_hint and v.action=="mark_surf","workshop offers a chart mark")
 var shore=g.pos
 var berth=n.point
 await snap("01_workshop")
 tap(KEY_Q)
 tap(KEY_Y)
 check(v.camera_mode and not g.changing_seat,"camera has priority")
 tap(KEY_Q)
 step(4)
 tap(KEY_E)
 step(4)
 check(not s.active and n.target==n.FIRST_BREAK and n.moored==0 and g.pos==shore and n.point==berth,"mark only, no shore launch")
 check(d.target==2 and d.place==0,"temporary waypoint does not replace the safe harbour")
 tap(KEY_R)
 step(9)
 tap(KEY_TAB)
 step(32)
 check(v.panel==v.MAP and n.target==n.FIRST_BREAK,"workshop route on chart")
 tap(KEY_SPACE)
 await settle()
 check(n.steering and n.cruise and n.target==n.FIRST_BREAK,"autopilot to the marked break")
 for j in 1200:
  if g.changing_seat or not n.steering:break
  step()
 await settle()
 if not s.spot or v.action!="surf":
  check(false,"board offered after a real voyage")
  await g.leave_scene(1)
  return
 var boat=n.point
 check(n.moored<0 and not n.steering and s.waiting_board.visible,"boat stopped at break")
 tap(KEY_G)
 tap(KEY_E)
 step(4)
 check(v.fishing.phase!=0 and not s.active,"cast blocks boarding")
 tap(KEY_ESCAPE)
 step(6)
 tap(KEY_E)
 if not s.active:
  check(false,"E launches from the boat")
  await g.leave_scene(1)
  return
 check(s.surf_sound.playing and s.wind.playing,"wash and air on the water")
 tap(KEY_M)
 check(g.muted and not s.surf_sound.playing and not s.wind.playing,"mute")
 tap(KEY_M)
 check(not g.muted and s.surf_sound.playing and s.wind.playing,"unmute")
 key(KEY_UP,true)
 step(6)
 check(s.run.stroke_hold>0.,"paddle stroke buffered")
 tap(KEY_H)
 key(KEY_UP,false)
 step()
 check(s.keys.is_empty() and s.run.stroke_hold==0.,"help cancels the queued catch")
 check(v.panel==v.HELP and s.surf_sound.stream_paused and s.wind.stream_paused,"help pauses audio")
 await snap("02_help")
 tap(KEY_H)
 key(KEY_UP,true)
 var quiet_wind=s.wind.volume_db
 for i in 330:
  step()
  if s.run.elapsed>1.2:break
 check(s.run.phase==s.Ride.Phase.RIDING and s.wind.volume_db>quiet_wind+5.,"arrows catch a wave and bring up wind")
 key(KEY_LEFT,true)
 step(3)
 v.lose_focus()
 step()
 var at=s.run.point()
 step(12)
 check(v.panel==v.PAUSE and s.keys.is_empty() and at==s.run.point(),"focus loss clears held keys")
 key(KEY_LEFT,false)
 key(KEY_UP,false)
 tap(KEY_ESCAPE)
 step(6)
 check(s.run.point()!=at and not s.surf_sound.stream_paused,"continue after focus")
 tap(KEY_SPACE)
 step(12)
 var takeoff_fov=g.camera.fov
 tap(KEY_P)
 step()
 check(g.camera.fov==takeoff_fov,"freeze a moving lens without a jump")
 check(s.wind.stream_paused and s.surf_sound.stream_paused,"photo mode pauses audio")
 at=s.run.point()
 var p=g.camera.global_position
 var button=InputEventMouseButton.new()
 button.button_index=MOUSE_BUTTON_RIGHT
 button.pressed=true
 g._unhandled_input(button)
 var move=InputEventMouseMotion.new()
 move.relative=Vector2(-247,40)
 g._unhandled_input(move)
 step()
 button.pressed=false
 g._unhandled_input(button)
 step(10)
 check(p.distance_to(g.camera.global_position)>2. and at==s.run.point() and s.run.height>.4,"orbit a frozen jump")
 var fov=g.camera.fov
 var focal=g.camera.global_transform
 var wheel=InputEventMouseButton.new()
 wheel.button_index=MOUSE_BUTTON_WHEEL_UP
 wheel.pressed=true
 for i in 5:g._unhandled_input(wheel)
 step(12)
 check(g.camera.fov<fov-19. and focal.is_equal_approx(g.camera.global_transform),"zoom on the frozen subject")
 var sight_clear=true
 for j in range(2,10):
  var point=s.rig.global_position.lerp(g.camera.global_position,j*.1)
  if point.y<g.surface_y(Vector2(point.x,point.z)):sight_clear=false
 check(sight_clear,"camera clears the crest")
 await snap("03_photo")
 if not headless:
  tap(KEY_Q)
  for i in 5:await process_frame
  check(d.film.size()==3 and d.film[0].text=="南湾长浪冲浪" and d.film[0].portrait==false,"photo marked as surf")
  check(not v.taking and g.paused_motion and at==s.run.point(),"photo does not unfreeze")
 tap(KEY_P)
 step(38)
 check(s.lens_offset==0. and g.camera.fov>49.,"normal lens returns")
 key(KEY_D,true)
 for j in 132:
  step()
  if s.run.phase==s.Ride.Phase.FALLEN:break
 key(KEY_D,false)
 check(s.run.phase==s.Ride.Phase.FALLEN and s.run.fall_side>0.,"wipeout on the lip")
 tap(KEY_Y)
 step(3)
 check(s.active and not g.changing_seat,"no Y shortcut")
 tap(KEY_R)
 await settle()
 check(not s.active and g.body.visible and not s.surf_sound.playing and not s.wind.playing,"leave during a fall")
 check(n.moored<0 and n.point==boat and g.walkable(g.pos) and n.target==2,"return to the same boat")
 var loaded=Diary.new()
 loaded.start(false,d.base)
 check(loaded.initialized and loaded.bag=={"keepsake":7},"belongings unchanged")
 check(loaded.place==0 and loaded.target==2 and loaded.chapter==4 and loaded.gift==pin and loaded.family==pair,"story and both prints preserved")
 if not headless:check(loaded.film.size()==3 and loaded.photo(loaded.film[0].file)!=null,"load saved JPG")
 tap(KEY_J)
 step(40)
 check(v.panel==v.ALBUM and v.photo_index==0,"album opens at last shot")
 await snap("04_album")
 tap(KEY_J)
 step(28)
 tap(KEY_TAB)
 step(30)
 check(v.panel==v.MAP and n.target==2,"return to chart")
 tap(KEY_ESCAPE)
 print("SURF PORT ",passed," passed ",issues.size()," failed ",issues)
 await g.leave_scene(0 if issues.is_empty() else 1)
