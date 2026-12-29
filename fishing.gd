extends Node3D
const Book=preload("res://fish_book.gd")
const Fight=preload("res://fish_fight.gd")
const KEYS=Book.KEYS
const NAMES=Book.NAMES
const LIFT_TIME=1.54
const BAITS=["鲜虾","亮片"]
const RODS=["轻梢竿","远投竿"]
const DUSK_FISH=[8,10,11]
enum {IDLE, AIM, FLIGHT, WAITING, BITE, FIGHT, LIFT, SHOW}
var school=preload("res://fish_school.gd").new()
var bait=0
var rod_type=0
var near_school=false
var chop=.0
var nibble_count=0
var v
var rig=preload("res://fishing_rig.gd").new()
var rng=RandomNumberGenerator.new()
var buoys=[]
var buoy_water=preload("res://ocean_swell.gd").State.new()
var phase=IDLE
var age=.0
var previous_view=Vector2.ZERO
var aim=.0
var charging=false
var opening=false
var held=false
var charge=.0
var range_m=.0
var near_m=.0
var clear=false
var origin=Vector2.ZERO
var direction=Vector2.UP
var landing=Vector2.ZERO
var point=Vector2.ZERO
var zone=0
var flight_time=.0
var delay=.0
var window=.0
var sample={}
var result={}
var species=0
var fight
var turn_view=.0
var splash_turn=-1
var missed=0
var message=""
var message_time=.0

func setup(host):
 v=host
 add_child(rig)
 rig.setup(self)
 for i in v.nav.GROUNDS.size():
  var color=rig.paint(["de562c","358e9e"][i])
  var ivory=rig.paint("fff0c4")
  var buoy=rig.tube(self,.58,.67,color)
  rig.tube(buoy,.595,.16,ivory)
  rig.tube(buoy,.081,2.1,rig.paint("50483e")).position.y=1.28
  for j in 3:rig.tube(buoy,.25,.24,color if j!=1 else ivory).position.y=1.78+j*.24
  buoys.append(buoy)

func zone_name(k):
 return Book.WATERS[k]

func count(i):
 return v.diary.bag.get(KEYS[i],0)

func collected():
 var seen=0
 for i in KEYS.size():
  if count(i)>0:seen+=1
 return seen

func water(p):
 return v.nav.world(p,v.g.surface_y(p))

func buoy_point(i):
 return v.nav.GROUNDS[i]+Vector2(9,-12)

func enter(next):
 phase=next
 age=.0
 message_time=.0

func cast():
 var g=v.g
 var n=v.nav
 if n.steering or absf(n.speed)>.01:
  v.say("按 X 停船离舵，再按 G 拿竿")
  return
 if g.sitting or g.pos.y< -2.154 or v.in_talk or v.camera_mode or v.panel or g.changing_seat or g.surf.active:
  v.say("站在甲板上，收起相机后按 G 拿竿")
  return
 previous_view=Vector2(g.yaw,g.pitch)
 origin=n.point+g.pos.rotated(-n.course)
 charge=.0
 # Only suggest an open direction on entry. Do not redirect hand-aimed casts.
 for turn in [.0,PI/4.,-PI/4.,PI/2.,-PI/2.,PI]:
  aim=wrapf(previous_view.x+turn,-PI,PI)
  preview()
  if clear:break
 if not clear:
  v.say("船边太挤了，驶离礁石再试试")
  return
 g.player_lock=true
 g.vel=Vector2.ZERO
 g.zoom=false
 g.paused_motion=false
 v.first=.0
 v.remain=.0
 charging=true
 opening=true
 held=false
 missed=0
 turn_view=.0
 result={}
 sample={}
 fight=null
 enter(AIM)
 rig.visible=true
 rig.tick(.0)

func preview():
 var n=v.nav
 var local=Vector2.UP.rotated(-aim)
 direction=local.rotated(-n.course)
 # The last run ends outside the hull even when fishing across the deck.
 var beam=Vector2(1.23,3.43) if n.tern else Vector2(2.06,2.64)
 var edge=INF
 for j in 2:
  if absf(local[j])>.0001:edge=minf(edge,(signf(local[j])*beam[j]-v.g.pos[j])/local[j])
 near_m=maxf(2.45,edge*1.31+.61)
 range_m=maxf(7.4,near_m+2.31)+charge*(17.5 if rod_type==0 else 24.)
 landing=origin+direction*range_m
 point=landing
 zone=zone_at(landing)
 clear=n.valid(landing,.71) and n.clear_path(origin+direction*near_m,landing)
 if n.aboard_tern() and local.y<-.05:
  var x=v.g.pos.x+local.x*(.85-v.g.pos.y)/local.y
  if absf(x)<.99:clear=false

func cancel():
 if phase==IDLE:return
 enter(IDLE)
 rig.hide_all()
 v.g.player_lock=false
 v.g.yaw=previous_view.x
 v.g.pitch=previous_view.y
 charging=false
 held=false

func release():
 if phase==FIGHT:
  held=false
  return
 if phase!=AIM or not charging:return
 charging=false
 if opening and charge<.115:
  opening=false
  charge=.0
  preview()
  return
 opening=false
 preview()
 if not clear:
  message="前面有遮挡，转向开阔水面"
  message_time=1.45
  charge=.0
  return
 flight_time=.66+charge*.43
 rig.takeoff=rig.bobber.position
 enter(FLIGHT)

func zone_at(p:Vector2):
 var n=v.nav
 # Either the boat or the cast can be inside the original named grounds.
 var berth_zone=n.fishing_zone()
 if berth_zone>=2:return berth_zone
 for i in n.GROUNDS.size():
  if p.distance_to(n.GROUNDS[i])<=n.CAST_RADIUS:return i+2
 for reef in n.REEFS:
  if p.distance_to(reef[0])<reef[1]+42.:return 5
 var radius=p.distance_to(n.CENTER)
 if radius>=900.:return 4
 return 1 if radius>n.BAY_RADIUS else 0

func habitat_weight(i:int,evening:bool,rough:float):
 var weight=[1.,.63,.34][Book.SIZES[i][3]]
 if count(i)==0:weight*=2.7
 if evening and i in DUSK_FISH:weight*=1.85
 var preference=Book.LURE[i] if bait==1 else 1.-Book.LURE[i]
 weight*=lerpf(.62,1.66,preference)
 if near_school and i in [0,2,3,4,6,9]:weight*=1.65
 return weight*lerpf(1.,.59+Book.SWELL[i]*1.13,rough)

func choose_species():
 var pool=Book.POOLS[zone]
 # Keep the guided discoveries at home, offshore and at the two buoys.
 var guided=2 if zone<2 else 1
 for j in guided:
  if count(pool[j])==0:return pool[j]
 var total=.0
 var weights=[]
 for i in pool:
  total+=habitat_weight(i,v.g.evening,chop)
  weights.append(total)
 var draw=rng.randf()*total
 for j in pool.size():
  if draw<weights[j]:return pool[j]
 return pool.back()

func pick_fish():
 var wave=v.g.surface_y(landing+direction*2.6)-v.g.surface_y(landing-direction*2.6)
 chop=smoothstep(.055,.38,absf(wave))
 near_school=school.near(landing)
 nibble_count=0
 species=choose_species()
 sample=Book.measure(species,rng)
 rig.model.select(species)
 delay=rng.randf_range(2.55,4.25)*(.63 if near_school else 1.)
 window=3.57+minf(1.,.5*missed)+rng.randf_range(.0,.91)
 if v.diary.book.entries.is_empty():window+=1.36

func reel():
 match phase:
  AIM:
   if not charging:
    charging=true
    charge=.0
    opening=false
  WAITING:
   if delay-age<=.31:hook()
   else:
    message="轻轻试探中，等浮漂沉下去"
    message_time=1.15
  BITE:hook()
  FIGHT:held=true
  SHOW:
   cancel()
   cast()

func hook():
 fight=Fight.new()
 fight.start(sample,range_m-near_m,Book.TEMPO[species],rng,rod_type==1)
 held=true
 splash_turn=-1
 enter(FIGHT)
 rig.splash(point,.53)

func input(event):
 if event is InputEventMouseMotion:
  if phase==AIM:
   aim=wrapf(aim-event.relative.x*.0021,-PI,PI)
   v.g.pitch=clampf(v.g.pitch-event.relative.y*.00183,-.61,.061)
   preview()
  elif phase==SHOW:turn_view=clampf(turn_view-event.relative.x*.003,-.76,.76)
  return true
 if event is InputEventMouseButton:
  if event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:
    if phase==SHOW:photo()
    else:reel()
   else:release()
  elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:cancel()
  return true
 if not event is InputEventKey or event.echo:return true
 var key=event.physical_keycode if event.physical_keycode else event.keycode
 if key==KEY_G:
  if event.pressed:reel()
  else:release()
  return true
 if not event.pressed:return true
 if phase==AIM and key in [KEY_X,KEY_Z]:
  if key==KEY_X:bait=1-bait
  else:rod_type=1-rod_type
  preview()
  return true
 if key==KEY_ESCAPE:
  cancel()
  return true
 if phase==SHOW and key==KEY_Q:
  photo()
  return true
 if key in [KEY_Q,KEY_R]:cancel()
 return key not in [KEY_Q,KEY_R,KEY_TAB,KEY_B,KEY_N,KEY_J,KEY_H,KEY_F1,KEY_M,KEY_F]

func photo():
 if v.taking or v.flash>0.:return
 v.capture(result.name+"  "+Book.size_text(result),false,false,false)

func nibble():
 var left=delay-age
 return pow(maxf(.0,sin(left*13.)),2.)*smoothstep(.0,.16,left)*(1.-smoothstep(.63,1.32,left))

func fish_heading():
 if phase==FIGHT:
  var sideways=fight.turn_sign*(1.27 if fight.surging else .26)
  return (-direction+direction.orthogonal()*sideways).normalized()
 return -direction.rotated(.34*sin(age*4.))

func fish_position():
 if phase==WAITING:
  var away=smoothstep(.0,delay,delay-age)
  return point+direction*(away*2.8)+direction.orthogonal()*sin(age*3.2)*away*.83
 return point-fish_heading()*(sample.mm*.00047)

func breach():
 if not fight.surging:return .0
 return sin(PI*clampf(1.-fight.until/fight.run_length,.0,1.))

func haul(dt):
 var done=fight.step(dt,held)
 var reach=near_m+fight.left
 var side=sin(age*Book.TEMPO[species]*3.11)*(.23+.63*fight.power)
 if species in [2,3,4,9]:side*=1.42
 if species==10:side+=.42*sin(age*5.1)
 if fight.surging:side+=fight.turn_sign*breach()*.71
 point=origin+direction*reach+direction.orthogonal()*side
 if fight.surging and fight.turns!=splash_turn:
  splash_turn=fight.turns
  rig.splash(point,.48+.59*fight.power)
 if done:
  rig.lift_start=rig.model.global_transform
  rig.splash(point,.86+.47*fight.power)
  enter(LIFT)

func land():
 # Only completing the lift awards a catch. Cancelling is always free.
 var book=v.diary.book
 var bag=v.diary.bag
 var prior=count(species)
 result=book.land(bag,sample,zone_name(zone),landing,v.g.evening)
 if not v.save():
  # Do not show an unsaved discovery or let it replace a previous record.
  if prior:bag[sample.id]=prior
  else:bag.erase(sample.id)
  book.entries.pop_back()
  book.restore(book.entries.duplicate(),bag)
  result={}
  cancel()
  return
 enter(SHOW)
 v.guide.index=species
 held=false

func tick(dt):
 var g=v.g
 school.tick(g,.0 if g.paused_motion or v.frozen() else dt)
 for i in buoys.size():
  var p=buoy_point(i)
  var buoy=buoys[i]
  buoy.visible=p.distance_to(v.nav.point)<1100.
  if buoy.visible:
   g.ocean.sample(p,g.clock,buoy_water)
   buoy.position=v.nav.world(p,buoy_water.height+.16)
   buoy.basis=Basis(Quaternion(Vector3.UP,Vector3.UP.lerp(buoy_water.normal,.64).normalized()))
 if phase==IDLE:return
 age+=dt
 message_time-=dt
 var blend=1.-exp(-dt*12.)
 g.yaw=lerp_angle(g.yaw,aim,blend)
 if phase!=AIM:
  var pitch=-.14 if phase in [LIFT,SHOW] else -atan2(g.camera.global_position.y,origin.distance_to(point))+.023
  g.pitch=lerpf(g.pitch,clampf(pitch,-.67,.03),blend)
 match phase:
  AIM:
   g.pitch=clampf(g.pitch,-.61,.061)
   if charging:charge=minf(1.,charge+dt/(1.16 if rod_type==0 else 1.61))
   preview()
  FLIGHT:
   if age>=flight_time:
    pick_fish()
    rig.splash(point,.43+.21*charge)
    enter(WAITING)
  WAITING:
   point=landing+direction.orthogonal()*(.17*sin(age*1.61))+.055*direction*sin(age*2.61)
   if nibble_count<2 and delay-age<1.1-.56*nibble_count:
    nibble_count+=1
    g.sea_mat.set_shader_parameter("line_ring",Vector4(point.x,point.y,g.clock,.59))
   if age>=delay:
    enter(BITE)
    rig.splash(point,.65)
  BITE:
   point=landing+direction.orthogonal()*.18*sin(age*5.)+direction*.17
   if age>=window:
    missed+=1
    if missed<2:
     enter(WAITING)
     delay=2.31
     nibble_count=0
     window+=1.
     message="它绕回来了，等下一次沉漂"
     message_time=2.
    else:
     cancel()
     v.say("鱼游远了   ·   G 再抛一竿")
  FIGHT:haul(dt)
  LIFT:
   if age>=LIFT_TIME:land()
 if phase!=IDLE:rig.tick(dt)
