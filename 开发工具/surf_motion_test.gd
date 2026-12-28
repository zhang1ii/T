extends SceneTree
# Reproduce catches at different points in a set and on both reefs.
const Break=preload("res://surf_break.gd")
const Ride=preload("res://surf_run.gd")
var errors=[]
var checks=0
func verify(ok,label):
 checks+=1
 if not ok:errors.append(label)

func on_face(spot,phase=8.,across=-1.75):
 var s=57.
 var t=(s+64.-phase*spot.spacing/132.)/spot.speed
 var wave=spot.sample(s,t)
 var r=Ride.new()
 r.enter(spot,spot.at(s,wave.x+across),t)
 return r

func trim(spot):
 var r=on_face(spot)
 for i in 30:r.tick(1./30.,0.,1.)
 return r

func check_sets(spot):
 var p=spot.at(52.,-10.5)
 var hull=spot.at(48.,-13.5)
 verify(spot.near(hull) and not spot.near(Vector2.ZERO) and not spot.near(spot.at(52.,27.)),"only in the takeoff zone")
 var closed=on_face(spot,59.)
 closed.tick(.24,0.,1.)
 verify(closed.phase==Ride.Phase.PADDLING and not closed.pop(),"flat water gives no launch")
 var waiting=on_face(spot)
 waiting.tick(.34,0.,0.)
 verify(waiting.phase==Ride.Phase.PADDLING and not waiting.pop(),"wait without paddling")
 var checks_at=0
 var longest=0.
 for j in 60:
  var r=Ride.new()
  r.enter(spot,p,j*spot.spacing/spot.speed/60.,hull)
  verify(r.point().distance_to(p)<.001 and r.height==0.,"world launch point")
  while r.phase==Ride.Phase.PADDLING and r.age<12.:r.tick(1./30.,0.,1.)
  longest=maxf(longest,r.age)
  if r.phase!=Ride.Phase.RIDING:continue
  checks_at+=1
  verify(r.wave.y>spot.height*.50 and r.cross_wave>=-3.5 and not r.pop(),"catch on the face, first stand up")
  var caught_at=r.s
  for k in 140:r.tick(.05,0.,float(j%2))
  verify(r.phase==Ride.Phase.RIDING and r.s-caught_at>spot.speed*7.*.72 and r.wave.z>.65,"stay on the rolling face")
  verify(absf(spot.swell(r.point(),r.clock)-Break.floor_y(r.cross_wave,r.wave.y))<.001,"ride the floor beneath the lip")
 verify(checks_at==60,"every phase has another wave")
 print(spot.NAMES[spot.index],"  catches ",checks_at,"/60  longest wait %.2f s"%longest)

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
   r.tick(1.14,0.,0.)
   verify(r.phase==Ride.Phase.PADDLING and r.point().distance_to(p)<15.,"recover locally")
   for j in 15*fps:
    r.tick(dt,0.,1.)
    if r.phase==Ride.Phase.RIDING:break
   verify(r.phase==Ride.Phase.RIDING,"catch the next set")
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
 verify(crest>spot.height and coast.s>spot.length-30. and coast.phase==Ride.Phase.PADDLING,"ride the full reef and glide off")
 var end=coast.s
 for j in 500:
  coast.tick(.05,0.,1.)
  if coast.phase==Ride.Phase.RIDING:break
 verify(coast.s<end-20. and coast.phase==Ride.Phase.RIDING,"paddle back from the end")
func _initialize():
 for i in Break.NAMES.size():
  var spot=Break.new(i)
  check_sets(spot)
  check_board(spot)
 print("SURF MOTION ",checks," checks ",errors.size()," issues ",errors.slice(0,15))
 quit(1 if errors else 0)
