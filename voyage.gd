extends Node
# Interaction is bound to the object in view. No modal dialogue or quest log.
const HUD=preload("res://logbook.gd")
const MAP=1
const PAUSE=2
const HELP=4
const ALBUM=5
const BAG=6
const GUIDE=7
var guide=preload("res://fish_guide.gd").new()
var fishing=preload("res://fishing.gd").new()
const DRIVER=preload("res://assets/propeller.wav")
const CAFE=preload("res://assets/kettle.wav")
const PHOTO=preload("res://assets/shutter.wav")
const BERTH=preload("res://assets/alongside.wav")
const PAPER=[preload("res://assets/page0.wav"),preload("res://assets/page1.wav"),preload("res://assets/page2.wav")]
const XIA=[preload("res://assets/xia0.wav"),preload("res://assets/xia1.wav"),preload("res://assets/xia2.wav"),preload("res://assets/xia3.wav"),preload("res://assets/xia4.wav")]
const LAO=[preload("res://assets/lao0.wav"),preload("res://assets/lao1.wav"),preload("res://assets/lao2.wav")]
var g
var nav
var diary
var site
var hud
var kit=preload("res://field_kit.gd").new()
var panel=0
var camera_mode=false
var taking=false
var flash=0.
var lens=54.
var lens_ready=false
var center_visible=false
var portrait=false
var prev_lens=false
var moment=""
var remain=0.
var hint=""
var action=""
var anchor=Vector3.ZERO
var visible_hint=false
var mark_score=0.
var action_time=0.
var speaker=""
var speech=""
var lines=[]
var elapsed=0.
var reading=.0
var spoken=.0
var in_talk=false
var callback=""
var listener=-1
var muted_line=false
var talk_focus=0.
var look_hold=true
var actor_origin=Vector3.ZERO
var photo_index=0
var previous=Vector2(.065,1.445)
var pose=0
var attraction=0.
var motor=AudioStreamPlayer3D.new()
var cafe=AudioStreamPlayer3D.new()
var effect=AudioStreamPlayer.new()
var bark=AudioStreamPlayer3D.new()
var paper=AudioStreamPlayer.new()
var rev=0.
var moving=0.
var gate=0.
var first=0.
var left=0.
var cursor=Vector2(-30,-30)
var nameplate=""
var dormant=.0
var blackout=.0
var memo=false
var courier=false
var paused_input=false
var selected_print=""
var corner_meter=0.
var declick=0.
var pause_over=0
var hidden=false
var cue_number=-1
var focus_obj=false
var film_hold=.0
var pending_action=""
var audio_cd=.0
var transition_mode=""
func setup(game):
 g=game
 nav=g.nav
 diary=g.diary
 site=g.site
 add_child(guide)
 guide.v=self
 add_child(fishing)
 fishing.setup(self)
 var layer=CanvasLayer.new()
 g.add_child(layer)
 hud=HUD.new()
 hud.v=self
 hud.font=g.font
 layer.add_child(hud)
 hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
 g.dimmer=ColorRect.new()
 layer.add_child(g.dimmer)
 g.dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 g.dimmer.color=Color("07141b")
 g.dimmer.modulate.a=0.
 g.dimmer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 g.camera.add_child(kit)
 kit.setup(self)
 g.add_child(motor)
 motor.position=Vector3(0,.01,2.77)
 motor.stream=loop(DRIVER)
 motor.unit_size=3.
 motor.volume_db=-65.
 motor.max_distance=42.
 site.piers[0].add_child(cafe)
 cafe.position=Vector3(-2.01,1.23,-12.343)
 cafe.stream=loop(CAFE)
 cafe.volume_db=-16.
 cafe.unit_size=2.15
 cafe.max_distance=19.
 add_child(effect)
 add_child(paper)
 g.add_child(bark)
 bark.unit_size=3.6
 bark.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
 bark.max_distance=14.5
 if not g.quiet:
  motor.play()
  cafe.play()
 first=8.4 if not diary.initialized else 3.2
 nav.family=diary.actor_notes in [2,3]
 if not diary.ok:say("本次无法保存进度",6.)
 elif diary.recovered:say("已恢复上次记录",3.1)
func loop(sound):
 var s=sound.duplicate()
 s.loop_mode=AudioStreamWAV.LOOP_FORWARD
 s.loop_begin=0
 s.loop_end=roundi(s.get_length()*s.mix_rate)
 return s
func sound(s,level=-10.):
 if g.quiet or g.muted:return
 effect.stream=s
 effect.volume_db=level
 effect.play()
func rustle(i):
 if g.muted or g.quiet:return
 paper.stream=PAPER[i]
 paper.volume_db=-17.1
 paper.pitch_scale=randf_range(.932,1.051)
 paper.play()
func react(who,which,where):
 if g.quiet or g.muted or which<0 or audio_cd>0. or bark.playing:return
 var pack=LAO if who==1 else XIA
 bark.stream=pack[which%pack.size()]
 bark.position=where
 bark.volume_db=(-20.1 if which==0 else -15.62) if who==1 else -16.3
 bark.pitch_scale=randf_range(.968,1.039)
 bark.play()
 cue_number=which
 audio_cd=.69
func quiet(on):
 g.muted=on
 g.surf.sound_state()
 g.game_audio.stream_paused=on
 g.birds.sound.stream_paused=on
 motor.stream_paused=on
 cafe.stream_paused=on
 if on:
  effect.stop()
  paper.stop()
  bark.stop()
  site.chime.stop()
  g.planks.stop()
  g.pod.hush()
  fishing.rig.hush()
 g.soundscape.sync()
func save():
 if not diary.journal(nav,g.evening):
  say("本次无法保存进度",5.)
  return false
 return true
func close_game():
 fishing.cancel()
 if diary.ok:save()
 for player in [motor,cafe,effect,paper,bark,site.chime]:
  player.stop()
  player.stream=null
 hud.visible=false
func say(text,seconds=2.6):
 moment=text
 remain=seconds
func control_mouse():
 if g.sandbox:return
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if panel in [MAP,PAUSE,HELP,GUIDE] else Input.MOUSE_MODE_CAPTURED
func lose_focus():
 if not taking and panel==0:show(PAUSE)
func show(k):
 if panel==GUIDE:guide.close()
 if k==GUIDE:
  guide.open(fishing.species if fishing.phase==fishing.SHOW else guide.index)
 fishing.cancel()
 if k and g.surf.active:g.surf.cancel_input()
 if k and in_talk:leave_talk(false)
 if k in [BAG,GUIDE] or panel in [BAG,GUIDE]:rustle(1)
 if k==MAP:
  kit.pull(1)
  rustle(0)
 elif k==ALBUM:
  photo_index=clampi(photo_index,0,maxi(0,diary.film.size()-1))
  album_sheet(0)
  rustle(1)
 else:
  if panel in [MAP,ALBUM]:rustle(2)
  kit.pull(0)
 panel=k
 g.zoom=false
 g.player_lock=panel>0
 g.vel=Vector2.ZERO
 if panel!=0:camera_mode=false
 cursor=Vector2(-30,-30)
 pause_over=0
 first=0.
 control_mouse()
 g.soundscape.sync()
func frozen():
 return panel!=0 or g.changing_seat
func eye_height():
 return [1.24,1.24,1.185,1.198,1.216][pose]
func reset_position():
 if nav.steering:nav.stop(g.surf.sea.nearby(nav.point)!=null)
 pose=0
 g.sitting=false
 camera_mode=false
 g.zoom=false
 g.low=false
 g.vel=Vector2.ZERO
 g.pos=Vector2(.065,1.445)
 g.yaw=0.
 g.pitch=-.141
 g.eye=1.57
 if nav.tern:
  if nav.moored>=0:g.pos=Vector2(0,-4.32)
  else:stern_position()
func stern_position():
 g.pos=Vector2(-.23,1.43)
 g.pitch=-.16
 g.yaw=-PI*.5
func helm_view():
 g.yaw=0.
 g.pitch=-.31
func drive(dt):
 if not nav.steering or dt<=0 or panel or camera_mode or g.changing_seat:return
 var rudder=0.
 var gas=0.
 if not g.sandbox:
  gas=float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
  rudder=float(Input.is_physical_key_pressed(KEY_A))-float(Input.is_physical_key_pressed(KEY_D))
  var keys=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
  gas=clampf(gas-keys.y,-1.,1.)
  rudder=clampf(rudder-keys.x,-1.,1.)
 nav.tick(dt,gas,rudder,Input.is_physical_key_pressed(KEY_SHIFT))
 if nav.approach:
  if nav.target>=3:transition("stop",nav.target)
  else:transition("dock",nav.target)
  return
 if gate<=0. and nav.ahead_blocked():
  say("前方水浅   ·   A / D 绕行，靠近码头按 E 靠泊",2.)
  gate=2.2
 if nav.boundary and gate<=0.:
  if nav.nearest<0:say("前方有礁石   ·   S 倒船，A / D 绕行",2.5)
  else:say("靠近码头   ·   E 靠泊，或倒船绕行",2.5)
  gate=3.
func tick(dt):
 fishing.tick(dt)
 if panel==GUIDE:guide.tick(dt)
 first-=dt
 left-=dt
 remain-=dt
 gate-=dt
 audio_cd-=dt
 attraction-=dt
 corner_meter-=dt
 declick-=dt
 elapsed+=dt
 flash=move_toward(flash,0.,dt*5.7)
 if nav.steering:moving=moving+dt if absf(nav.speed)<.07 and not nav.cruise else 20.
 else:moving=0.
 var mix_amount=clampf(absf(nav.speed)/8.4,0.,1.)
 rev=move_toward(rev,mix_amount,dt*1.83)
 var previous_action=action
 if not g.changing_seat:find_action()
 if action!=previous_action:action_time=.0
 action_time+=dt
 if in_talk and not panel and not g.changing_seat:conversation(dt)
 talk_focus=lerpf(talk_focus,1. if in_talk and look_hold and listener>=0 else 0.,1.-exp(-dt*5.45))
 if camera_mode:compose()
 kit.update(dt)
 if not g.leaving:hud.queue_redraw()
func choose_stop(i,depart=false):
 if i<0 or i>=nav.DESTINATIONS:return
 nav.target=i
 if nav.cruise:nav.cancel_cruise()
 show(0)
 save()
 corner_meter=5.
 if i>=3 and not depart:say("已标记 "+nav.sea_name(i)+"   ·   Tab 展开海图，按空格领航")
 if depart and nav.moored!=i and g.pos.y> -2.35:
  if nav.steering:
   if nav.autopilot():g.paused_motion=false
   else:say("航道受阻")
  else:transition("cruise")
func candidate(key,label,pt,distance,cosine,weight=0.):
 var ray=pt-g.camera.global_position
 var reach=ray.length()
 if reach>distance:return
 var dot=(-g.camera.global_basis.z).dot(ray.normalized())
 if dot<cosine:return
 var score=dot-.015*reach+weight
 if score<mark_score:return
 mark_score=score
 action=key
 hint=label
 anchor=pt
 visible_hint=true
func find_action():
 action=""
 hint=""
 mark_score=-100.
 visible_hint=false
 if g.surf.active or camera_mode or panel or in_talk or g.changing_seat or fishing.phase:return
 if g.sitting:
  action="stand"
  return
 if nav.steering:
  if nav.nearest>=0 and nav.cooldown<=.0:
   action="dock"
   hint="靠泊"
   anchor=nav.world(nav.BERTH[nav.nearest]+Vector2(0,-3.62),.8)
   visible_hint=not nav.cruise
  else:action="stop"
  return
 var p=g.pos
 if g.surf.spot:
  var board=g.surf.waiting_board.global_position
  candidate("surf","上板冲浪",board,8.6,.83)
  if action=="surf":return
 if nav.aboard_tern():
  action="dock" if nav.nearest>=0 and nav.cooldown<=0. else "drive"
  return
 if nav.tern:
  candidate("board","驾驶燕鸥号",site.tern.hull.to_global(Vector3(0,1.3,2.13)),4.5,.73)
 if p.y> -2.42:
  candidate("radio","收听",g.raft.to_global(Vector3(-1.29,.715,-1.052)),2.29,.927)
  candidate("lamp","熄灯" if g.lit else "点灯",g.lantern.global_position,2.09,.951)
  candidate("bench","坐下",g.raft.to_global(Vector3(.847,.502,2.041)),2.12,.876)
  if site.cup.visible:candidate("sip","喝咖啡",site.cup.global_position+Vector3.UP*.071,1.94,.917,.072)
  if site.family_print.visible:candidate("family","合照",site.family_print.global_position,3.129,.988,.013)
  var throttle=site.throttle.to_global(Vector3(0,.113,-.025))
  var car=g.raft.to_global(Vector3(-.581,.975,1.302))
  if not action:
   candidate("drive","掌舵" if nav.moored<0 else "解缆",car,2.418,.868)
   candidate("drive","掌舵" if nav.moored<0 else "解缆",throttle,2.24,.943)
  if not action and nav.moored<0 and nav.nearest>=0 and nav.cooldown<=.0:
   candidate("dock","靠泊",nav.world(nav.BERTH[nav.nearest]+Vector2(0,-4),.875),21.,.467)
  if not action and nav.moored<0 and first>0. and not g.camera.is_position_behind(throttle):
   candidate("drive","掌舵",g.raft.to_global(Vector3(-.431,1.169,.938)),2.11,.466)
  if not action and (p.y>.494 or nav.moored<0):
   action="drive"
   hint="掌舵" if nav.moored<0 else "解缆"
  return
 if nav.moored<0:return
 var o=site.piers[nav.moored].position
 match nav.moored:
  0:
   var room=nav.studio_local(p)
   if room.y> -2. and absf(room.x)<2.5:
    candidate("mark_surf","标记南湾长浪",site.studio_root.to_global(Vector3(-1.119,1.935,-1.911)),3.68,.88)
   var merchant=site.people.things[0]
   if merchant.Root.visible and site.people.last_status in [0,1,2]:
    candidate("sina","西娜",merchant.Head.global_position+Vector3(0,-.157,0),3.619,.81)
   if diary.chapter>=4 and site.print_image.visible:candidate("review","照片",site.print_image.global_position,2.092,.94,.037)
   if diary.chapter>=3 and site.people.last_status==2:candidate("guest","马努",site.people.things[1].Head.global_position-Vector3.UP*.155,3.54,.764)
   candidate("board","驾驶燕鸥号",site.tern.hull.to_global(Vector3(.72,1.68,.06)),4.65,.78)
   candidate("tern","关闭探照灯" if site.tern.spot.visible else "点亮探照灯",site.tern.spot.global_position,4.95,.987,.08)
   candidate("table","坐下",o+Vector3(4.619,.498,-8.497),2.112,.87)
   candidate("strand","坐下",o+Vector3(16.951,.862,-21.399),2.38,.861)
   if site.bell_time>.75:
    var at_home=diary.chapter==4 and diary.actor_notes not in [1,2,3] and site.people.last_status==2
    candidate("invite" if at_home else "ring","摇铃",site.bell.global_position-Vector3.UP*.243,2.34,.919,.037)
  1:
   if diary.chapter<3:
    var giver=diary.qualifying()>=0
    candidate("keeper","递相片" if giver else "马努",site.people.things[1].Head.global_position-Vector3.UP*.181,3.277,.706)
   candidate("switch","等日出" if g.evening else "等日落",o+Vector3(.367,1.411,-6.775),2.78,.892)
  2:
   candidate("lounge","坐下",o+Vector3(.16,.684,-7.314),2.871,.712)
   if site.people.last_status==3:
    for npc in site.people.things:candidate("pair","给他们看" if diary.actor_notes==3 else "招呼",npc.Head.global_position-Vector3.UP*.182,4.0,.786)
func facing(pt,threshold=.7):
 return (-g.camera.global_basis.z).dot((pt-g.camera.global_position).normalized())>threshold
func use():
 if g.changing_seat or panel:return
 if in_talk:
  next_line()
  return
 find_action()
 match action:
  "board":transition("board")
  "drive":transition("drive")
  "surf":g.surf.begin()
  "mark_surf":
   choose_stop(nav.FIRST_BREAK)
   say("已在海图标记南湾长浪   ·   回船后按 Tab 查看航线",4.)
  "stop":transition("stop")
  "dock":transition("dock",nav.nearest)
  "stand":transition("stand")
  "sina","keeper","guest","radio","pair":talk(action)
  "ring":site.ring_bell()
  "tern":site.tern.toggle()
  "invite":
   site.ring_bell()
   talk("invite")
  "table":transition("seat",3)
  "strand":transition("seat",4)
  "lounge":transition("seat",2)
  "bench":transition("seat",1)
  "sip":transition("sip")
  "lamp":g.set_lamp(not g.lit)
  "switch":sunset()
  "review","family":
   var find=diary.gift if action=="review" else diary.family
   for j in diary.film.size():
    if diary.film[j].file==find:photo_index=j
   show(ALBUM)

func transition(which,k=-1):
 if g.changing_seat or g.leaving:return
 if in_talk:leave_talk(false)
 show(0)
 transition_mode=which
 g.changing_seat=true
 g.zoom=false
 g.low=false
 first=0.
 remain=0.
 var duration=.173 if which not in ["return","reunion"] else .304
 var t=create_tween()
 t.tween_property(g.dimmer,"modulate:a",1.,duration).set_trans(Tween.TRANS_SINE)
 await t.finished
 if g.leaving:return
 g.vel=Vector2.ZERO
 match which:
  "surf_back":g.surf.leave()
  "drive","cruise","board":
   if which=="board":nav.tern=true
   var here=nav.moored
   if here==0 and diary.actor_notes==1:
    diary.actor_notes=2
    nav.family=true
    site.sail_to(2)
   elif here==2 and diary.actor_notes in [2,3]:
    diary.actor_notes=4 if diary.family!="" else 1
    nav.family=false
    site.sail_to(0)
   if nav.target==here:
    if diary.actor_notes in [1,2]:nav.target=2
    elif diary.chapter in [1,2]:nav.target=1
    else:nav.target=0 if here else 2
    if nav.target==here:nav.target=(here+1)%3
   nav.unmoor()
   if here>=0:
    var course=nav.plan()
    if course.size()>0:nav.course=nav.angle(course[0]-nav.point)
   g.paused_motion=false
   g.pos=Vector2(-.581,1.98)
   g.pitch=-.192
   g.yaw=0.
   g.eye=1.48
   g.sitting=false
   pose=0
   if nav.tern:
    helm_view()
    say("燕鸥号   ·   W / S 前进倒船   A / D 转向   Z 调整跟船距离   L 探照灯",4.6)
   if which=="cruise":nav.autopilot()
   save()
  "stop":
   camera_mode=false
   var reef=g.surf.sea.nearby(nav.point)
   nav.stop(k>=3 or reef!=null)
   var zone=nav.fishing_zone()
   if zone>=2:
    if nav.target==zone+1:nav.target=diary.target
    if k>=3:
     g.yaw=nav.angle(fishing.buoy_point(zone-2)-nav.point)-nav.course
     g.pitch=-.12
   var hold="已下锚   ·   X 起锚" if nav.anchored else "随浪漂流   ·   X 下锚"
   say(fishing.zone_name(fishing.zone_at(nav.point))+"   ·   "+hold+"   ·   G 拿竿    Tab 返航",4.8)
   g.pos=Vector2(.065,1.445)
   g.eye=1.57
   if nav.tern:stern_position()
   if reef:
    if nav.target>=nav.FIRST_BREAK:nav.target=diary.target
    g.surf.face_board(reef)
    say(reef.NAMES[reef.index]+"   ·   看向船边的长板，按 E 下水",4.4)
  "dock":
   if k>=0 and k<=2:
    nav.moor(k)
    sound(BERTH,-9.6)
    reset_position()
    g.pos=Vector2(0,-4.32) if nav.tern else Vector2(.045,.296)
    if nav.tern:say("已上岸   ·   回到栈桥尽头，面向燕鸥号按 E 出海")
    elif k==0:say("左侧栈桥看向燕鸥号按 E 换船，或回木筏掌舵",4.)
    g.pitch=-.109
    if k==0 and diary.chapter>=3:
     if diary.actor_notes in [2,3]:diary.actor_notes=4 if diary.family!="" else 1
     nav.family=false
     site.arrive()
    elif k==2 and diary.actor_notes in [2,3]:
     site.arrive(2)
     nav.family=true
     g.pod.invite(8.9)
    diary.land(k)
    save()
  "seat":
   previous=g.pos
   g.sitting=true
   pose=k
   if k==1:
    g.pos=Vector2(.869,1.814)
    g.yaw=.201
   elif k==2:
    g.pos=Vector2(.16,-7.516)
    g.yaw=-.062
    g.pod.invite(2.5)
   elif k==3:
    g.pos=Vector2(4.619,-8.305)
    g.yaw=-2.785
   elif k==4:
    g.pos=Vector2(16.951,-21.206)
    g.yaw=2.754
    g.pod.invite(4.8)
   g.pitch=-.069
   g.eye=eye_height()
  "stand":
   g.sitting=false
   pose=0
   g.pos=previous if g.walkable(previous) else Vector2(.065,1.445)
   g.eye=1.57
  "sip":
   diary.coffees=maxi(0,diary.coffees-1)
   site.cup.visible=diary.coffees>0
   save()
  "return":
   diary.chapter=3
   nav.target=0
   g.pos=Vector2(.019,-4.59)
   g.yaw=-1.406
   g.pitch=-.143
   site.tug_home()
   save()
  "reunion":
   diary.chapter=4
   diary.choice=1
   site.arrive()
   g.pos=Vector2(-1.707,-8.586)
   g.yaw=.18
   g.pitch=-.193
   save()
 site.refresh()
 t=create_tween()
 t.tween_property(g.dimmer,"modulate:a",0.,.367).set_trans(Tween.TRANS_SINE)
 await t.finished
 g.changing_seat=false
 transition_mode=""
 if which=="reunion":g.pod.invite(4.5)
func sunset():
 g.set_sun(not g.evening)
 site.lights()
 save()
func begin(who,sequence,after=""):
 if in_talk:return
 listener=who
 speaker=["西娜","马努",""][who if who>=0 else 2]
 actor_origin=site.people.things[who].Head.global_position if who>=0 else g.raft.to_global(Vector3(-1.29,.715,-1.052))
 look_hold=who>=0
 in_talk=true
 g.zoom=false
 lines=sequence.duplicate(true)
 callback=after
 next_line()
func next_line():
 if lines.is_empty():
  leave_talk(true)
  return
 var row=lines.pop_front()
 speech=row[0]
 if row.size()>2:
  listener=row[2]
  speaker="马努" if listener==1 else "西娜"
  actor_origin=site.people.things[listener].Head.global_position
 reading=clampf(.963+speech.length()*.138,2.12,5.1)
 spoken=0.
 react(listener,row[1],actor_origin)
func leave_talk(done):
 in_talk=false
 lines.clear()
 listener=-1
 speech=""
 speaker=""
 look_hold=false
 var command=callback
 callback=""
 if not done:return
 match command:
  "return":transition("return")
  "reunion":transition("reunion")
  "invite":
   nav.target=2
   diary.actor_notes=1
   diary.choice=2
   save()
  "pair":
   diary.actor_notes=3
   save()
func conversation(dt):
 var range_to=g.camera.global_position.distance_to(actor_origin)
 var calling=callback=="invite"
 if range_to>(6.67 if calling else 4.33) or (not calling and spoken>.38 and not facing(actor_origin,.29)):
  leave_talk(false)
  return
 if listener>=0 and look_hold:
  var target=actor_origin-Vector3.UP*minf(.268,range_to*.115)
  var dir=(target-g.camera.global_position).normalized()
  var alpha=1.-exp(-dt*5.87)
  g.yaw=lerp_angle(g.yaw,atan2(-dir.x,-dir.z)-nav.course,alpha)
  g.pitch=lerpf(g.pitch,asin(dir.y),alpha)
 spoken+=dt
 if spoken>=reading:next_line()
func talk(who):
 match who:
  "sina":
   match diary.chapter:
    0:
     var already=diary.qualifying()>=0
     diary.chapter=2 if already else 1
     if nav.target==0:nav.target=1
     save()
     if already:begin(0,[["咦，那是我爸守的灯塔。",1],["他在科罗岛，你可以给他看看。",0]])
     else:begin(0,[["看见东边那座灯塔了吗？",1],["今晚是我爸最后一次值班。",2],["守了三十年，他还没从船上看过它亮起来。",-1]])
    1:begin(0,[["我爸叫马努。你去科罗岛的话，替我问声好。",0]])
    2:begin(0,[["这光拍得真好。",2],["马努在塔底下，你给他看看。",-1]])
    3:begin(0,[["他把照片揣在胸口，一路怕弄湿了。",3],["给我吧。我把它挂在这里。",1]],"reunion")
    _:
     if diary.actor_notes==1:begin(0,[["我去拿帽子。奥诺浅滩见。",0]])
     elif diary.family!="":begin(0,[["我爸见谁都要给人看那张合影。",3]])
     else:begin(0,[["门口那只铃是我爸从旧船上拆下来的。",0],["你摇一下，他准以为该出海了。",3]])
  "keeper":
   var best=diary.qualifying()
   if best>=0:
    if diary.gift=="":diary.choose(best)
    if diary.chapter<2:diary.chapter=2
    save()
    kit.show_print(diary.gift,2.47)
    rustle(1)
    begin(1,[["这是……我那盏灯？",0],["从海上看，倒像我家窗户。",1],["我得把这个拿回去给西娜看看。",-1]],"return")
   elif diary.chapter==0:
    begin(1,[["我今儿就交班了。",1],["码头开杂货铺的西娜，是我女儿。",-1]])
    nav.target=0
    save()
   else:begin(1,[["黄昏，朝塔顶看。",1],["数到十，光又会从你身上扫过去。",-1]])
  "guest":
   if diary.chapter==3:begin(1,[["今天日落，我可不用赶回塔上了。",1],["这张照片就挂在店里吧。",2]],"reunion")
   else:begin(1,[["我那艘小艇，还装得下两个人。",2],["想去看海豚就摇铃，咱们去奥诺。",-1]])
  "invite":
   begin(1,[["收工喽！西娜，拿上你的帽子。",-1],["你先开船，咱们奥诺见！",2]],"invite")
   look_hold=false
   spoken=-.43
  "pair":
   if diary.family!="":
    kit.show_print(diary.family,2.1)
    rustle(1)
    begin(0,[["爸，你看，你笑了！",3],["哪有，是太阳晃眼。",2,1]],"pair")
   else:begin(0,[["就站这里吧，背后正好是海。",4],["西娜，靠过来一点。",1,1]])
  "radio":
   var line="这里是玛纳港。进港船只靠右，注意栈桥。"
   if diary.chapter in [1,2]:line="科罗灯塔呼叫玛纳港。灯在日落后开启。"
   elif diary.chapter>=3:line="奥诺浅滩有海豚出没，过往船只请慢行。"
   begin(-1,[[line,-1]])
func toggle_camera():
 if taking:return
 if in_talk:leave_talk(false)
 camera_mode=not camera_mode
 g.zoom=false
 first=0.
 remain=0.
 kit.pull(0)
 if camera_mode:
  lens=54.
  if nav.steering:
   nav.cancel_cruise()
   nav.speed=0.
   nav.turn=0.
  compose()
func in_frame(p,margin=.089):
 var cam=g.camera
 if cam.is_position_behind(p):return false
 var size=get_viewport().get_visible_rect().size
 var box=size
 box.x=minf(size.x,size.y*16./9.)
 box.y=minf(size.y,size.x*9./16.)
 var uv=(cam.unproject_position(p)-size*.5)/box
 return absf(uv.x)<.5-margin and absf(uv.y)<.5-margin
func compose():
 var focus=site.light_house
 var v=focus-g.camera.global_position
 var mid=focus-Vector3.UP*minf(4.44,v.length()*.282)
 var tower=in_frame(focus,.025) and in_frame(mid,.0) and v.length()<215.
 var clear=true
 if tower:
  var port=site.piers[0].position
  for bounds in [AABB(port+Vector3(-6.984,-.21,-15.86),Vector3(6.694,3.63,6.724)),AABB(port+Vector3(2.02,-.26,-15.557),Vector3(4.71,3.69,5.29)),AABB(port+Vector3(-26.,-.43,-49.),Vector3(46.,6.312,31.13))]:
   if bounds.intersects_segment(g.camera.global_position,focus)!=null:clear=false
 center_visible=tower and clear
 lens_ready=tower and clear and g.evening
 portrait=site.people.in_portrait(self)
func shoot():
 if taking or flash>.0 or not camera_mode:return
 compose()
 var tower=lens_ready
 var dolphin=g.pod.visible_subject(self)
 var pair=portrait
 var title_photo="KORO" if tower or center_visible else ("海豚" if dolphin else ("黄昏" if g.evening else "南太平洋"))
 if not tower and not center_visible and not dolphin and nav.moored>=0:title_photo=nav.NAMES[nav.moored]
 if pair:title_photo="西娜和马努"
 capture(title_photo,tower,dolphin,pair)
func capture(title_photo,tower,dolphin,pair):
 var gold=g.evening
 taking=true
 hud.visible=false
 kit.pull(0)
 kit.lift=0.
 kit.showing=0.
 kit.root.visible=false
 sound(PHOTO,-11.2)
 await RenderingServer.frame_post_draw
 if g.leaving:return
 var img=get_viewport().get_texture().get_image()
 develop(img,title_photo,gold,tower,dolphin,pair)
func develop(img,title_photo,gold,tower,dolphin,pair):
 var ok=diary.take(img,title_photo,gold,tower,dolphin,pair)
 if ok and tower and diary.chapter==2:diary.choose(0)
 if ok:ok=save()
 flash=1.
 taking=false
 hud.visible=true
 photo_index=0
 if not ok:
  say("相片未能保存",4.)
  return
 if pair:site.refresh()
 else:site.pin_prints()
 if g.surf.active:say("冲浪照片已放入相册",1.6)
 if fishing.phase==fishing.SHOW:say("鱼获照片已放入相册",1.8)
 film_hold=.59
func album_sheet(direction):
 var key="" if diary.film.is_empty() else diary.film[photo_index].file
 kit.pull(2,key,direction)
func album_step(step):
 if diary.film.is_empty() or kit.flipping>.573:return
 photo_index=posmod(photo_index+step,diary.film.size())
 album_sheet(step)
 rustle(1)
func use_print():
 if diary.film.is_empty():
  show(0)
  toggle_camera()
  return
 if not diary.choose(photo_index):
  show(0)
  return
 if diary.chapter==1:diary.chapter=2
 site.refresh()
 save()
 show(0)
 kit.show_print(diary.gift,1.6)
 if diary.chapter==2 and nav.moored==1 and g.pos.y< -3.09 and g.pos.distance_to(Vector2(-1.445,-5.721))<3.1:talk("keeper")

func input(event):
 if g.surf.active and event is InputEventKey and not event.pressed:
  g.surf.key(event.physical_keycode if event.physical_keycode else event.keycode,false)
  return
 if g.surf.active and not panel and (event is InputEventMouseMotion or event is InputEventMouseButton):
  g.surf.move_camera(event)
  return
 if taking:return
 if fishing.phase and fishing.input(event):return
 if event is InputEventMouseMotion:
  if panel:
   cursor=event.position
   if panel==GUIDE:guide.mouse(event)
   if panel==MAP:kit.hover(cursor)
   if panel==PAUSE:
    for j in hud.selectable.size():
     if hud.selectable[j].has_point(cursor):pause_over=j
   return
  var rate=.001922*clampf(g.camera.fov/65.,.2,1.14)
  if in_talk and event.relative.length()>.7:look_hold=false
  g.yaw=wrapf(g.yaw-event.relative.x*rate,-PI,PI)
  g.pitch=clampf(g.pitch-event.relative.y*rate,-1.531,1.483)
  return
 if event is InputEventMouseButton:
  var btn=event.button_index
  var direction=1 if btn==MOUSE_BUTTON_WHEEL_DOWN else (-1 if btn==MOUSE_BUTTON_WHEEL_UP else 0)
  if panel:
   if panel==GUIDE and btn!=MOUSE_BUTTON_RIGHT:
    guide.mouse(event)
    return
   if not event.pressed:return
   cursor=event.position
   if btn==MOUSE_BUTTON_RIGHT:show(0)
   elif direction and panel==ALBUM:album_step(direction)
   elif btn==MOUSE_BUTTON_LEFT:
    if panel==MAP:
     var k=kit.hover(cursor)
     if k>=0:choose_stop(k,nav.steering)
    elif panel==ALBUM:use_print()
    elif panel==HELP:show(0)
    elif panel==PAUSE:hud.select_pause(cursor)
   return
  if camera_mode:
   if not event.pressed:return
   if direction:lens=clampf(lens+direction*5.,17.,72.)
   if btn==MOUSE_BUTTON_LEFT:shoot()
   if btn==MOUSE_BUTTON_RIGHT:toggle_camera()
  elif btn==MOUSE_BUTTON_RIGHT:g.zoom=event.pressed
  elif btn==MOUSE_BUTTON_LEFT and event.pressed:
   if in_talk:next_line()
   elif visible_hint and not nav.steering:use()
  return
 if not (event is InputEventKey and event.pressed and not event.echo):return
 var k=event.physical_keycode if event.physical_keycode else event.keycode
 if k==KEY_F:
  var mode=DisplayServer.window_get_mode()
  DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
  return
 if k==KEY_M:
  quiet(not g.muted)
  return
 if k==KEY_Y and not panel and not in_talk and not g.changing_seat:
  g.weather.cycle()
  return
 if panel:
  if k==KEY_ESCAPE:
   show(0)
   return
  if k in [KEY_H,KEY_F1]:
   show(0 if panel==HELP else HELP)
   return
  if panel==HELP:
   if k in [KEY_ENTER,KEY_SPACE,KEY_E]:show(0)
   return
  if panel==PAUSE:
   if k in [KEY_DOWN,KEY_S]:pause_over=posmod(pause_over+1,3)
   elif k in [KEY_UP,KEY_W]:pause_over=posmod(pause_over-1,3)
   elif k in [KEY_ENTER,KEY_SPACE,KEY_E]:hud.accept_pause()
   return
  if g.surf.active:return
  if k==KEY_N:
   show(0 if panel==GUIDE else GUIDE)
   return
  if k==KEY_B:
   show(0 if panel==BAG else BAG)
   return
  if k==KEY_TAB:
   show(0 if panel==MAP else MAP)
   return
  if k==KEY_J:
   show(0 if panel==ALBUM else ALBUM)
   return
  if panel==GUIDE:guide.key(k)
  elif panel==MAP:
   if k>=KEY_1 and k<=KEY_7:choose_stop(k-KEY_1,nav.steering)
   elif k in [KEY_SPACE,KEY_ENTER,KEY_E]:
    var index=kit.chart.hovered
    choose_stop(index if index>=0 else nav.target,true)
  elif panel==ALBUM:
   if k in [KEY_A,KEY_LEFT]:album_step(-1)
   elif k in [KEY_D,KEY_RIGHT]:album_step(1)
   elif k in [KEY_ENTER,KEY_E]:use_print()
  return
 if g.surf.active:
  g.surf.key(k,true)
  return
 if in_talk:
  if k==KEY_ESCAPE:
   leave_talk(false)
   return
  if k in [KEY_E,KEY_SPACE,KEY_ENTER]:
   next_line()
   return
 match k:
  KEY_B:show(BAG)
  KEY_N:show(GUIDE)
  KEY_G:fishing.cast()
  KEY_H,KEY_F1:show(HELP)
  KEY_ESCAPE:
   if camera_mode:toggle_camera()
   else:show(PAUSE)
  KEY_TAB:show(MAP)
  KEY_J:show(ALBUM)
  KEY_Q:toggle_camera()
  KEY_T:sunset()
  KEY_L:
   if nav.tern:site.tern.toggle()
   else:g.set_lamp(not g.lit)
  KEY_Z:
   if nav.aboard_tern() and nav.steering and not camera_mode:
    site.tern.wide_view=not site.tern.wide_view
  KEY_I:
   g.rocks.visible=not g.rocks.visible
   g.sea_mat.set_shader_parameter("land",g.rocks.visible)
  KEY_C:
   if not g.sitting and not nav.steering:g.low=not g.low
  KEY_P:
   g.paused_motion=not g.paused_motion
  KEY_V:g.stable=not g.stable
  KEY_R:
   if in_talk:leave_talk(false)
   reset_position()
   site.refresh()
  KEY_E:
   if camera_mode:toggle_camera()
   else:use()
  KEY_SPACE:
   if camera_mode:shoot()
   elif nav.steering:
    if nav.cruise:nav.cancel_cruise()
    elif nav.autopilot():g.paused_motion=false
   elif nav.aboard_tern():transition("cruise")
   elif g.sitting:transition("stand")
   elif g.pos.y> -2.35:transition("seat",1)
   elif action in ["lounge","table","strand"]:use()
  KEY_X:
   if nav.steering:transition("stop")
   elif nav.moored<0 and not camera_mode and not fishing.phase and not in_talk:
    nav.anchored=not nav.anchored
    say("已下锚   ·   X 起锚" if nav.anchored else "起锚，随浪漂流   ·   X 下锚")
  KEY_F2:hidden=not hidden
  KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7:
   if not camera_mode:choose_stop(k-KEY_1,nav.steering)

