extends SceneTree
const Nav=preload("res://pilot.gd")
func _initialize():
 var p=Nav.new()
 var checks=0
 var fails=0
 for start in [-1,0,1,2]:
  for end in 3:
   if start==end:continue
   p=Nav.new()
   if start>=0:p.moor(start)
   var start_point=p.point
   var preview=p.chart_path(end)
   var unchanged=p.point==start_point and p.target==0 and p.moored==start and not p.cruise and p.route.is_empty()
   p.target=end
   p.unmoor()
   p.autopilot()
   var rolling=p.chart_path(end)
   var first=2 if start>=0 else 1
   if not unchanged or preview.is_empty() or preview.front()!=start_point or preview.back()!=p.BERTH[end] or preview.slice(first,preview.size()-1)!=p.route or rolling!=preview.slice(first-1):
    print("Bad chart preview ",start," to ",end," preview ",preview," real ",p.route)
    fails+=1
   checks+=1
   var frames=0
   var bumps=0
   while p.cruise and not p.approach and frames<3200:
    p.tick(.02)
    if p.boundary:bumps+=1
    frames+=1
   print(start," to ",end," duration ",frames*.02," bumps ",bumps," at ",p.point)
   if not p.approach or bumps>0:fails+=1
   checks+=1
   p.moor(end)
   for i in 190:
    if not p.walkable(Vector2(.06,1.44-i*.037)):
     print("blocked at ",i," ",1.44-i*.037)
     fails+=1
     break
   checks+=1
 print("ROUTES ",checks," checks, ",fails," issues")
 quit(fails)
