extends SceneTree
# Real sea scene, isolated v1 journal, no display required.
const Diary=preload("res://diary.gd")
var g
var n
var v
var f
var d
var checks=0
var errors=[]
var folder="user://fishing_"+str(Time.get_ticks_usec())+"/"

# Replace only the GPU readback. Exercise the real title, JPG, album and save.
class TestShutter:
 var taking=false
 var flash=.0
 var host
 var called=false
 func capture(title,tower,dolphin,pair):
  called=true
  var img=Image.create(160,90,false,Image.FORMAT_RGB8)
  img.fill(Color("347a88"))
  host.develop(img,title,host.g.evening,tower,dolphin,pair)

func _initialize():call_deferred("start")
func check(ok,label):
 checks+=1
 if not ok:
  errors.append(label)
  print("ISSUE ",label," phase ",f.phase," position ",n.point)
func key(code,down):
 var event=InputEventKey.new()
 event.physical_keycode=code
 event.pressed=down
 g._unhandled_input(event)
func tap(code):
 key(code,true)
 key(code,false)
func mouse(down,button=MOUSE_BUTTON_LEFT,pt=Vector2.ZERO):
 var event=InputEventMouseButton.new()
 event.button_index=button
 event.pressed=down
 event.position=pt
 g._unhandled_input(event)
func move(rel):
 var event=InputEventMouseMotion.new()
 event.relative=rel
 g._unhandled_input(event)
func step(times=1):
 for j in times:g._process(.05)
func until(phase,frames):
 for j in frames:
  if f.phase==phase:return true
  step()
 return f.phase==phase
func settle():
 for j in 100:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat,"transition")
 step(8)
func in_view(node):
 var pt=node.global_position
 var viewport=g.camera.get_viewport().get_visible_rect()
 return not g.camera.is_position_behind(pt) and viewport.grow(-32.).has_point(g.camera.unproject_position(pt))

func hook(hold=9):
 key(KEY_G,true)
 step(hold)
 key(KEY_G,false)
 check(f.phase==f.FLIGHT and g.player_lock and f.rig.visible,"cast")
 check(until(f.WAITING,28) and f.rig.spray.visible_instance_count>0,"splash")
 check(until(f.BITE,104),"bite")
 step(3)
 check(in_view(f.rig.bobber) and in_view(f.rig.shaft[7]),"float and rod project into view")

func catch_fish():
 var before=d.book.entries.size()
 mouse(true)
 check(f.phase==f.FIGHT and d.book.entries.size()==before,"no instant catch")
 var bend=.0
 for j in 570:
  if f.phase!=f.FIGHT:break
  if f.fight.surging and f.held:mouse(false)
  elif not f.fight.surging and not f.held:mouse(true)
  step()
  bend=maxf(bend,f.rig.bend)
 mouse(false)
 check(f.phase==f.LIFT and bend>.15 and d.book.entries.size()==before,"bent rod, lift before award")
 step(16)
 var model=f.rig.model
 check(model.visible and model.global_position.y>g.surface_y(f.point)+.22,"clears the sea")
 check(until(f.SHOW,24) and d.book.entries.size()==before+1,"exactly one catch")
 if f.phase!=f.SHOW:return
 step(6)
 check(f.rig.hands[0].visible and in_view(model),"in hand")
 check(v.in_frame(model.to_global(Vector3.LEFT*.5),.03) and v.in_frame(model.to_global(Vector3.RIGHT*.5),.03),"album crop includes nose and tail")
 check(is_equal_approx(model.scale.x,f.result.mm*.001) and model.index==f.species,"true size and species")
 move(Vector2(69,0))
 step()
 check(absf(f.turn_view)>.12 and d.book.entries.size()==before+1,"rotate without awarding twice")

func check_water():
 f.school.rng.seed=824
 step(32)
 var nearby=f.school.center
 check(f.school.near(nearby) and not f.school.near(nearby+Vector2.RIGHT*8.),"school radius")
 step(14)
 check(f.school.center.distance_to(nearby)>.1 and f.school.data.size()==7,"moving school")
 check(f.zone_at(n.ROCK+Vector2(0,39))==5,"reef shallows")
 for pool in f.Book.POOLS:
  var i=pool[0]
  var j=pool[1]
  var shrimp=f.habitat_weight(i,false,.0)/f.habitat_weight(j,false,.0)
  f.bait=1
  var spoon=f.habitat_weight(i,false,.0)/f.habitat_weight(j,false,.0)
  f.bait=0
  var chop=f.habitat_weight(i,false,1.)/f.habitat_weight(j,false,1.)
  check(not is_equal_approx(shrimp,spoon) and not is_equal_approx(shrimp,chop),"bait and wave weighting "+str(i))
 check(f.habitat_weight(11,true,.0)>f.habitat_weight(11,false,.0),"dusk")
 var dry_rng=f.rng.state
 f.landing=f.school.center
 f.pick_fish()
 var early=f.delay
 f.rng.state=dry_rng
 f.landing+=Vector2.RIGHT*8.
 f.pick_fish()
 check(early<f.delay,"shorter wait near school")
 f.rng.state=dry_rng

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
 f.rng.seed=156
 d=g.diary
 d.start(false,folder)
 d.chapter=1
 d.target=1
 d.coffees=2
 d.persist()
 var path=folder+"voyage.json"
 var old=JSON.parse_string(FileAccess.get_file_as_string(path))
 old.erase("bag")
 old.erase("catches")
 var file=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(old))
 file.close()
 check(d.read(path) and d.bag.is_empty() and d.book.entries.is_empty() and d.chapter==1,"v1 without bag")
 n.target=d.target
 check_water()
 tap(KEY_G)
 tap(KEY_X)
 tap(KEY_Z)
 mouse(true)
 step(34)
 check(f.phase==f.AIM and f.bait==1 and f.rod_type==1 and f.range_m>31.,"tackle and long cast")
 tap(KEY_Z)
 tap(KEY_X)
 check(f.bait==0 and f.rod_type==0 and f.range_m<26.,"light rod")
 mouse(true,MOUSE_BUTTON_RIGHT)
 mouse(false)
 check(not f.phase and not g.player_lock,"put rod away")
 tap(KEY_G)
 var original=f.landing
 move(Vector2(300,28))
 mouse(true)
 step(28)
 var target=f.landing
 mouse(false)
 step(5)
 check(target.distance_to(original)>8. and f.phase==f.FLIGHT and f.rig.bobber.position.y>g.surface_y(target),"aim and throw")
 check(until(f.WAITING,30) and f.landing==target,"preview matches cast")
 tap(KEY_G)
 check(f.phase==f.WAITING and d.bag.is_empty(),"early tug")
 check(until(f.BITE,101) and f.window>=4.9,"generous first bite")
 check(until(f.WAITING,141) and f.missed==1,"second chance")
 check(until(f.IDLE,230) and d.bag.is_empty(),"timeout")
 for code in [KEY_ESCAPE,KEY_B,KEY_TAB,KEY_Q,KEY_J,KEY_H,KEY_R,KEY_N]:
  tap(KEY_G)
  tap(code)
  check(not f.phase and not f.rig.visible and d.bag.is_empty(),"interrupt %d"%code)
  if v.panel or v.camera_mode:tap(KEY_ESCAPE)
  step(10)
  check(not g.player_lock and not v.panel,"unlock")
 hook()
 mouse(true)
 v.lose_focus()
 mouse(false)
 check(v.panel==v.PAUSE and not f.phase and d.bag.is_empty(),"focus loss in fight")
 tap(KEY_ESCAPE)
 hook()
 catch_fish()
 check(f.count(0)==1 and f.result.first,"silver first")
 var shutter=TestShutter.new()
 shutter.host=v
 f.v=shutter
 tap(KEY_Q)
 f.v=v
 check(shutter.called and d.film.size()==1 and d.film[0].text.contains(f.NAMES[0]) and d.film[0].text.contains("cm") and d.film[0].text.contains("kg") and not d.film[0].tower and d.chapter==1,"fish caption and story")
 tap(KEY_G)
 check(f.phase==f.AIM and f.rig.visible and not f.rig.hands[0].visible and d.book.entries.size()==1,"new cast from display")
 tap(KEY_ESCAPE)
 var reload=Diary.new()
 reload.start(false,folder)
 check(reload.bag==d.bag and reload.book.entries==d.book.entries and reload.coffees==2 and reload.chapter==1 and reload.film.size()==1 and reload.photo(reload.film[0].file)!=null,"reload fishing photo, catch and chapter")
 tap(KEY_N)
 step(3)
 await process_frame
 var guide=v.guide
 check(v.panel==v.GUIDE and not guide.model.unknown and guide.index==0,"discovered page")
 tap(KEY_D)
 check(guide.model.unknown and guide.index==1,"unknown silhouette")
 mouse(true,MOUSE_BUTTON_WHEEL_DOWN)
 check(guide.index==2,"wheel page")
 mouse(true,MOUSE_BUTTON_LEFT,guide.row_rect(0).get_center())
 mouse(false)
 mouse(true,MOUSE_BUTTON_LEFT,guide.photo_rect().get_center())
 move(Vector2(128,0))
 mouse(false)
 check(guide.index==0 and guide.angle>.5 and not guide.dragging,"click page, turn specimen")
 tap(KEY_B)
 check(guide.tank.render_target_update_mode==SubViewport.UPDATE_DISABLED and v.panel==v.BAG,"guide sleeps in inventory")
 tap(KEY_B)
 hook()
 catch_fish()
 tap(KEY_N)
 check(f.count(1)==1 and guide.index==1 and not guide.model.unknown and f.phase==f.IDLE,"guide from catch")
 tap(KEY_ESCAPE)
 tap(KEY_TAB)
 step(10)
 var chart=v.kit.chart
 check(chart.pick(chart.legend(2))==2,"Ono chart hit")
 check(chart.pick(chart.fishing_row(0).get_center())==3,"bay chart hit")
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
 catch_fish()
 tap(KEY_ESCAPE)
 check(f.count(4)==1,"amber reward")
 tap(KEY_TAB)
 step(10)
 check(chart.pick(chart.fishing_row(1).get_center())==4,"outer chart hit")
 tap(KEY_ESCAPE)
 n.point=Vector2(350,0)
 step(3)
 for i in 2:
  hook()
  catch_fish()
  tap(KEY_ESCAPE)
 check(f.count(2)==1 and f.count(3)==1,"offshore pool")
 n.point=n.GROUNDS[1]
 n.course=0.
 step(5)
 hook()
 catch_fish()
 tap(KEY_ESCAPE)
 check(f.count(5)==1 and f.collected()==6,"reef reward")
 tap(KEY_B)
 step(10)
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
 # Visit other water types directly. Navigation to Amber was tested above.
 for area in [[n.GROUNDS[1]-Vector2(150,0),[10,11]],[n.GROUNDS[1],[8]],[n.START,[6,7]],[Vector2(350,0),[9]]]:
  n.point=area[0]
  n.course=.0
  g.yaw=.0
  step(3)
  for trial in 25:
   if area[1].all(func(i):return f.count(i)>0):break
   hook(6)
   catch_fish()
   tap(KEY_ESCAPE)
 check(f.collected()==12,"complete collection")
 tap(KEY_N)
 for i in f.KEYS.size():
  guide.choose(i)
  step(3)
  await process_frame
  var page=d.book.page(i)
  check(not guide.model.unknown and page.all.size()==f.count(i) and not page.all.is_empty() and page.all[0].first,"entry "+str(i))
  if page.all.size()>1:
   tap(KEY_W)
   check(guide.history==1,"previous catch")
   tap(KEY_S)
   check(guide.history==0,"latest catch")
 tap(KEY_N)
 n.moor(0)
 g.site.refresh()
 g.pos=Vector2(.05,-5.)
 tap(KEY_G)
 check(not f.phase,"no fishing ashore")
 tap(KEY_R)
 tap(KEY_G)
 check(f.phase and f.clear,"avoid pier")
 tap(KEY_ESCAPE)
 d.land(0)
 d.bag["old_item"]=7
 v.save()
 hook()
 catch_fish()
 tap(KEY_ESCAPE)
 var latest=Diary.new()
 latest.start(false,folder)
 check(latest.bag==d.bag and latest.bag.old_item==7 and latest.place==0 and latest.book.entries==d.book.entries,"retain berth, items and all fish")
 var previous=d.book.entries.size()
 hook()
 key(KEY_G,true)
 check(until(f.LIFT,650),"keyboard haul")
 key(KEY_G,false)
 tap(KEY_ESCAPE)
 check(f.phase==f.IDLE and d.book.entries.size()==previous,"cancel during lift")
 hook()
 key(KEY_G,true)
 check(until(f.LIFT,650),"hold to reel")
 key(KEY_G,false)
 d.ok=false
 check(until(f.IDLE,40) and not g.player_lock and v.moment.contains("无法保存"),"report persistence failure")
 check(d.bag==latest.bag and d.book.entries==latest.book.entries and f.result.is_empty(),"rollback unsaved catch")
 for i in f.KEYS.size():
  check(d.book.page(i)==latest.book.page(i),"unchanged records after disk failure "+str(i))
 print("FISHING ",checks," checks, ",errors.size()," issues ",errors)
 g.reflection.detach()
 g.queue_free()
 await process_frame
 quit(errors.size())
