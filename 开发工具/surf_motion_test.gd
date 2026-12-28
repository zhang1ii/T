extends SceneTree
const Ride=preload("res://surf_run.gd")
var errors=[]
var checks=0
func verify(ok,label):
 checks+=1
 if not ok:errors.append(label)
func steer_for(run):
 var where=run.GATES[run.next_gate].y if run.next_gate<run.GATES.size() else 0.
 var delta=where-run.cross_wave-run.side_speed*.265-run.bank*.44
 return signf(delta) if absf(delta)>.2 else 0.
func _initialize():
 var reference=[]
 for fps in [20,30,60,120,144]:
  var dt=1./float(fps)
  var r=Ride.new()
  r.tick(.02,1,1)
  verify(r.distance==0 and not r.pop(),"no jump while ready")
  r.launch()
  for j in fps*4:
   if j==fps:verify(r.pop(),"jump once")
   if j==fps+1:verify(not r.pop(),"reject second jump")
   r.tick(dt,1 if j<fps/2 else (-1 if j>=2*fps and j<2.5*fps else 0),1 if j<fps*2 else 0)
  print("AT 4s ",fps," fps  forward ",r.distance,"  across ",r.cross_wave,"  score ",r.score())
  verify(r.height==0 and r.landings==1 and r.phase==Ride.Phase.RIDING,"land "+str(fps))
  if not reference.is_empty():
   verify(absf(r.distance-reference[0])<.18 and absf(r.cross_wave-reference[1])<.22 and r.score()==reference[2],"same trajectory "+str(fps))
  else:reference=[r.distance,r.cross_wave,r.score()]
  for side in [-1,1]:
   r=Ride.new()
   r.launch()
   var warn=-1.
   for j in 4*fps:
    r.tick(dt,side,1.)
    if warn<0 and r.danger>.05:warn=r.elapsed
    if r.phase==Ride.Phase.FALLEN:break
   verify(r.phase==Ride.Phase.FALLEN and r.fall_side==side,"fall "+str(side))
   verify(warn>0 and r.elapsed-warn>.37,"warning time "+str(side))
   var score=r.score()
   r.tick(.23,-side,1.)
   verify(score==r.score() and not r.pop(),"no points after a fall")
   r=Ride.new()
   r.launch()
   for j in 3*fps:r.tick(dt,side if j*dt<warn+.17 else 0,1.)
   verify(r.phase==Ride.Phase.RIDING,"recover from warning "+str(side))
  for throttle in [-1.,0.,1.]:
   r=Ride.new()
   r.launch()
   for j in 70*fps:
    r.tick(dt,steer_for(r),throttle)
    if r.phase!=Ride.Phase.RIDING:break
   verify(r.phase==Ride.Phase.FINISHED and r.passes==6 and r.score()==1445,"course %d fps throttle %d"%[fps,throttle])
   var score=r.score()
   r.tick(.4,1,1)
   verify(score==r.score() and r.next_gate==6,"one finish only")
  r=Ride.new()
  r.launch()
  for j in 40*fps:
   r.tick(dt,0.,0.)
   if r.phase!=Ride.Phase.RIDING:break
  verify(r.passes<6 and r.chain<6,"missing a gate breaks chain")
 print("SURF MOTION ",checks," checks ",errors.size()," issues ",errors)
 quit(1 if errors else 0)
