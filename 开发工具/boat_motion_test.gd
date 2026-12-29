extends SceneTree
# godot --headless --script 开发工具/boat_motion_test.gd -- sandbox
# No scene, camera, render timing, user files or fake ocean.
const Pilot=preload("res://pilot.gd")
const Ocean=preload("res://ocean_swell.gd")
const Motion=preload("res://boat_motion.gd")
const STEP=1./60.
var sea:=Ocean.new()
var errors:Array[String]=[]
var checks:=0
var vessel:=""

func check(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(vessel+" "+label)

func sound(m:Motion)->bool:
 return m.velocity.is_finite() and m.relative_velocity.is_finite() and m.drift.length()<15. \
  and absf(m.heave)<24. and absf(m.pitch)<.63 and absf(m.roll)<.55 and absf(m.yaw_rate)<.43 \
  and m.contact>=0. and m.contact<=1. and m.impact>=0. and m.impact<=1. and absf(m.side_hit)<=1.

func harbour(tern:bool)->bool:
 var n:=Pilot.new()
 var m:=Motion.new()
 n.tern=tern
 n.moor(1)
 m.sync(n,sea,3.)
 var low:=INF
 var high:=-INF
 for i in 480:
  m.step(n,sea,3.+STEP*(i+1),STEP,false)
  low=minf(low,m.heave)
  high=maxf(high,m.heave)
 check(n.point==Pilot.BERTH[1] and n.course==0. and m.velocity==Vector2.ZERO,"mooring holds")
 check(high-low>.002 and high-low<.12,"mooring still floats")
 n.unmoor()
 n.point=Vector2(944.,521.)
 n.course=n.angle(Vector2.RIGHT)
 m.step(n,sea,11.,0.,false)
 check(m.drift==Vector2.ZERO and absf(m.heave-sea.height(n.point,11.))<.16,"snap on teleport")
 check(m.probes.size()==7 and m.probes.size()==m.contacts.size(),"probe layout")
 var start:Vector2=n.point
 var t:=11.
 for i in 180:
  t+=STEP
  n.tick(STEP,.28)
  m.step(n,sea,t,STEP,false)
  if i==1:check(n.speed>0. and n.speed<1.,"engine inertia")
 var slow:=n.point.distance_to(start)
 check(slow>6. and slow<18.,"low speed travel")
 start=n.point
 var trim:=0.
 for i in 420:
  t+=STEP
  n.tick(STEP,1.,0.,true)
  m.step(n,sea,t,STEP,false)
  if i>=300:trim+=m.pitch/120.
 check(n.point.distance_to(start)>105. and n.speed==(Pilot.TERN_BOOST if tern else Pilot.BOOST_SPEED),"boost travel")
 if tern:check(trim>.02,"launch planes at speed")
 var speed:float=n.speed
 for i in 160:
  t+=STEP
  n.tick(STEP)
  m.step(n,sea,t,STEP,false)
  if i==9:check(n.speed>0. and n.speed<speed,"coast on throttle release")
 check(n.speed==0.,"engine stopped")
 n.stop()
 start=n.point
 low=INF
 high=-INF
 for i in 900:
  t+=STEP
  m.step(n,sea,t,STEP,false)
  low=minf(low,m.heave)
  high=maxf(high,m.heave)
 check(high-low>.4 and n.point.distance_to(start)>.5,"unpowered drift and heave")
 print(vessel," low speed 3s %.2f m, trim %.2f deg, engine off 15s %s -> %s, heave %.2f..%.2f m"%[slow,rad_to_deg(trim),start,n.point,low,high])
 var before:=Vector4(n.point.x,n.point.y,m.heave,n.course)
 for i in 90:m.step(n,sea,t,0.,false)
 check(before==Vector4(n.point.x,n.point.y,m.heave,n.course),"pause")
 var reef=sea.spots[0]
 n.point=reef.at(100.,1.)
 start=n.point
 var course:float=n.course
 low=INF
 high=-INF
 for i in 480:
  t+=STEP
  m.step(n,sea,t,STEP,true)
  low=minf(low,m.heave)
  high=maxf(high,m.heave)
 check(n.point==start and n.course==course and high-low>1.,"temporary anchor holds through south break")
 return true

# Arrive on the same outer crest at different headings. Measure motion
# directly from chart coordinates and compare with an undisturbed motor leg.
func cross_wave(tern:bool,degrees:float,gas:float,hz:=60,report:=true)->Dictionary:
 var n:=Pilot.new()
 var m:=Motion.new()
 var reef=sea.spots[1]
 var incoming:Vector2=(reef.line*.46-reef.side).normalized()
 var bow:=incoming.rotated(deg_to_rad(degrees))
 var fast:=gas>1.
 var speed:float=(Pilot.TERN_BOOST if tern else Pilot.BOOST_SPEED) if fast else gas*(15.86 if tern else Pilot.NORMAL_SPEED)
 n.tern=tern
 n.steering=gas>0.
 n.course=n.angle(bow)
 n.speed=speed
 n.point=reef.at(136.,3.)-bow*speed
 var start:Vector2=n.point
 var course:float=n.course
 var t:float=reef.arrival(8,136.)-1.
 m.sync(n,sea,t)
 var peak:=-INF
 var lift:=-INF
 var dip:=INF
 var yaw:=0.
 var roll:=0.
 var impact:=0.
 var landing:=0.
 var slap:=0.
 var high:=-INF
 var low:=INF
 var stable:=true
 var steps:=ceili(60./hz)
 var dt:=1./(steps*hz)
 for frame in 4*hz:
  for j in steps:
   var prev:Vector2=n.point
   t+=dt
   n.tick(dt,minf(gas,1.),0.,fast)
   m.step(n,sea,t,dt,false)
   var along:float=(n.point-prev).dot(bow)/dt
   low=minf(low,along)
   high=maxf(high,along)
   peak=maxf(peak,m.heave)
   lift=maxf(lift,m.pitch)
   dip=minf(dip,m.pitch)
   roll=maxf(roll,absf(m.roll))
   yaw=maxf(yaw,absf(angle_difference(course,n.course)))
   impact=maxf(impact,m.impact)
   if m.vertical< -2. and m.pitch<-.1:landing=maxf(landing,m.impact)
   slap=maxf(slap,absf(m.side_hit))
   stable=stable and sound(m) and absf(n.speed-speed)<.001 and n.point.is_finite() and not n.boundary
 var delta:float=(n.point-start-bow*speed*4.).dot(incoming)
 check(stable,"bounded motion, unchanged motor %.0f deg %d Hz"%[degrees,hz])
 if report:
  print("%s %3d deg %s -> %s | course %.2f -> %.2f deg, max yaw %.2f deg | water push %.2f m | motor %.2f, along bow %.2f..%.2f m/s | peak %.2f m, pitch %.2f..%.2f, roll %.2f deg | impact %.2f, side %.2f"%[vessel,degrees,start,n.point,rad_to_deg(course),rad_to_deg(n.course),rad_to_deg(yaw),delta,speed,low,high,peak,rad_to_deg(dip),rad_to_deg(lift),rad_to_deg(roll),impact,slap])
 var result:={"point":n.point,"course":n.course,"roll":roll,"delta":delta}
 if degrees==180.:
  check(peak>5. and lift>.21 and dip<-.12,"bow lifts and drops")
  check(low<speed-3. and delta>3. and impact>.5 and landing>.15,"head sea, brake and slam")
  course=n.course
  for i in 90:
   t+=STEP
   n.tick(STEP,1.,.63)
   m.step(n,sea,t,STEP,false)
  check(angle_difference(course,n.course)>.5 and absf(m.roll)<.2 and sound(m),"recover steering")
 elif degrees==90.:
  check(delta>3. and roll>.21 and slap>.5,"beam sea pushes sideways")
 elif degrees==0.:
  check(high>speed+1. and delta>1.,"following sea carries hull")
 else:
  check(yaw>.035 and roll>.1 and delta>3.,"quartering sea induces yaw")
 return result

func breakers(tern:bool)->Dictionary:
 cross_wave(tern,180.,2.)
 cross_wave(tern,0.,.35)
 var beam:=cross_wave(tern,90.,0.)
 var reference:=cross_wave(tern,135.,2.)
 var separation:=0.
 var heading:=0.
 for hz in [20,30,120,144]:
  var run:=cross_wave(tern,135.,2.,hz,false)
  separation=maxf(separation,run.point.distance_to(reference.point))
  heading=maxf(heading,absf(angle_difference(reference.course,run.course)))
 print(vessel," 20/30/60/120/144 Hz over 4s, error vs 60 Hz <= %.3f m, %.3f deg"%[separation,rad_to_deg(heading)])
 check(separation<.9 and rad_to_deg(heading)<1.2,"rate consistency")
 return beam

func vortex(tern:bool)->bool:
 var n:=Pilot.new()
 var m:=Motion.new()
 var field:=Ocean.new()
 n.tern=tern
 n.point=Vector2(850.,1120.)
 var start:Vector2=n.point
 var t:=17.
 m.sync(n,field,t)
 var peak_step:=.0
 var prior_rate:=.0
 for spin in [5.,-5.]:
  field.weather.set_field(&"test",start,54.,Vector2.ZERO,Vector2(signf(spin)*1.8,0.),spin)
  for j in 120:
   var prior:=m.velocity
   t+=STEP
   m.step(n,field,t,STEP,false)
   peak_step=maxf(peak_step,m.velocity.distance_to(prior))
   if spin<0. and j==0:check(m.yaw_rate*prior_rate>0.,"current reversal keeps angular inertia")
  if spin>0.:
   prior_rate=m.yaw_rate
   check(n.course<-.05 and n.point.x>start.x+.5,"rotating current moves and turns boat")
 field.weather.remove(&"test")
 print(vessel," vortex yaw rate %.2f -> %.2f deg/s, largest velocity change %.3f m/s per step"%[rad_to_deg(prior_rate),rad_to_deg(m.yaw_rate),peak_step])
 return prior_rate<-.04 and m.yaw_rate>.04 and peak_step<.5 and sound(m)

func distance_run(tern:bool)->bool:
 var n:=Pilot.new()
 var m:=Motion.new()
 n.tern=tern
 n.steering=true
 n.point=Vector2(850.,1120.)
 n.course=n.angle(Vector2.RIGHT)
 var start:Vector2=n.point
 m.sync(n,sea,203.)
 var stable:=true
 var jump:=0.
 for i in 60*540:
  var prev:=m.heave
  n.tick(STEP,1.,0.,true)
  m.step(n,sea,203.+(i+1)*STEP,STEP,false)
  jump=maxf(jump,absf(m.heave-prev))
  if not sound(m) or not n.point.is_finite() or n.boundary:
   stable=false
   break
 print(vessel," 540s offshore %s -> %s, %.2f km, maximum heave step %.3f m"%[start,n.point,n.point.distance_to(start)*.001,jump])
 return stable and n.point.distance_to(start)>11000. and jump<.22

func _initialize():
 var light:={}
 for tern in [false,true]:
  vessel="Tern" if tern else "Raft"
  check(harbour(tern),"harbour and driving complete")
  var side:=breakers(tern)
  if tern:check(side.delta<light.delta and side.roll<light.roll,"heavier launch resists waves")
  else:light=side
  check(vortex(tern),"reversing current")
  check(distance_run(tern),"continuous >11km")
 print("BOAT MOTION ",checks," checks, ",errors.size()," issues ",errors)
 quit(0 if errors.is_empty() and checks>=60 else 1)
