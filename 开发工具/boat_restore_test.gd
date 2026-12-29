extends SceneTree
# godot --headless --fixed-fps 30 --script 开发工具/boat_restore_test.gd -- sandbox
# Exercise sea.tscn's real startup from a v1 berth. Redirect only the journal
# directory so no test can open or update a player's white_sail folder.
const Diary=preload("res://diary.gd")
const Sea=preload("res://sea.tscn")
class TestJournal extends Diary:
 var scratch:String
 func start(dry=false,_folder=BASE):
  if not dry or not scratch.begins_with("user://ocean_restore_"):
   ok=false
   read_only=true
   return
  super.start(false,scratch)

var failures:Array[String]=[]
var checks:=0
var g
var place:int

func _initialize():
 if OS.get_cmdline_user_args()!=PackedStringArray(["sandbox"]):
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,label:String):
 checks+=1
 if not ok:failures.append("%d %s"%[place,label])

func tap(code):
 var event:=InputEventKey.new()
 event.physical_keycode=code
 for pressed in [true,false]:
  event.pressed=pressed
  g._unhandled_input(event)

func step(count:int):
 for j in count:g._process(1./30.)

func write_fixture(path:String,pilot:bool,target:int)->bool:
 if DirAccess.dir_exists_absolute(path) or DirAccess.make_dir_recursive_absolute(path)!=OK:return false
 # v1 stores the last safe harbour, never the current offshore coordinates.
 # Older v1 saves can omit the ship, measured catches and family fields.
 var data={"v":1,"chapter":1,"place":place,"target":target,"visited":3,"visits":8,
  "meal":5,"coffee":3,"choice":0,"serial":0,"film":[],"gift":"","sunset":true,
  "bag":{"fish_silver":7,"old_item":3}}
 if pilot:data.tern=true
 var file:=FileAccess.open(path+"voyage.json"+(".prev" if pilot else ""),FileAccess.WRITE)
 if not file or not file.store_string(JSON.stringify(data)):return false
 file.close()
 if pilot:
  file=FileAccess.open(path+"voyage.json",FileAccess.WRITE)
  if not file or not file.store_string("{"):return false
  file.close()
 return true

func verify(pilot:bool):
 var target:=1 if place!=1 else 2
 var path:="user://ocean_restore_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
 if not write_fixture(path,pilot,target):
  check(false,"isolated save")
  return
 g=Sea.instantiate()
 var diary:=TestJournal.new()
 diary.scratch=path
 g.diary=diary
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 var n=g.nav
 var v=g.voyage
 step(12)
 check(diary.base==path and diary.ok and diary.initialized and diary.recovered==pilot,"v1 or previous generation")
 check(n.tern==pilot and n.moored==place and n.target==target and (g.motion.hull==g.motion.tern)==pilot,"berth and hull")
 check(g.anchored() and g.walkable(g.pos) and n.point==(Vector2.ZERO if place<0 else n.BERTH[place]),"safe player and hull")
 check(not n.steering and not n.cruise and n.route.is_empty() and g.motion.drift==Vector2.ZERO and not g.wake.count,"no residual motion")
 check(g.evening and diary.chapter==1 and diary.bag.get("fish_silver")==7 and diary.book.entries.is_empty(),"lighting and legacy counts")
 if place>=0:
  g.pos=Vector2(.13,-4.45)
  step(3)
  check(g.walkable(g.pos),"pier access")
  tap(KEY_R)
  step(3)
  check(g.walkable(g.pos) and (g.pos.y< -3.96 if pilot else g.pos.y>0.),"R returns to vessel or its pier")
 if pilot:
  var dir:Vector3=g.camera.global_position.direction_to(g.site.tern.hull.to_global(Vector3(0.,1.3,2.13)))
  g.yaw=atan2(-dir.x,-dir.z)-n.course
  g.pitch=asin(dir.y)
  step(6)
 tap(KEY_E)
 for j in 90:
  if not g.changing_seat:break
  await process_frame
 check(not g.changing_seat and n.steering and not g.anchored(),"departure from loaded berth")
 tap(KEY_7)
 step(70)
 check(n.cruise and n.target==6 and not n.route.is_empty(),"temporary offshore voyage")
 tap(KEY_ESCAPE)
 var at:Vector2=n.point
 var time:float=g.clock
 step(13)
 check(v.panel==v.PAUSE and n.point==at and g.clock==time and n.cruise,"pause in transit")
 check(v.save(),"save offshore")
 var loaded:=Diary.new()
 loaded.start(false,path)
 check(loaded.ok and loaded.initialized and not loaded.recovered and loaded.place==place and loaded.tern==pilot and loaded.target==target,"last safe berth survives")
 check(loaded.bag==diary.bag and loaded.bag.get("old_item")==3 and loaded.sunset and loaded.meals==5 and loaded.coffees==3,"inventory and story survive")
 if pilot:check(FileAccess.get_file_as_string(path+"voyage.json.broken")=="{","preserve damaged generation")
 v.close_game()
 g.reflection.detach()
 g.queue_free()
 await process_frame

func run():
 for p in [-1,1,2]:
  place=p
  await verify(p==2)
 print("BOAT RESTORE ",checks," checks, ",failures.size()," failures ",failures)
 quit(0 if failures.is_empty() else 1)
