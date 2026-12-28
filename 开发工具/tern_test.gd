extends SceneTree
# godot --headless --script 开发工具/tern_test.gd -- sandbox
var g
var n
var v
var boat
var failures=0
var checks=0
func _initialize():call_deferred("start")
func check(ok,label):
 checks+=1
 if not ok:
  failures+=1
  print("FAIL ",label," action=",v.action," pos=",g.pos," port=",n.moored)
func tap(key,down=true):
 var event=InputEventKey.new()
 event.physical_keycode=key
 event.pressed=down
 g._unhandled_input(event)
func settle():
 for i in 300:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat,"fade")
 for i in 3:g._process(.05)
func aim(at):
 var dir=g.camera.global_position.direction_to(at)
 g.yaw=atan2(-dir.x,-dir.z)-n.course
 g.pitch=asin(dir.y)
 for i in 5:g._process(.05)
func orbit_radius():
 return g.camera.global_position.distance_to(boat.frame.origin+Vector3.UP*1.35)
func snap(label):
 var args=OS.get_cmdline_user_args()
 if DisplayServer.get_name()=="headless" or args.size()<2:return
 for i in 12:
  n.tick(.033,1.)
  await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(args[-1].path_join(label+".png"))
func board():
 aim(boat.hull.to_global(Vector3(.72,1.68,.06) if n.moored==0 else Vector3(0,1.3,2.13)))
 check(v.action=="board","boarding prompt")
 tap(KEY_E)
 await settle()
 check(n.aboard_tern() and n.steering and not boat.cable.visible,"boarding")
 check(g.raft.position.is_equal_approx(n.world(n.BERTH[0],.414)),"raft stays home")
func sail(k):
 tap(KEY_1+k)
 check(n.cruise,"autopilot")
 for i in 900:
  if g.changing_seat or not n.cruise:break
  g._process(.05)
 await settle()
 check(n.moored==k and not n.steering and g.walkable(g.pos),"land "+str(k))
 check(g.diary.place==k and g.diary.tern==(k!=0),"save berth")
func surf_offshore():
 var s=g.surf
 tap(KEY_7)
 check(n.cruise and n.target==n.FIRST_BREAK+1,"offshore break selected")
 for j in 1150:
  if g.changing_seat or not n.cruise:break
  g._process(.05)
 await settle()
 check(n.aboard_tern() and not n.steering and v.action=="surf","longboard visible from stern")
 if v.action!="surf":return
 var boat_pos=n.point
 tap(KEY_E)
 if not s.active:
  check(false,"launch from Tern")
  return
 check(s.spot.index==1 and not g.body.visible,"outer reef, no first-person body")
 tap(KEY_W)
 for j in 330:
  g._process(1./30.)
  if s.run.elapsed>1.2:break
 tap(KEY_W,false)
 check(s.run.phase==s.Ride.Phase.RIDING and s.run.speed>8.,"catch the offshore set")
 for j in 104:g._process(1./30.)
 check(s.run.phase==s.Ride.Phase.RIDING and n.point==boat_pos,"free ride beside a stopped Tern")
 var args=OS.get_cmdline_user_args()
 if DisplayServer.get_name()!="headless" and args.size()>1:
  await RenderingServer.frame_post_draw
  check(root.get_texture().get_image().save_png(args[-1].path_join("offshore.png"))==OK,"outer wave photo")
 tap(KEY_R)
 await settle()
 check(not s.active and n.aboard_tern() and n.point==boat_pos and g.walkable(g.pos) and not g.body.visible,"return to same stern")
 tap(KEY_E)
 await settle()
 check(n.steering and n.tern,"resume pilot boat after ride")

func verify_save():
 var folder=OS.get_cmdline_user_args()[-1]
 if folder=="sandbox":return
 var path=folder.path_join("tern-test-"+str(Time.get_ticks_usec()))+"/"
 var diary=preload("res://diary.gd").new()
 diary.start(false,path)
 check(diary.journal(n,false),"write remote berth")
 var restored=preload("res://diary.gd").new()
 restored.start(false,path)
 check(restored.place==1 and restored.tern,"load remote vessel")
 var legacy=JSON.parse_string(FileAccess.get_file_as_string(path+"voyage.json"))
 legacy.erase("tern")
 var file=FileAccess.open(path+"voyage.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(legacy))
 file.close()
 restored.start(false,path)
 check(restored.place==1 and not restored.tern,"legacy raft save")
func start():
 if not OS.get_cmdline_user_args().has("sandbox"):quit(2);return
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 # Only the simulated key events should affect the capture.
 g.set_process_unhandled_input(false)
 n=g.nav
 v=g.voyage
 boat=g.site.tern
 n.moor(0)
 g.site.refresh()
 g.pos=Vector2(-1.21,-4.83)
 await settle()
 aim(boat.spot.global_position)
 check(v.action=="tern","lamp priority")
 tap(KEY_E)
 check(boat.spot.visible,"lamp")
 await board()
 if not n.aboard_tern():quit(1);return
 tap(KEY_L)
 check(not boat.spot.visible,"helm lamp")
 var old=n.course
 for i in 16:n.tick(.05,1.,.35)
 check(n.speed>0. and n.course!=old,"forward and turn")
 for i in 18:n.tick(.05,-1.)
 check(n.speed<0.,"reverse")
 n.point=Vector2(0,0)
 n.course=0.
 n.find_nearby()
 n.turn=0.
 for i in 40:n.tick(.05,1.)
 g._process(.016)
 check(boat.gauges[0].text.begins_with("KT") and boat.lever.rotation.x>0.,"live instruments")
 await snap("chase")
 var near_dist=orbit_radius()
 check(absf(near_dist-8.9)<.05,"external helm")
 tap(KEY_Z)
 for i in 15:g._process(.033)
 check(boat.wide_view and absf(orbit_radius()-13.6)<.2,"wide chase")
 await snap("wide")
 tap(KEY_Q)
 g._process(.033)
 check(v.camera_mode and orbit_radius()>12.,"photo stays outside")
 tap(KEY_Q)
 tap(KEY_Z)
 for i in 15:g._process(.033)
 check(absf(orbit_radius()-near_dist)<.4,"near chase restored")
 tap(KEY_X)
 await settle()
 check(not n.steering and g.walkable(g.pos) and not g.walkable(Vector2.ZERO),"stern bounds")
 tap(KEY_G)
 check(v.fishing.phase!=0,"cast")
 tap(KEY_ESCAPE)
 tap(KEY_E)
 await settle()
 check(n.steering and orbit_radius()>8.,"resume outside")
 await surf_offshore()
 await sail(1)
 verify_save()
 check(not g.walkable(Vector2.ZERO),"remote pier bounds")
 tap(KEY_R)
 await settle()
 check(g.pos.y< -3.96 and g.walkable(g.pos),"safe reset on remote pier")
 await board()
 await sail(2)
 await board()
 await sail(0)
 check(not n.tern and boat.cable.visible and g.site.bridge.visible,"both vessels back")
 tap(KEY_R)
 await settle()
 tap(KEY_E)
 await settle()
 check(n.steering and not n.tern and g.body.visible,"raft helm")
 print("TERN ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)
