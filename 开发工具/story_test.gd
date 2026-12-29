extends SceneTree
# Integration test for the playable sea route, gestures, Photo Mode and save files.
var g
var n
var v
var d
var out
var problems=[]
var passed=0
var testing_dir="user://playtest_"+str(Time.get_ticks_usec())+"/"
func _initialize():call_deferred("start")
func frames(k):
 for j in k:await process_frame
func check(truth,label):
 if not truth:
  problems.append(label)
  print("ISSUE ",label," at ",g.pos," mode ",v.panel," action ",v.action," moored ",n.moored," actor ",g.site.people.last_status)
 else:passed+=1
func step(num=1):
 for j in num:g._process(.05)
func tap(k):
 var input=InputEventKey.new()
 input.physical_keycode=k
 input.pressed=true
 g._unhandled_input(input)
func click(pt):
 var input=InputEventMouseButton.new()
 input.button_index=MOUSE_BUTTON_LEFT
 input.position=pt
 input.pressed=true
 g._unhandled_input(input)
func settle():
 var count=0
 while g.changing_seat and count<80:
  await process_frame
  count+=1
 check(count<80,"fade completed")
 step(4)
func snap(k,delay=5):
 await frames(delay)
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 img.resize(1112,626,Image.INTERPOLATE_LANCZOS)
 img.save_png(out.path_join("qa_"+k+".png"))
func take_story_photo(space):
 if DisplayServer.get_name()!="headless":
  if space:tap(KEY_SPACE)
  else:click(Vector2(800,450))
  return
 # Headless has no camera pixels. Keep composition, image storage and story gates.
 check(v.camera_mode and not v.taking,"camera ready")
 v.compose()
 var img=Image.create(160,90,false,Image.FORMAT_RGB8)
 img.fill(Color("8caaba") if v.portrait else Color("c29664"))
 v.develop(img,"西娜和马努" if v.portrait else "KORO",g.evening,v.lens_ready,g.pod.visible_subject(v),v.portrait)
func aim(pt):
 var dir=(pt-g.camera.global_position).normalized()
 g.pitch=asin(dir.y)
 g.yaw=atan2(-dir.x,-dir.z)-n.course
 step(5)
func go(p):
 check(n.walkable(p),"walkable "+str(p))
 g.pos=p
 g.vel=Vector2.ZERO
 step(3)
func person(j):
 aim(g.site.people.things[j].Head.global_position-Vector3.UP*.091)
func finish_chat():
 var count=0
 while v.in_talk and count<8:
  step(2)
  tap(KEY_E)
  count+=1
 await settle()
func sail(k):
 if n.moored>=0:
  tap(KEY_R)
  step(5)
  check(v.action=="drive","drive on raft")
 tap(KEY_E)
 await settle()
 check(n.steering,"took helm")
 check(n.target==k,"destination "+str(k))
 if k==0 and d.chapter==0:
  step(33)
  await snap("helm",8)
 tap(KEY_SPACE)
 check(n.cruise,"autopilot run "+str(k))
 var i=0
 while n.cruise and i<1200 and not g.changing_seat:
  step()
  i+=1
 print("Transit ",k," in ",i/20.,"s")
 await settle()
 check(n.moored==k and not n.steering and g.site.bridge.visible,"moor "+str(k))
 if n.moored!=k:
  n.moor(k)
  n.target=k
  g.site.refresh()
  step(6)
func start():
 if not OS.get_cmdline_user_args().has("sandbox"):
  print("Please add -- sandbox")
  quit(2)
  return
 out=OS.get_cmdline_user_args()[-1]
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.stable=true
 n=g.nav
 v=g.voyage
 d=g.diary
 d.start(false,testing_dir)
 g.quiet=false
 step(12)
 check(d.ok and not d.read_only and d.chapter==0,"fresh sandbox journal")
 check(v.action=="drive" and v.visible_hint,"first action")
 tap(KEY_TAB)
 step(9)
 await snap("chart")
 for j in 3:
  var chart=v.kit.chart
  var q=chart.plot(n.BERTH[j])
  for pt in [q,q-Vector2(0,82),chart.legend(j)]:
   var cursor=v.kit.position_of(pt/chart.SHEET)
   check(v.kit.hover(cursor)==j,"chart hit "+str(j)+" "+str(pt))
 click(v.kit.position_of(v.kit.chart.legend(0)/v.kit.chart.SHEET))
 step(8)
 check(v.panel==0 and n.target==0,"chart mouse mark")
 tap(KEY_J)
 step(8)
 check(v.panel==5 and v.kit.style==2,"empty prints")
 tap(KEY_E)
 step(8)
 check(v.camera_mode,"empty to finder")
 tap(KEY_Q)
 step(4)
 await sail(0)
 check(not v.visible_hint,"no dock banner")
 await snap("deck")
 for j in range(132):
  var pt=Vector2(.045,.296-.038*j)
  if not n.walkable(pt):check(false,"gangway blocked");break
  g.pos=pt
  step(1)
 step(5)
 print("Straight ahead ",g.pos," ",v.action)
 check(not v.visible_hint,"walkway remains clear")
 go(Vector2(-2.01,-8.768))
 person(0)
 check(v.action=="sina","look at Sina")
 tap(KEY_E)
 step(11)
 check(v.in_talk and d.chapter==1 and n.target==1 and v.cue_number==1,"first voice")
 await snap("sina")
 await finish_chat()
 check(not v.in_talk,"skip dialogue")
 tap(KEY_E)
 step(5)
 v.look_hold=false
 g.yaw=PI
 step(7)
 check(not v.in_talk,"turn away")
 var port=g.site.piers[0].position
 go(Vector2(4.44,-7.506))
 aim(port+Vector3(4.619,.501,-8.497))
 check(v.action=="table","apron bench")
 tap(KEY_E)
 await settle()
 check(g.sitting and v.pose==3,"sit at bench")
 await snap("bench")
 tap(KEY_SPACE)
 await settle()
 check(not g.sitting,"stand from bench")
 g.yaw=0.
 g.pitch=-.174
 for j in range(411):
  var pt=Vector2(.628,-4.42-j*.05)
  if not n.walkable(pt):check(false,"island access "+str(pt));break
  g.pos=pt
  step(1)
 check(g.pos.y< -24.,"able to reach village")
 check(n.dock_height(g.pos)>.25,"ramp height")
 check(not n.walkable(Vector2(3.1,-19.5)) and not n.walkable(Vector2(-1.4,-12.1)),"side boundaries")
 await snap("landing")
 for j in range(470):
  var pt=Vector2(.048,-24.94+j*.0515)
  if not n.walkable(pt):check(false,"walk back "+str(pt));break
  g.pos=pt
  step(1)
 check(g.pos.y> -1.,"return on foot")
 await sail(1)
 go(Vector2(.0,1.241))
 if not g.evening:tap(KEY_T)
 tap(KEY_Q)
 aim(g.site.light_house-Vector3.UP*3.79)
 check(v.lens_ready,"framing at station")
 await snap("photo",12)
 take_story_photo(false)
 await frames(4)
 step(6)
 check(d.film.size()==1 and d.gift!="" and d.chapter==2 and FileAccess.file_exists(d.base+d.gift),"photo saved")
 check(g.site.boardprints[0].albedo_texture==d.photo(d.film[0].file) and g.site.boardprints[1].albedo_texture==g.site.boardstock[1],"first print in shaping room")
 tap(KEY_Q)
 step(8)
 go(Vector2(-.76,-4.417))
 person(1)
 check(v.action=="keeper","give photo action")
 tap(KEY_E)
 step(19)
 check(v.in_talk and v.listener==1 and v.kit.style==3 and v.kit.root.visible,"photo in hand")
 await snap("giving")
 await finish_chat()
 check(d.chapter==3 and g.site.running_tug and n.target==0,"keeper goes home")
 step(56)
 await snap("tug")
 await sail(0)
 go(Vector2(-2.021,-9.048))
 person(0)
 tap(KEY_E)
 step(18)
 await finish_chat()
 check(d.chapter==4 and g.site.print_image.visible and g.site.people.last_status==2,"reunion and print")
 await snap("reunion")
 go(Vector2(1.401,-7.583))
 aim(port+Vector3(2.224,1.362,-7.357))
 check(v.action=="invite","outside bell")
 await snap("bell")
 tap(KEY_E)
 step(24)
 check(g.site.bell_time<1.6 and v.in_talk,"calling by bell")
 await finish_chat()
 check(d.actor_notes==1 and n.target==2,"head for cove")
 await sail(2)
 check(d.actor_notes==2 and g.site.people.last_status==3,"family is here")
 go(Vector2(.158,-4.682))
 tap(KEY_Q)
 aim(g.site.piers[2].position+Vector3(1.309,1.236,-8.42))
 step(14)
 check(v.portrait,"together in view")
 await snap("portrait",9)
 take_story_photo(true)
 await frames(4)
 step(8)
 check(d.film.size()==2 and d.family!="" and g.site.family_print.visible,"family keepsake")
 tap(KEY_Q)
 tap(KEY_J)
 step(9)
 check(v.panel==5 and v.photo_index==0,"album")
 tap(KEY_D)
 step(9)
 check(v.photo_index==1,"flip")
 tap(KEY_ESCAPE)
 step(9)
 go(Vector2(.162,-5.733))
 aim(g.site.piers[2].position+Vector3(.16,.684,-7.314))
 check(v.action=="lounge","chaise")
 tap(KEY_E)
 await settle()
 check(g.sitting,"sit at point")
 tap(KEY_SPACE)
 await settle()
 check(not g.sitting,"stand again")
 tap(KEY_R)
 step(7)
 aim(g.site.family_print.global_position)
 await snap("keepsake")
 check(v.action=="family","photo in raft")
 v.save()
 var reload=load("res://diary.gd").new()
 reload.start(false,testing_dir)
 check(reload.ok and not reload.recovered and reload.chapter==4 and reload.place==2 and reload.serial==2 and reload.meals==0 and reload.film.size()==2 and reload.coffees==0 and reload.gift==d.gift and reload.family==d.family and reload.photo(d.family)!=null and reload.photo(d.gift)!=null,"restore")
 check(g.site.boardprints[0].albedo_texture==d.photo(d.film[0].file) and g.site.boardprints[1].albedo_texture==d.photo(d.film[1].file),"pair of prints in shaping room")
 print("RESULT ",passed," passed ",problems.size()," failed: ",problems)
 g.leave_scene(problems.size())
