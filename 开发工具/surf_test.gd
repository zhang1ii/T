extends SceneTree
# From the wheel to a natural break, into the barrel, then back to the same boat.
var g
var s
var v
var out
var passed=0
var problems=[]
var headless
var min_hull=INF
var min_water=INF
var max_move=0.
var max_turn=0.
var offscreen=0
var profile_error=0.
func _initialize():call_deferred("start")
func check(condition,label):
 if not condition:
  problems.append(label)
  print("ISSUE ",label," ",g.nav.point," ",v.action)
 else:passed+=1
func step(n=1):
 for i in n:
  var view=g.camera.global_transform
  g._process(1./30.)
  if not s.active:continue
  # Sample the columns at the rider with the shader's linear filtering.
  var r=s.run
  var x=r.s/r.spot.length*(r.spot.SAMPLES-1)
  var j=floori(x)
  var row=r.spot.index
  var a=s.sea.columns.get_pixel(j,row)
  var b=s.sea.columns.get_pixel(j+1,row)
  var w=a.lerp(b,x-j)
  profile_error=maxf(profile_error,r.wave.distance_to(Vector4(w.r,w.g,w.b,w.a)))
  var pos=g.camera.global_position
  var lens=Vector2(pos.x,pos.z)
  var turn=view.basis.get_rotation_quaternion().angle_to(g.camera.global_basis.get_rotation_quaternion())
  max_turn=maxf(max_turn,rad_to_deg(turn))
  max_move=maxf(max_move,pos.distance_to(view.origin))
  min_water=minf(min_water,pos.y-g.surface_y(lens))
  if s.run.age<s.HANDOFF:continue
  var closest=Geometry2D.get_closest_point_to_segment(g.nav.point,s.run.point(),lens)
  min_hull=minf(min_hull,closest.distance_to(g.nav.point))
  if not g.camera.is_position_in_frustum(s.rig.global_position+Vector3.UP*.62):offscreen+=1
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
 var board_view=s.waiting_board.global_transform
 var start_view=g.camera.global_transform
 var start_clock=g.clock
 var columns=s.sea.columns.get_data()
 var mark=reef.at(61.,-.5)
 var surface=g.surface_y(mark)
 var before_yaw=g.yaw
 g.yaw+=PI
 g.move_player(0.)
 v.find_action()
 check(v.action!="surf","look at the board to launch")
 g.yaw=before_yaw
 g.move_player(0.)
 tap(KEY_E)
 if not s.active:
  check(false,"board reachable")
  await g.leave_scene(1)
  return
 var r=s.run
 check(g.clock==start_clock and absf(surface-g.surface_y(mark))<.001 and s.sea.columns.get_data()==columns,"no wave reset or grid shift on E")
 check(g.camera.global_transform.is_equal_approx(start_view),"no camera cut on E")
 check(s.rig.position.distance_to(board_view.origin)<.002 and s.rig.basis.z.distance_to(board_view.basis.z)<.002,"same board height and attitude")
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
 check(r.phase==r.Phase.RIDING and n.point==boat and r.wave.y>5. and r.age<10.,"catch a moving wave")
 var first_id=r.caught_id
 step(10)
 await snap("06_stand")
 step(49)
 key(KEY_W,false)
 step(82)
 check(r.phase==r.Phase.RIDING and r.wave.z>.85 and r.speed>8. and r.point().distance_to(boat)>30.,"inside the barrel, in sea coordinates")
 await snap("07_tube")
 var fov=g.camera.fov
 tap(KEY_P)
 var at=r.point()
 var clock_before=g.clock
 var frozen_view=g.camera.global_transform
 var frozen_sheet=s.sea.columns.get_data()
 step(18)
 check(g.camera.global_transform.is_equal_approx(frozen_view) and g.camera.fov==fov and s.sea.columns.get_data()==frozen_sheet,"freeze camera, lens and shared profile")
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
 check(r.landings==1 and r.height==0. and r.glide>0.,"land on the same face")
 key(KEY_D,true)
 for i in 42:
  step()
  if r.cross_wave>-.06:break
 check(r.bank>.6 and r.side_speed>1.,"carve up the face")
 await snap("09_cut")
 key(KEY_D,false)
 step(27)
 check(r.rail>.45 and r.cut_ready,"trim on the high line")
 await snap("09_high_line")
 key(KEY_A,true)
 for i in 30:
  step()
  if not r.cut_ready:break
 key(KEY_A,false)
 check(r.bank<-.65 and r.side_speed< -1. and r.glide>.7,"cut back with speed")
 await snap("09_drop")
 step(45)
 tap(KEY_T)
 step(4)
 await snap("10_sunset")
 tap(KEY_T)
 key(KEY_D,true)
 for i in 103:
  step()
  if r.phase==r.Phase.FALLEN:break
 key(KEY_D,false)
 check(r.phase==r.Phase.FALLEN,"over the lip")
 var spill=r.point()
 step(10)
 await snap("11_spill")
 step(41)
 check(r.phase==r.Phase.PADDLING and r.point().distance_to(spill)<16. and r.s>130.,"remount at the wipeout")
 await snap("11_remount")
 key(KEY_W,true)
 for i in 450:
  step()
  if r.elapsed>2.:break
 key(KEY_W,false)
 check(r.phase==r.Phase.RIDING and r.caught_id>first_id and r.elapsed>1.9 and absf(r.clock-g.clock)<.001,"recatch in world time")
 print("CAMERA  hull %.2f m  water %.2f m  step %.2f m  turn %.2f deg  offscreen %d"%[min_hull,min_water,max_move,max_turn,offscreen])
 print("PROFILE  largest column interpolation error ",profile_error)
 check(profile_error<.045 and s.sea.profile==g.sea_mat.get_shader_parameter("wave_profile") and s.sea.profile==s.sea.spray.get_shader_parameter("wave_profile"),"water, spindrift and board share the same face")
 check(min_hull>3.1 and min_water>.48,"camera and sightline clear the boat and water")
 check(max_move<1.25 and max_turn<6. and offscreen==0,"bounded tracking at 30 fps, rider in view")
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
 tap(KEY_G)
 check(v.fishing.phase!=0 and not s.active,"fishing remains available")
 tap(KEY_ESCAPE)
 print("SURF RESULT ",passed," passed ",problems.size()," failed ",problems)
 await g.leave_scene(0 if problems.is_empty() else 1)
