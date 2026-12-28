extends SceneTree
# From the wheel to a natural break, into the barrel, then back to the same boat.
var g
var s
var v
var out
var passed=0
var problems=[]
var headless
func _initialize():call_deferred("start")
func check(condition,label):
 if not condition:
  problems.append(label)
  print("ISSUE ",label," ",g.nav.point," ",v.action)
 else:passed+=1
func step(n=1):
 for i in n:g._process(1./30.)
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
 check(not g.changing_seat,"transition finished")
 step(3)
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
 s=g.surf
 v=g.voyage
 step(5)
 check(v.action=="drive","helm remains first action")
 await snap("00_deck")
 var n=g.nav
 var chart=v.kit.chart
 tap(KEY_Y)
 s.begin()
 check(not s.active and n.point==Vector2.ZERO and not g.changing_seat,"no global launch or surf in calm water")
 tap(KEY_TAB)
 step(33)
 for i in 2:check(chart.pick(chart.break_row(i).get_center())==n.FIRST_BREAK+i,"both surf rows can be selected")
 await snap("01_chart")
 tap(KEY_TAB)
 step(21)
 tap(KEY_E)
 await settle()
 tap(KEY_Y)
 step(3)
 check(n.steering and not s.active and not g.changing_seat,"Y does not interrupt the helm")
 tap(KEY_6)
 check(n.target==n.FIRST_BREAK and n.cruise,"sail to the southern break")
 for i in 1100:
  if g.changing_seat or not n.steering:break
  if i==102:await snap("02_sailing")
  step()
 await settle()
 step(13)
 var boat=n.point
 var reef=s.sea.spots[0]
 check(not n.steering and n.dist(n.FIRST_BREAK)<1. and reef.near(boat),"stop within paddling distance")
 check(v.action=="surf" and v.visible_hint and s.waiting_board.visible and not s.active,"launch is an interaction with a real board")
 check(s.sea.sheets[0].visible and s.sea.sheets[0].mesh!=null and s.sea.mist[0].visible,"wave and spray visible before launch")
 await snap("03_arrival")
 if not s.spot:
  await g.leave_scene(1)
  return
 var board=s.board_point(reef)
 tap(KEY_E)
 if not s.active:
  check(false,"board reachable")
  await g.leave_scene(1)
  return
 var r=s.run
 check(not g.body.visible and g.raft.visible and r.point().distance_to(board)<.002 and not s.waiting_board.visible,"launch on the waiting board, keep the boat")
 check(s.rig.skeleton and s.rig.rider.skin and s.rig.clips.has("Air"),"skinned rider and animation loaded")
 tap(KEY_SPACE)
 step(40)
 check(r.phase==r.Phase.PADDLING and r.landings==0 and r.s<58.,"no jump or automatic start in flat water")
 await snap("04_waiting")
 key(KEY_W,true)
 step(16)
 await snap("05_paddle")
 for i in 330:
  if r.phase==r.Phase.RIDING:break
  step()
 check(r.phase==r.Phase.RIDING and n.point==boat and r.wave.y>5.,"catch a moving wave")
 step(10)
 await snap("06_stand")
 step(49)
 key(KEY_W,false)
 step(82)
 check(r.phase==r.Phase.RIDING and r.wave.z>.85 and r.speed>8. and r.point().distance_to(boat)>30.,"inside the barrel, in sea coordinates")
 await snap("07_tube")
 tap(KEY_P)
 var at=r.point()
 var clock_before=g.clock
 step(18)
 check(r.point()==at and g.clock==clock_before and absf(r.clock-clock_before)<.001,"freeze water and board")
 if not headless:
  var count=g.diary.film.size()
  tap(KEY_Q)
  for i in 6:await process_frame
  check(g.diary.film.size()==count+1 and not v.taking and not g.diary.film[0].tower,"save ride photo")
  step(6)
 tap(KEY_P)
 tap(KEY_ESCAPE)
 step(22)
 check(v.panel==v.PAUSE and r.point()==at,"pause freezes ride")
 tap(KEY_J)
 check(v.panel==v.PAUSE,"pause blocks album")
 tap(KEY_ESCAPE)
 tap(KEY_SPACE)
 step(15)
 check(r.height>.5,"pop off the face")
 var lift=r.vertical
 tap(KEY_SPACE)
 check(r.vertical==lift,"no double jump")
 await snap("08_air")
 step(28)
 check(r.landings==1 and r.height==0.,"land")
 key(KEY_D,true)
 step(14)
 check(r.bank>.6 and r.side_speed>1.,"carve up the face")
 await snap("09_cut")
 key(KEY_D,false)
 step(27)
 key(KEY_A,true)
 step(14)
 key(KEY_A,false)
 check(r.bank<-.65 and r.side_speed< -1.,"cut back")
 step(45)
 tap(KEY_T)
 step(4)
 await snap("10_sunset")
 tap(KEY_T)
 key(KEY_D,true)
 for i in 70:
  step()
  if r.phase==r.Phase.FALLEN:break
 key(KEY_D,false)
 check(r.phase==r.Phase.FALLEN,"over the lip")
 step(10)
 await snap("11_spill")
 step(41)
 check(r.phase==r.Phase.PADDLING and r.s>130.,"remount at the wipeout")
 key(KEY_W,true)
 for i in 450:
  step()
  if r.elapsed>2.:break
 key(KEY_W,false)
 check(r.phase==r.Phase.RIDING and r.elapsed>1.9 and absf(r.clock-g.clock)<.001,"recatch in world time")
 await snap("12_again")
 tap(KEY_Y)
 check(s.active and not g.changing_seat,"Y cannot end the ride")
 tap(KEY_R)
 await settle()
 check(not s.active and g.body.visible and g.raft.visible and n.point==boat and v.action=="drive","return to helm on same boat")
 check(not g.sea_mat.get_shader_parameter("surfing") and not n.steering and s.sea.sheets[0].visible,"the break persists")
 await snap("13_return")
 tap(KEY_E)
 await settle()
 check(n.steering and not s.waiting_board.visible,"helm still works")
 tap(KEY_X)
 await settle()
 step(7)
 check(v.action=="surf" and v.visible_hint and not s.active,"manual stop inside surf zone")
 print("SURF RESULT ",passed," passed ",problems.size()," failed ",problems)
 await g.leave_scene(0 if problems.is_empty() else 1)
