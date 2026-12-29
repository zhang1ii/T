extends "res://开发工具/fishing_test.gd"
# godot --resolution 1600x900 --script 开发工具/fishing_views_test.gd -- sandbox /absolute/output
# Add --headless and a trailing "rehearse" to exercise the actions without photographs.
const SIZE:=Vector2i(1600,900)
var output:String
var rehearse:=false
var frames:=0
var samples:={}

func shot(label:String):
 var name:=label+("_dusk" if g.evening else "_day")
 check(g.anchored() and not n.steering,name+" anchored")
 var info:={"clock":g.clock,"sunset":g.evening,"rod_phase":f.phase,"point":[f.point.x,f.point.y]}
 if f.phase in [f.WAITING,f.BITE]:
  var surface:float=g.surface_y(f.point)
  var diff:float=f.rig.bobber.position.y-surface
  var px:Vector2=g.camera.unproject_position(f.rig.bobber.global_position)
  info.surface=surface
  info.bobber_above_surface=diff
  info.bobber_pixel=[roundi(px.x),roundi(px.y)]
  check(in_view(f.rig.bobber) and in_view(f.rig.shaft[7]),name+" line of sight")
  check(absf(diff-.043)<.002 if f.phase==f.WAITING else diff<-.08,name+" float contact")
  if f.phase==f.WAITING:
   var normal:Vector3=g.ocean.state_at(f.point,g.clock).normal
   check(f.rig.bobber.global_basis.y.is_equal_approx(Vector3.UP.lerp(normal,.7).normalized()),name+" tip follows local normal")
 if f.phase==f.SHOW:
  info.species=f.result.name
  info.mm=f.result.mm
  info.grams=f.result.grams
  check(f.rig.hands[1].visible==(f.result.mm>340),name+" hand support")
 samples[name]=info
 print("FISH VIEW ",name," ",JSON.stringify(info))
 if rehearse:return
 v.hud.visible=false
 for j in 18:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(name+".png"))!=OK:
  check(false,name+" screenshot")
  return
 frames+=1

func harvest(large:bool):
 var name:="amber" if large else "silver"
 n.point=n.GROUNDS[0] if large else n.START
 n.find_nearby()
 v.reset_position()
 g.set_sun(large)
 g.site.lights()
 g.site.refresh()
 step(24)
 var origin:Vector2=n.point
 key(KEY_G,true)
 step(7)
 check(f.phase==f.AIM and f.clear,name+" aim")
 if f.phase!=f.AIM or not f.clear:return
 await shot(name+"_aim")
 key(KEY_G,false)
 step(10)
 check(f.phase==f.FLIGHT and in_view(f.rig.bobber),name+" airborne")
 await shot(name+"_cast")
 check(until(f.WAITING,28),name+" splash")
 if f.phase!=f.WAITING:return
 step(6)
 await shot(name+"_float")
 check(until(f.BITE,108),name+" bite")
 step(3)
 await shot(name+"_bite")
 if f.phase!=f.BITE:return
 catch_fish()
 if f.phase!=f.SHOW:return
 check(f.species==(4 if large else 0) and n.point==origin,name+" guided catch at anchor")
 print("FISH CAUGHT ",f.result.name," ",f.Book.size_text(f.result))
 var pose:Transform3D=g.camera.global_transform
 var at:float=g.clock
 for golden in [false,true]:
  g.set_sun(golden)
  g.site.lights()
  g._process(.0)
  check(pose.is_equal_approx(g.camera.global_transform) and g.clock==at,name+" matching lens")
  await shot(name+"_held")
 if not rehearse:
  var photos:int=d.film.size()
  tap(KEY_Q)
  for j in 6:
   await RenderingServer.frame_post_draw
   if not v.taking:break
  check(not v.taking and d.film.size()==photos+1,name+" album capture")
  if d.film.size()==photos+1:
   var entry:Dictionary=d.film[0]
   var photo:Texture2D=d.photo(entry.file)
   check(entry.gold and entry.text.contains(f.result.name) and photo!=null and photo.get_size()==Vector2(SIZE),name+" fish photo")
 tap(KEY_ESCAPE)
 step(10)
 check(f.phase==f.IDLE and not g.player_lock,name+" stow")

func start():
 var args:=OS.get_cmdline_user_args()
 rehearse=DisplayServer.get_name()=="headless"
 if args.size()!=(3 if rehearse else 2) or args[0]!="sandbox" or not args[1].is_absolute_path() or (rehearse and args[-1]!="rehearse"):
  push_error("Expected -- sandbox /absolute/output and optional headless rehearsal")
  quit(2)
  return
 output=args[1]
 if not rehearse and (DirAccess.make_dir_recursive_absolute(output)!=OK or RenderingServer.get_current_rendering_method()!="forward_plus"):
  quit(2)
  return
 # Headless windows default to a square, even with --resolution.
 if rehearse:root.size=SIZE
 seed(91277)
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 n=g.nav
 v=g.voyage
 d=g.diary
 f=v.fishing
 f.rng.seed=156
 f.school.rng.seed=824
 if not rehearse:
  for j in 20:await RenderingServer.frame_post_draw
 if not d.read_only or root.size!=SIZE or root.get_visible_rect().size!=Vector2(SIZE):
  push_error("Expected sandbox save and 1600x900")
  await g.leave_scene(2)
  return
 await harvest(false)
 await harvest(true)
 check(d.book.entries.size()==2 and d.read_only,"two sandbox catches")
 if not rehearse:
  var report:=FileAccess.open(output.path_join("fishing_views.json"),FileAccess.WRITE)
  if report:
   report.store_string(JSON.stringify(samples,"  "))
   report.close()
  check(report!=null and frames==12 and d.film.size()==2,"12 scenes and two album photos")
 print("FISHING VIEWS ",checks," checks, ",frames," PNGs, ",d.film.size()," photos, ",errors.size()," issues ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)
