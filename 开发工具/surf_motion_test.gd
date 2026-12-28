extends SceneTree
# Reproduce catches at different points in a set and on both reefs.
const Break=preload("res://surf_break.gd")
const Ride=preload("res://surf_run.gd")
var errors=[]
var checks=0
func verify(ok,label):
 checks+=1
 if not ok:errors.append(label)

func on_face(spot,lead=.14,across=-1.75):
 var s=57.
 # Lead is the fraction of this particular interval still to come.
 var t=lerpf(spot.arrival(0,s),spot.arrival(-1,s),lead)
 var wave=spot.sample(s,t)
 var r=Ride.new()
 r.enter(spot,spot.at(s,wave.x+across),t)
 return r

func trim(spot):
 var r=on_face(spot)
 for i in 30:r.tick(1./30.,0.,1.)
 return r

func check_water(spot):
 var p=64.
 var times=[]
 var sizes=[]
 var speeds=[]
 var big=0
 var fresh=Break.new(spot.index)
 for i in range(-3,45):
  var t=spot.arrival(i,p)
  var next=spot.arrival(i+1,p)
  var w=spot.sample(p,t)
  var f=spot.front(p,t)
  times.append(next-t)
  sizes.append(w.y)
  speeds.append(f.z)
  if f.y>1.:big+=1
  verify(f.w==i and absf(f.x)<.001 and w.z>.85,"crest reaches forecast position")
  verify(w.y>spot.sample(p,t-1.8).y and spot.sample(p,t+.84).w>w.w,"shoulder rises, curls then breaks")
  var join=(t+next)*.5
  var a=spot.sample(p,join-.001)
  var b=spot.sample(p,join+.001)
  verify(a.distance_to(b)<.002 and a.y<.002,"smooth trough between unequal crests")
  var travel=spot.arrival(i,p+.1)-spot.arrival(i,p-.1)
  verify(absf(.2/travel-f.z)<.002,"peel speed is the derivative of arrival time")
  verify(fresh.sample(p,t).is_equal_approx(w),"independent of render and query order")
  fresh.sample(p,t+185.)
 verify(times.min()>3.8 and times.max()<8.4 and times.max()-times.min()>1.6,"short varied intervals")
 verify(sizes.max()>spot.height and sizes.min()<spot.height*.72 and big>1 and big<15,"occasional larger sets")
 verify(speeds.max()-speeds.min()>1.5,"different peel speeds")
 print(spot.NAMES[spot.index],"  intervals %.2f..%.2f s, heights %.2f..%.2f m, speeds %.2f..%.2f m/s"%[times.min(),times.max(),sizes.min(),sizes.max(),speeds.min(),speeds.max()])

func check_sets(spot):
 var p=spot.at(52.,-10.5)
 var hull=spot.at(48.,-13.5)
 verify(spot.near(hull) and not spot.near(Vector2.ZERO) and not spot.near(spot.at(52.,27.)),"only in the takeoff zone")
 var closed=on_face(spot,.5)
 closed.tick(.24,0.,1.)
 verify(closed.phase==Ride.Phase.PADDLING and not closed.pop(),"flat water gives no launch")
 var waiting=on_face(spot)
 waiting.tick(spot.period*2.,0.,0.)
 verify(waiting.phase==Ride.Phase.PADDLING and not waiting.pop(),"wait without paddling")
 var timed=on_face(spot,.32)
 timed.tick(.22,0.,1.)
 verify(timed.phase==Ride.Phase.PADDLING,"last stroke just ahead of the catch")
 timed.tick(.57,0.,0.)
 verify(timed.phase==Ride.Phase.RIDING,"brief release still takes the wave")
 var back=on_face(spot,.32)
 back.tick(.22,0.,1.)
 back.tick(.57,0.,-1.)
 verify(back.phase==Ride.Phase.PADDLING,"backing off cancels the catch")
 var checks_at=0
 var longest=0.
 var waits=[]
 for j in 120:
  var r=Ride.new()
  r.enter(spot,p,j*.823,hull)
  verify(r.point().distance_to(p)<.001 and r.height==0.,"world launch point")
  var prior=r.point()
  var speed=0.
  while r.phase==Ride.Phase.PADDLING and r.age<10.:
   prior=r.point()
   speed=r.speed
   r.tick(1./30.,0.,1.)
  waits.append(r.age)
  longest=maxf(longest,r.age)
  if r.phase!=Ride.Phase.RIDING:continue
  checks_at+=1
  verify(r.wave.y>spot.height*.39 and r.cross_wave>=-3.9 and not r.pop(),"catch on the face, first stand up")
  verify(prior.distance_to(r.point())<.25 and absf(speed-r.speed)<.5,"no jump in position or velocity on catch")
  var caught_at=r.s
  for k in 140:r.tick(.05,0.,float(j%2))
  verify(r.phase==Ride.Phase.RIDING and r.s-caught_at>spot.speed*7.*.70 and r.front.w==r.caught_id,"stay on the same rolling face")
  verify(absf(spot.swell(r.point(),r.clock)-Break.floor_y(r.cross_wave,r.wave.y))<.001,"ride the floor beneath the lip")
 waits.sort()
 verify(checks_at==120 and longest<8. and waits[60]<4.,"every arrival has a prompt catch")
 print(spot.NAMES[spot.index],"  catches ",checks_at,"/120  median %.2f s, longest %.2f s"%[waits[60],longest])

func check_board(spot):
 var reference=[]
 for fps in [20,30,60,120,144]:
  var dt=1./float(fps)
  var r=on_face(spot)
  for j in fps*4:
   if j==fps:verify(r.pop(),"jump once")
   if j==fps+1:verify(not r.pop(),"reject second jump")
   r.tick(dt,1 if j<fps/2 else (-1 if j>=2*fps and j<2.5*fps else 0),1 if j<fps*2 else 0)
  verify(r.height==0. and r.landings==1 and r.phase==Ride.Phase.RIDING,"land "+str(fps))
  if not reference.is_empty():
   verify(absf(r.s-reference[0])<.18 and absf(r.cross_wave-reference[1])<.22,"same trajectory "+str(fps))
  else:reference=[r.s,r.cross_wave]
  for side in [-1.,1.]:
   r=trim(spot)
   var warn=-1.
   for j in 5*fps:
    r.tick(dt,1. if side>0. else 0.,0. if side>0. else -1.)
    if warn<0 and r.danger>.05:warn=j*dt
    if r.phase==Ride.Phase.FALLEN:break
   verify(r.phase==Ride.Phase.FALLEN and r.fall_side==side and warn>0.,"oversteer or stall, with warning")
   var p=r.point()
   r.tick(.23,-side,1.)
   verify(r.phase==Ride.Phase.FALLEN and not r.pop(),"no jump during a fall")
   r.tick(1.23,0.,0.)
   verify(r.phase==Ride.Phase.PADDLING and r.point().distance_to(p)<15.,"recover locally")
   var previous_wave=r.caught_id
   for j in 9*fps:
    r.tick(dt,0.,1.)
    if r.phase==Ride.Phase.RIDING:break
   verify(r.phase==Ride.Phase.RIDING and r.caught_id>previous_wave,"catch another wave after a fall")
   r=trim(spot)
   for j in 4*fps:r.tick(dt,1. if side>0. and j*dt<warn+.07 else 0.,-1. if side<0. and j*dt<warn+.07 else 1.)
   verify(r.phase==Ride.Phase.RIDING,"recover from warning "+str(side))
 var fast=trim(spot)
 var slow=trim(spot)
 fast.tick(.79,0.,1.)
 slow.tick(.79,0.,-1.)
 verify(fast.speed>slow.speed+3. and fast.s>slow.s,"trim affects advance")
 var coast=trim(spot)
 var crest=0.
 for j in 1200:
  coast.tick(.05,0.,0.)
  crest=maxf(crest,coast.wave.y)
  if coast.phase!=Ride.Phase.RIDING:break
 verify(crest>spot.height*.65 and coast.s>spot.length-30. and coast.phase==Ride.Phase.PADDLING,"ride the full reef and glide off")
 var end=coast.s
 for j in 500:
  coast.tick(.05,0.,1.)
  if coast.phase==Ride.Phase.RIDING:break
 verify(coast.s<end-20. and coast.phase==Ride.Phase.RIDING,"paddle back from the end")

func check_tail(spot):
 # Include a hull just inside the last legal anchorage. Turning too far
 # upstream here used to pin the board against the stern on the return.
 var end=spot.length
 var p=end-58.
 for j in 24:
  var t=spot.arrival(j,p)
  var travel=spot.arrival(j,p+.1)-spot.arrival(j,p-.1)
  var f=spot.front(p,t)
  verify(absf(.2/travel-f.z)<.002 and f.z<spot.speed,"gradual shallow-water slowdown")
  var hull=spot.at(end-55.2,[-4.37,-6.68,-17.3,1.][j%4])
  var r=Ride.new()
  r.enter(spot,spot.at(end-14.,-1.6),j*1.137,hull)
  r.speed=spot.speed
  var closest=INF
  while r.age<13. and r.phase==Ride.Phase.PADDLING:
   r.tick(.05,0.,1.)
   closest=minf(closest,r.point().distance_to(hull))
  verify(r.phase==Ride.Phase.RIDING and closest>4.59,"return from the tail without hitting the boat")
  var crest=r.caught_id
  r.tick(2.5,0.,float(j%2))
  verify(r.phase==Ride.Phase.RIDING and r.caught_id==crest,"room to stand up and ride after the turn")

func check_lines(spot):
 var high=trim(spot)
 var low=trim(spot)
 high.tick(.88,1.,0.)
 low.tick(.88,0.,0.)
 var bank=high.bank
 high.tick(.12,0.,0.)
 verify(high.bank<bank and high.bank>.12 and high.side_speed>1.,"rail has inertia on release")
 high.tick(.69,0.,0.)
 low.tick(.81,0.,0.)
 verify(high.cross_wave-low.cross_wave>1.75 and high.rail>.4 and high.cut_ready,"hold a high line without springing to centre")
 var entry=high.speed
 var peak=0.
 var carve=0.
 for j in 40:
  high.tick(.025,-1.,0.)
  peak=maxf(peak,high.speed)
  carve=maxf(carve,high.glide)
 verify(peak>entry+.8 and carve>.9,"convert a cutback into speed")
 var tube=trim(spot)
 tube.tick(3.,0.,0.)
 verify(tube.tube_time>.65,"travel under the lip")
 var exit_glide=0.
 for j in 160:
  tube.tick(.05,0.,1.)
  exit_glide=maxf(exit_glide,tube.glide)
 verify(tube.tube<.46 and tube.tube_time==0. and exit_glide>.8 and tube.phase==Ride.Phase.RIDING,"drive out of the tube")
 var air=trim(spot)
 verify(air.pop(),"pop from a moving face")
 air.tick(.64,0.,0.)
 verify(air.height>.55 and not air.pop(),"unsupported arc without double jump")
 air.tick(.63,0.,0.)
 verify(air.landings==1 and air.landing>0. and air.glide>0.,"soft landing preserves speed")
func _initialize():
 for i in Break.NAMES.size():
  var spot=Break.new(i)
  check_water(spot)
  check_sets(spot)
  check_board(spot)
  check_tail(spot)
  check_lines(spot)
 print("SURF MOTION ",checks," checks ",errors.size()," issues ",errors.slice(0,15))
 quit(1 if errors else 0)
