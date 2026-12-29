extends SceneTree
const Pilot=preload("res://pilot.gd")
const Ocean=preload("res://ocean_swell.gd")
const Boat=preload("res://boat_motion.gd")
func _initialize():
 var n=Pilot.new()
 var ocean=Ocean.new()
 var routes=0
 var failed=0
 var total_hits=0
 var max_drift=0.
 var max_yaw=0.
 var max_impact=0.
 var elapsed=0.
 for tern in [false,true]:
  for start in range(-1,Pilot.DESTINATIONS):
   for dest in Pilot.DESTINATIONS:
    if dest==start:continue
    n=Pilot.new()
    if start>=3:n.point=n.waypoint(start)
    elif start>=0:n.moor(start)
    n.tern=tern
    n.target=dest
    n.unmoor()
    var vessel=Boat.new()
    var t=3.7+routes*1.61
    var dt=1./60.
    var hits=0
    var travel=0.
    var measured=0.
    var valid=true
    if n.autopilot():
     vessel.sync(n,ocean,t)
     for i in 6900:
      n.tick(dt)
      t+=dt
      if n.approach:break
      vessel.step(n,ocean,t,dt,false)
      max_drift=maxf(max_drift,vessel.drift.length())
      max_yaw=maxf(max_yaw,absf(vessel.yaw_rate))
      max_impact=maxf(max_impact,absf(vessel.impact))
      travel+=dt
      valid=valid and n.valid(n.point)
      if n.boundary:hits+=1
      measured+=1
    routes+=1
    elapsed+=travel
    total_hits+=hits
    var label=("tern " if tern else "raft ")+"%s to %s"%[start,dest]
    if not n.approach or hits>0 or n.dist(dest)>=8. or not valid or measured<10:
     print("FAILED ",label," pos ",n.point," voyage ",travel," hits ",hits," approach ",n.approach," valid ",valid," route ",n.route)
     failed+=1
 print("OCEAN ROUTES ",routes," routes, ",failed," failures ",total_hits," bumps, peak drift ",max_drift," m/s peak yaw ",max_yaw," rad/s impact ",max_impact," total ",elapsed,"s simulated")
 quit(1 if failed else 0)
