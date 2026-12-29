extends SceneTree
# godot --headless --script 开发工具/drift_navigation_test.gd
# Isolate swept collision and autopilot from the ship solver and renderer.
const Pilot=preload("res://pilot.gd")
var checks=0
var errors=[]

func check(ok,label):
 checks+=1
 if not ok:errors.append(label)

func _initialize():
 check(test_motion(),"motion test completed")
 check(test_impacts(),"collision test completed")
 check(test_routes(),"route test completed")
 print("DRIFT NAVIGATION ",checks," checks, ",errors.size()," issues ",errors.slice(0,8))
 quit(1 if errors else 0)

func test_motion()->bool:
 var n=Pilot.new()
 var start=Vector2(12288.,-4096.)
 n.point=start
 # Each component of the current is smaller than one float step here.
 for i in 10000:n.displace(Vector2(.00003,-.00002))
 check(n.point.distance_to(start+Vector2(.3,-.2))<.001,"12 km slow drift")
 n.point=Vector2(5,-38)
 var moved=n.displace(Vector2(0,-2))
 check(moved==Vector2(0,-2) and n.nearest==0,"drift into mooring range")
 check(n.displace(Vector2.INF)==Vector2.ZERO and n.point.is_finite(),"invalid impulse")
 n.moor(0)
 check(n.displace(Vector2.ONE)==Vector2.ZERO and n.point==n.BERTH[0],"mooring")
 n.unmoor()
 n.boundary=false
 var at=n.point
 moved=n.displace(Vector2(0,-96))
 check(n.boundary and moved==n.point-at and n.valid(n.point) and n.point.y>n.BERTH[0].y,"sweep through a whole island")
 # Drive into the narrow corner between the jetty and the moored launch.
 n.point=Vector2(3.5596,-50.20169)
 var inward=n.point.direction_to(Vector2(3.103682,-52.14903))
 for i in 300:
  n.displace(inward*.05)
  if not n.valid(n.point):return false
 check(n.point.distance_to(Vector2(3.103682,-52.14903))<.03,"hold at two contacts")
 return true

func test_impacts()->bool:
 var n=Pilot.new()
 var rng=RandomNumberGenerator.new()
 rng.seed=42
 var count=0
 for c in n.obstacles:
  for i in 64:
   var a=rng.randf_range(-PI,PI)
   var p=c[0]+Vector2.from_angle(a)*(c[1]+rng.randf_range(.01,45.))
   if not n.valid(p):continue
   var delta=Vector2.from_angle(a+rng.randf_range(PI-.9,PI+.9))*rng.randf_range(.01,150.)
   var clear=n.clear_path(p,p+delta)
   n.point=p
   n.boundary=false
   var moved=n.displace(delta)
   count+=1
   if n.boundary==clear or not n.valid(n.point) or moved.length()>delta.length()+.01:
    errors.append("unsafe impulse %s from %s"%[delta,p])
 check(count>1000,"enough valid impulse origins")
 print("Swept motion ",count," impulses around ",n.obstacles.size()," obstacles")
 return true

func test_routes()->bool:
 var routes=0
 for tern in [false,true]:
  for start in range(-1,Pilot.DESTINATIONS):
   for dest in Pilot.DESTINATIONS:
    if dest==start:continue
    var n=Pilot.new()
    if start>=3:n.point=n.waypoint(start)
    elif start>=0:n.moor(start)
    n.tern=tern
    n.target=dest
    n.unmoor()
    var origin=n.point
    var preview=n.plan()
    var hits=0
    if n.autopilot():
     for i in 6900:
      n.tick(1./60.)
      if n.approach:break
      # Independent, bounded disturbances force the helmsman to correct.
      var t=i/60.
      n.displace(Vector2(.12+.39*sin(.88*t),.11+.27*cos(1.21*t))/60.)
      n.course+=.035*sin(1.33*t)/60.
      if n.boundary:hits+=1
    routes+=1
    var label=("tern " if tern else "raft ")+"%s to %s"%[start,dest]
    check(n.approach and hits==0 and n.dist(dest)<8.,label+" arrived without collision")
    check(n.path_between(origin,dest)==preview,label+" chart not consumed")
 print("Autopilot ",routes," routes with cross current and yaw")
 return true
