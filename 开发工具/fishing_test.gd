extends SceneTree
# Run with -- sandbox [screenshot_directory]. Simulate inputs on the real sea scene.
const Diary=preload("res://diary.gd")
var g
var n
var v
var f
var d
var checks=0
var errors=[]
var folder="user://fishing_"+str(Time.get_ticks_usec())+"/"
func _initialize():call_deferred("start")
func check(ok,label):
 checks+=1
 if not ok:
  errors.append(label)
  print("ISSUE ",label)
func tap(key):
 var event=InputEventKey.new()
 event.physical_keycode=key
 event.pressed=true
 g._unhandled_input(event)
func step(times=1):
 for j in times:g._process(.05)
func settle():
 for j in 100:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat,"transition")
 step(8)
func snap(label):
 var args=OS.get_cmdline_user_args()
 if DisplayServer.get_name()=="headless" or args.size()<2:return
 for i in 2:await RenderingServer.frame_post_draw
 var image=root.get_texture().get_image()
 check(image.save_png(args[-1].path_join(label+".png"))==OK,label)
func in_view(node):
 var pt=node.global_position
 var viewport=g.camera.get_viewport().get_visible_rect()
 return not g.camera.is_position_behind(pt) and viewport.grow(-32.).has_point(g.camera.unproject_position(pt))
func hook():
 tap(KEY_G)
 check(f.phase==f.WAITING and g.player_lock and f.rig.visible,"cast")
 step(ceili(f.delay/.05)+3)
 check(f.phase==f.BITE,"bite")
 check(in_view(f.bobber) and in_view(f.rod),"float and rod project into view")
func start():
 if not OS.get_cmdline_user_args().has("sandbox"):
  print("Please add -- sandbox")
  quit(2)
  return
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.stable=true
 n=g.nav
 v=g.voyage
 f=v.fishing
 d=g.diary
 d.start(false,folder)
 d.chapter=1
 d.target=1
 d.coffees=2
 d.persist()
 var path=folder+"voyage.json"
 var old=JSON.parse_string(FileAccess.get_file_as_string(path))
 old.erase("bag")
 var file=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(old))
 file.close()
 check(d.read(path) and d.bag.is_empty() and d.chapter==1,"v1 without bag")
 n.target=d.target
 step(10)
 await snap("01_deck")
 tap(KEY_G)
 step(9)
 tap(KEY_G)
 check(not f.phase and not g.player_lock and d.bag.is_empty(),"early reel")
 tap(KEY_G)
 step(170)
 check(not f.phase and d.bag.is_empty(),"timeout")
 for key in [KEY_ESCAPE,KEY_B,KEY_TAB,KEY_Q,KEY_J,KEY_H,KEY_R]:
  tap(KEY_G)
  tap(key)
  check(not f.phase and not f.rig.visible and d.bag.is_empty(),"interrupt %d"%key)
  if v.panel or v.camera_mode:tap(KEY_ESCAPE)
  step(10)
  check(not g.player_lock and not v.panel,"unlock")
 tap(KEY_G)
 v.lose_focus()
 check(v.panel==v.PAUSE and not f.phase and d.bag.is_empty(),"focus loss")
 tap(KEY_ESCAPE)
 hook()
 await snap("02_bite")
 var click=InputEventMouseButton.new()
 click.button_index=MOUSE_BUTTON_LEFT
 click.pressed=true
 g._unhandled_input(click)
 check(f.count(0)==1 and not f.phase and not g.player_lock,"first catch")
 var reload=Diary.new()
 reload.start(false,folder)
 check(reload.bag==d.bag and reload.coffees==2 and reload.chapter==1,"persist catch and chapter")
 for j in 2:
  hook()
  tap(KEY_G)
 check(f.count(0)+f.count(1)==3 and f.collected()==2,"stack near shore")
 tap(KEY_TAB)
 step(10)
 var chart=v.kit.chart
 check(chart.pick(chart.legend(2))==2,"Ono chart hit")
 check(chart.pick(chart.fishing_row(0).get_center())==3,"bay chart hit")
 await snap("03_chart")
 tap(KEY_ESCAPE)
 tap(KEY_E)
 await settle()
 check(n.steering,"helm")
 tap(KEY_G)
 check(not f.phase and n.steering,"cannot cast at helm")
 tap(KEY_X)
 await settle()
 check(not n.steering and not n.speed,"stop")
 tap(KEY_TAB)
 step(10)
 var cursor=v.kit.position_of(chart.fishing_row(0).get_center()/chart.SHEET)
 check(v.kit.hover(cursor)==3,"projected ground hit")
 tap(KEY_SPACE)
 await settle()
 check(n.cruise and n.target==3,"depart from map")
 for frame in 1100:
  if g.changing_seat:break
  g._process(.05)
 await settle()
 check(not n.steering and n.moored==-1 and n.fishing_zone()==2,"stop at amber")
 check(in_view(f.buoys[0]),"arrival faces buoy")
 hook()
 tap(KEY_G)
 check(f.count(4)==1,"amber reward")
 tap(KEY_TAB)
 step(10)
 check(chart.pick(chart.fishing_row(1).get_center())==4,"outer chart hit")
 await snap("04_offshore")
 tap(KEY_ESCAPE)
 n.point=Vector2(350,0)
 step(3)
 for i in 2:
  hook()
  tap(KEY_G)
 check(f.count(2)==1 and f.count(3)==1,"offshore pool")
 n.point=n.GROUNDS[1]
 n.course=0.
 step(5)
 hook()
 await snap("05_reef")
 tap(KEY_G)
 check(f.count(5)==1 and f.collected()==6,"reef reward")
 tap(KEY_B)
 step(10)
 await snap("06_bag")
 tap(KEY_B)
 tap(KEY_E)
 await settle()
 tap(KEY_5)
 check(n.target==4 and n.cruise,"keyboard ground")
 reload=Diary.new()
 reload.start(false,folder)
 check(reload.ok and not reload.recovered and reload.bag==d.bag and reload.target==1 and reload.place==-1,"port target stays compatible")
 tap(KEY_X)
 await settle()
 n.moor(0)
 g.site.refresh()
 g.pos=Vector2(.05,-5.)
 tap(KEY_G)
 check(not f.phase,"no fishing ashore")
 tap(KEY_R)
 tap(KEY_G)
 check(f.phase and n.valid(f.landing,.8),"avoid pier")
 tap(KEY_ESCAPE)
 d.land(0)
 d.bag["old_item"]=7
 v.save()
 tap(KEY_G)
 step(ceili(f.delay/.05)+3)
 tap(KEY_G)
 var latest=Diary.new()
 latest.start(false,folder)
 check(latest.bag==d.bag and latest.bag.old_item==7 and latest.place==0,"retain berth and other items")
 tap(KEY_G)
 step(ceili(f.delay/.05)+3)
 d.ok=false
 tap(KEY_G)
 check(not f.phase and not g.player_lock and v.moment.contains("无法保存"),"report persistence failure")
 tap(KEY_ESCAPE)
 print("FISHING ",checks," checks, ",errors.size()," issues ",errors)
 g.reflection.detach()
 g.queue_free()
 await process_frame
 quit(errors.size())
