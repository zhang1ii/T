extends SceneTree
# godot --headless --fixed-fps 30 --script 开发工具/boat_scene_test.gd -- sandbox
# Exercise the actual input routes and main scene, including the second use
# of X on deck. Never open a player save or overwrite a real album.
var g
var n
var v
var failures:Array[String]=[]
var checks:=0
var boat:=""
var output:=""

func _initialize():
 var args:=OS.get_cmdline_user_args()
 if args.size() not in [1,2] or args[0]!="sandbox":
  quit(2)
  return
 if args.size()==2:
  output=args[1]
  if not output.is_absolute_path() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
   quit(2)
   return
 call_deferred("run")

func capture(label:String):
 if output.is_empty():return
 for i in 12:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 var ok:=img!=null and img.get_size()==Vector2i(1600,900)
 check(ok and img.save_png(output.path_join(boat+"_"+label+".png"))==OK,label+" screenshot")

func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append(boat+" "+label)

func tap(k):
 var e:=InputEventKey.new()
 e.physical_keycode=k
 for down in [true,false]:
  e.pressed=down
  g._unhandled_input(e)

func step(count:int):
 for i in count:g._process(1./30.)

func settle():
 for j in 150:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat,"transition complete")
 step(2)

func drive(tern:bool,p:Vector2):
 n.stop()
 n.tern=tern
 n.moored=-1
 n.course=.0
 n.point=p
 n.find_nearby()
 v.reset_position()
 n.unmoor()
 v.helm_view()
 g._process(0.)

func verify(tern:bool):
 boat="Tern" if tern else "Raft"
 drive(tern,Vector2(12534.,-4684.))
 n.target=3
 n.route=[n.point+Vector2.UP*210.]
 n.cruise=true
 step(114)
 check(n.speed>10. and g.wake.count>=8,"engine engaged and making wash")
 var rail:Vector2=n.point
 var heading:float=n.course
 var t:float=g.clock
 var knots:PackedVector4Array=g.wake.track.duplicate()
 var hull:Transform3D=g.site.tern.frame if tern else g.raft.transform
 var lens:Transform3D=g.camera.global_transform
 tap(KEY_P)
 step(20)
 check(g.paused_motion and g.clock==t and n.point==rail and n.course==heading,"pause holds chart")
 check(knots==g.wake.track and hull==(g.site.tern.frame if tern else g.raft.transform),"pause holds wake and hull")
 check(lens.is_equal_approx(g.camera.global_transform),"pause holds lens")
 tap(KEY_P)
 tap(KEY_TAB)
 step(4)
 check(v.panel==v.MAP and g.clock==t,"map freezes navigation")
 tap(KEY_TAB)
 tap(KEY_X)
 await settle()
 check(not n.steering and not n.cruise and not g.anchored() and n.speed==0.,"manual stop releases helm")
 var start:Vector2=n.point
 step(210)
 var drift:float=n.point.distance_to(start)
 check(drift>.3 and drift<12. and n.valid(n.point),"engine-off free drift")
 print(boat," 7 s stop ",start," -> ",n.point,", drift ",drift," m")
 tap(KEY_X)
 var held:Vector2=n.point
 var course:float=n.course
 var heave:float=g.motion.heave
 step(93)
 check(n.anchored and g.anchored() and held==n.point and course==n.course,"X holds anchor")
 check(absf(heave-g.motion.heave)>.001,"anchor preserves heave")
 check(g.wake.count==0 and g.wake.pool.visible_instance_count==0,"old trail released")
 tap(KEY_X)
 step(12)
 check(not n.anchored and n.point!=held,"X weighs anchor")
 tap(KEY_Q)
 held=n.point
 step(35)
 check(v.camera_mode and g.anchored() and held==n.point,"photo hold")
 tap(KEY_Q)
 step(10)
 check(not g.anchored() and n.point!=held,"resume drift after photo")
 tap(KEY_G)
 held=n.point
 var bait:int=v.fishing.bait
 step(21)
 tap(KEY_X)
 check(v.fishing.phase==v.fishing.AIM and v.fishing.bait!=bait and not n.anchored,"X still selects bait")
 check(held==n.point and g.anchored(),"fishing holds drifting boat")
 v.fishing.cancel()
 step(10)
 check(not g.anchored() and n.point!=held,"resume drift after fishing")
 drive(tern,n.waypoint(n.FIRST_BREAK))
 tap(KEY_X)
 await settle()
 check(n.anchored and g.anchored() and not n.steering,"stop at launch")
 held=n.point
 g.surf.begin()
 step(40)
 check(g.surf.active and n.point==held and g.anchored(),"launch keeps boat")
 tap(KEY_R)
 await settle()
 check(not g.surf.active and n.anchored and n.point==held,"reboard at same point")
 n.unmoor()
 check(not n.anchored and n.steering,"weigh anchor on departure")
 n.moor(2)
 v.reset_position()
 g.site.refresh()
 step(4)
 tap(KEY_X)
 step(18)
 check(n.moored==2 and n.point==n.BERTH[2] and g.anchored(),"no undocking with X")
 var dusk:bool=g.evening
 tap(KEY_T)
 step(2)
 check(dusk!=g.evening and g.surf.sea.last_light==int(g.evening),"dusk updates spray")

func verify_combinations(tern:bool):
 boat="Tern" if tern else "Raft"
 drive(tern,Vector2.ZERO)
 step(5)
 tap(KEY_Q)
 step(3)
 tap(KEY_X)
 await settle()
 check(not n.steering and not v.camera_mode and not g.anchored(),"leaving helm puts away camera")
 await capture("drifting")
 tap(KEY_X)
 check(n.anchored,"X after camera stop anchors")
 step(2)
 await capture("anchored")
 tap(KEY_G)
 check(v.fishing.phase==v.fishing.AIM,"G after camera stop casts")
 if v.fishing.phase:v.fishing.cancel()
 drive(tern,n.waypoint(n.FIRST_BREAK))
 step(5)
 tap(KEY_R)
 var p:Vector2=n.point
 step(15)
 check(not n.steering and n.anchored and n.point==p and g.surf.spot!=null,"R at launch holds boat")
 drive(tern,Vector2.ZERO)
 step(5)
 tap(KEY_P)
 step(2)
 await capture("still")
 tap(KEY_6)
 p=n.point
 step(15)
 check(n.cruise and not g.paused_motion and p!=n.point,"departing by number key resumes motion")
 if g.paused_motion:tap(KEY_P)
 tap(KEY_P)
 tap(KEY_TAB)
 tap(KEY_7)
 p=n.point
 step(15)
 check(n.cruise and not g.paused_motion and p!=n.point and n.target==6,"departing by chart resumes motion")
 if g.paused_motion:tap(KEY_P)
 # Project an actual ink label into viewport pixels and send a left click.
 tap(KEY_P)
 tap(KEY_TAB)
 step(33)
 var chart=v.kit.chart
 var uv:Vector2=chart.break_row(0).get_center()/chart.SHEET-Vector2(.5,.5)
 var label:Vector3=v.kit.page.to_global(Vector3(uv.x,-uv.y,.0))
 var event:=InputEventMouseButton.new()
 event.position=g.camera.unproject_position(label)
 await capture("map")
 event.button_index=MOUSE_BUTTON_LEFT
 event.pressed=true
 g._unhandled_input(event)
 p=n.point
 step(15)
 check(not v.panel and n.target==n.FIRST_BREAK and n.cruise and not g.paused_motion and p!=n.point,"clicking the paper chart resumes motion")
 await capture("course")
 if v.panel:tap(KEY_TAB)
 if g.paused_motion:tap(KEY_P)

func run():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 n=g.nav
 v=g.voyage
 step(20)
 check(g.diary.read_only and g.anchored() and n.point==Vector2.ZERO,"protected start")
 for tern in [false,true]:await verify(tern)
 for tern in [false,true]:await verify_combinations(tern)
 print("BOAT SCENE ",checks," checks, ",failures.size()," failures ",failures)
 await g.leave_scene(0 if failures.is_empty() else 1)
