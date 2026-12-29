extends SceneTree
# godot --headless --script 开发工具/boat_impact_test.gd -- sandbox
# Reconstruct the hull pose and substeps from ocean.gd, without a scene,
# renderer, camera filters or save files. Frequencies are simulated inputs.
const Pilot=preload("res://pilot.gd")
const Ocean=preload("res://ocean_swell.gd")
const Motion=preload("res://boat_motion.gd")
var ocean:=Ocean.new()
var failures:Array[String]=[]
var runs:=0
var rise:=0.
var fall:=0.
var angle:=0.
var frame_rise:=0.
var frame_fall:=0.
var frame_angle:=0.
var max_drop:=0.
var recovery:=INF
var separation:=0.
var heading_error:=0.
var speed_error:=0.
var dry_steps:=0

func rotation(n:Pilot,m:Motion)->Quaternion:
 var rocking:=Basis.from_euler(Vector3(m.pitch,0.,m.roll))
 return (Basis(Vector3.UP,n.course)*rocking).get_rotation_quaternion()

func cross_crest(tern:bool,bay:int,id:int,s:float,offset:float,deg:int,hz:int)->Pilot:
 runs+=1
 var n:=Pilot.new()
 var m:=Motion.new()
 var reef=ocean.spots[bay]
 var t:float=reef.arrival(id,s)+offset-1.25
 var forward:Vector2=reef.side.rotated(deg_to_rad(deg))
 n.tern=tern
 n.unmoor()
 n.course=n.angle(forward)
 n.speed=Pilot.TERN_BOOST if tern else Pilot.BOOST_SPEED
 n.point=reef.at(s,4.5)-forward*n.speed*1.25
 m.sync(n,ocean,t)
 var steps:=maxi(1,ceili(60./hz-.000001))
 var dt:=1./(steps*hz)
 var helm:=0.
 var peak:=-INF
 var hit:=0.
 var ok:=true
 var old:=rotation(n,m)
 for frame in 4*hz:
  var start:=old
  var y:=m.heave
  if frame==3*hz:helm=n.course
  for j in steps:
   var p:Vector2=n.point
   var last_y:=m.heave
   var vy:=m.vertical
   var contact:=m.contact
   t+=dt
   n.tick(dt,1.,1. if frame>=3*hz else 0.,true)
   m.step(n,ocean,t,dt,false)
   var q:=rotation(n,m)
   rise=maxf(rise,(m.heave-last_y)/dt)
   fall=maxf(fall,(last_y-m.heave)/dt)
   angle=maxf(angle,rad_to_deg(old.angle_to(q))/dt)
   if contact==0. and m.contact==0.:
    dry_steps+=1
    max_drop=maxf(max_drop,(vy-m.vertical)/dt)
   speed_error=maxf(speed_error,m.velocity.distance_to((n.point-p)/dt))
   ok=ok and not n.boundary and q.is_finite() and n.point.is_finite() and m.velocity.is_finite()
   ok=ok and m.heave>=ocean.height(n.point,t)-m.hull.draft
   hit=maxf(hit,m.impact)
   peak=maxf(peak,m.heave)
   old=q
  m.step(n,ocean,t,0.,false)
  ok=ok and old.is_equal_approx(rotation(n,m))
  frame_rise=maxf(frame_rise,m.heave-y)
  frame_fall=maxf(frame_fall,y-m.heave)
  frame_angle=maxf(frame_angle,rad_to_deg(start.angle_to(old)))
 recovery=minf(recovery,rad_to_deg(angle_difference(helm,n.course)))
 if not ok or peak<3. or hit<.45:
  failures.append("tern=%s reef=%d crest=%d heading=%d rate=%d peak=%.2f impact=%.2f valid=%s"%[tern,bay,id,deg,hz,peak,hit,ok])
 return n

func glance(tern:bool):
 var n:=Pilot.new()
 var m:=Motion.new()
 n.tern=tern
 n.unmoor()
 n.point=Pilot.BERTH[1]+Vector2(0.,5.)
 n.course=n.angle(Vector2(.45,-1.))
 n.speed=Pilot.NORMAL_SPEED
 m.sync(n,ocean,3.)
 for i in 45:
  var p:Vector2=n.point
  n.tick(1./60.,1.)
  m.step(n,ocean,3.+(i+1)/60.,1./60.,false)
  if n.boundary and n.valid(n.point):
   speed_error=maxf(speed_error,m.velocity.distance_to((n.point-p)*60.))
   return
 failures.append("missed glancing collision")

func _initialize():
 for tern in [false,true]:
  glance(tern)
  for a in range(0,360,45):
   var reference:=cross_crest(tern,1,7,128.,0.,a,20)
   if a in [0,90,180]:
    for hz in [120,144]:
     var trial:=cross_crest(tern,1,7,128.,0.,a,hz)
     separation=maxf(separation,reference.point.distance_to(trial.point))
     heading_error=maxf(heading_error,rad_to_deg(absf(angle_difference(reference.course,trial.course))))
  cross_crest(tern,0,8,136.,.27,45,20)
  cross_crest(tern,0,16,210.,-.17,90,20)
  cross_crest(tern,1,22,263.,0.,315,20)
 if rise>45. or fall>32. or angle>360.:failures.append("substep discontinuity")
 if frame_rise>2. or frame_fall>1.5 or frame_angle>18.:failures.append("low-rate pose jump")
 if dry_steps==0 or max_drop>9.82:failures.append("free fall")
 if speed_error>.015 or recovery<35.:failures.append("actual speed or helm recovery")
 if separation>.9 or heading_error>1.2:failures.append("frame rate dependence")
 print("Impact peaks +%.2f/-%.2f m/s, %.2f deg/s, frame +%.3f/-%.3f m, %.2f deg"%[rise,fall,angle,frame_rise,frame_fall,frame_angle])
 print("Dry steps %d, max downward %.3f m/s^2, 1s helm >= %.2f deg, speed error %.4f m/s, 4s spread %.3f m %.3f deg"%[dry_steps,max_drop,recovery,speed_error,separation,heading_error])
 print("BOAT IMPACT ",runs," runs, ",failures.size()," issues ",failures)
 quit(0 if failures.is_empty() else 1)
