extends SceneTree
# Play through a wipeout, retry, flag run and return via real key events and the game's own update.
var g
var s
var v
var out
var passed=0
var problems=[]
var held={}
var headless
func _initialize():call_deferred("start")
func check(condition,label):
 if not condition:
  problems.append(label)
  print("ISSUE ",label," ",s.run.phase," ",s.run.distance," m  u ",s.run.cross_wave)
 else:passed+=1
func step(n=1):
 for i in n:g._process(1./30.)
func key(code,down):
 var e=InputEventKey.new()
 e.physical_keycode=code
 e.pressed=down
 g._unhandled_input(e)
 held[code]=down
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
 if headless:return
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
 s=g.surf
 v=g.voyage
 step(5)
 check(v.action=="drive","helm remains first action")
 await snap("00_deck")
 tap(KEY_Y)
 await settle()
 check(s.active and s.run.phase==s.Ride.Phase.READY and not g.body.visible,"launch from deck")
 check(s.rig!=null and s.rig.skeleton!=null and s.rig.rider.skin!=null and s.rig.clips.has("Air"),"skinned rider and animation loaded")
 step(36)
 await snap("01_ready")
 tap(KEY_SPACE)
 step(45)
 check(s.run.phase==s.Ride.Phase.RIDING and s.run.distance>5.,"moving")
 await snap("02_ride")
 tap(KEY_P)
 var at=s.run.distance
 step(18)
 check(s.run.distance==at,"photo freeze")
 tap(KEY_P)
 key(KEY_D,true)
 step(25)
 await snap("03_warning")
 step(22)
 key(KEY_D,false)
 check(s.run.phase==s.Ride.Phase.FALLEN,"over the lip")
 await snap("04_spill")
 step(30)
 await snap("05_fallen")
 tap(KEY_SPACE)
 await settle()
 check(s.active and s.run.distance==0. and s.run.passes==0,"retry clears run")
 key(KEY_W,true)
 step(18)
 tap(KEY_SPACE)
 step(14)
 check(s.run.height>.45,"pop off the lip")
 var lift=s.run.vertical
 tap(KEY_SPACE)
 check(s.run.vertical==lift,"no double jump")
 await snap("06_air")
 step(22)
 check(s.run.landings==1 and s.run.height==0.,"land")
 if not headless:
  var count=g.diary.film.size()
  tap(KEY_Q)
  for i in 4:await process_frame
  check(g.diary.film.size()==count+1 and not v.taking and not g.diary.film[0].tower,"save ride photo")
  step(6)
 key(KEY_W,false)
 tap(KEY_ESCAPE)
 at=s.run.distance
 step(22)
 check(v.panel==v.PAUSE and s.run.distance==at,"pause freezes ride")
 tap(KEY_J)
 check(v.panel==v.PAUSE,"pause blocks album")
 tap(KEY_ESCAPE)
 var r=s.run
 var stage=0
 for i in 1100:
  if r.phase!=r.Phase.RIDING:break
  var goal=r.GATES[r.next_gate].y if r.next_gate<r.GATES.size() else 0.
  var aim=goal-r.cross_wave-r.side_speed*.279-r.bank*.76
  var steer=signf(aim) if absf(aim)>.25 else 0.
  if held.get(KEY_D,false)!=(steer>0):key(KEY_D,steer>0)
  if held.get(KEY_A,false)!=(steer<0):key(KEY_A,steer<0)
  step()
  if stage==0 and r.distance>32.:
   await snap("07_cut")
   stage+=1
  elif stage==1 and r.distance>48.:
   await snap("08_gate")
   stage+=1
  elif stage==2 and r.distance>99.:
   await snap("09_island")
   tap(KEY_T)
   stage+=1
  elif stage==3 and r.distance>127.:
   await snap("10_sunset")
   stage+=1
  elif stage==4 and r.distance>197.:
   await snap("11_finish_line")
   stage+=1
 print("SURF ",r.distance," m, ",r.passes," gates, ",r.score()," points, ",r.elapsed," s")
 check(r.phase==r.Phase.FINISHED and r.passes==6 and s.best()==r.score(),"full run and high score")
 step(32)
 await snap("12_finish")
 tap(KEY_R)
 await settle()
 check(not s.active and g.body.visible and g.raft.visible and g.nav.point==Vector2.ZERO and v.action=="drive","return to boat")
 check(not g.sea_mat.get_shader_parameter("surfing") and not g.nav.steering,"restore normal sea")
 tap(KEY_E)
 await settle()
 check(g.nav.steering,"helm still works")
 tap(KEY_Y)
 await settle()
 check(s.active and not g.nav.steering,"stop helm to ride")
 tap(KEY_Y)
 await settle()
 check(not s.active and g.walkable(g.pos),"rejoin on safe planks")
 print("SURF RESULT ",passed," passed ",problems.size()," failed ",problems)
 await g.leave_scene()
 quit(0 if problems.is_empty() else 1)
