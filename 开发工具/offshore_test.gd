extends SceneTree
const Pilot=preload("res://pilot.gd")
var checks=0
var errors=[]
func check(ok,label):
 checks+=1
 if not ok:errors.append(label)

func _initialize():
 for start in range(-1,5):
  for dest in 5:
   if dest==start or (start<3 and dest<3):continue
   var n=Pilot.new()
   if start>=3:n.point=n.waypoint(start)
   elif start>=0:n.moor(start)
   var chart=n.chart_path(dest)
   n.target=dest
   n.unmoor()
   check(n.autopilot() and chart.back()==n.waypoint(dest),"preview %d > %d"%[start,dest])
   var hits=0
   for frame in 5000:
    n.tick(.05)
    if n.boundary:hits+=1
    if n.approach:break
   check(n.approach and hits==0 and n.dist(dest)<8.,"route %d > %d hits %d at %s"%[start,dest,hits,n.point])
 var p=Pilot.new()
 p.unmoor()
 p.speed=23.
 p.point=Vector2(0,-14.)
 check(p.ahead_blocked(),"warn before hitting pier")
 p.point=p.START
 p.course=-PI/2.
 for j in 100:p.tick(.05,1.)
 check(p.speed==13.,"normal speed")
 for j in 11000:p.tick(.05,1.,0.,true)
 check(p.point.x>12000. and p.speed==23.,"12 km east")
 check(p.autopilot(),"return from far sea")
 for j in 16000:
  p.tick(.05)
  if p.approach:break
 check(p.approach,"return to Mana")
 p=Pilot.new()
 p.point=Vector2(0,-53.4)
 p.unmoor()
 p.speed=13.
 p.tick(.05,1.)
 check(p.boundary and p.valid(p.point) and p.point.x<0.,"slide along shore")
 print("OFFSHORE ",checks," checks, ",errors.size()," issues ",errors)
 quit(errors.size())
