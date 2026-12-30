extends SceneTree
# Feed the live ride model paddle, rail, jump and grab inputs. No teleports
# onto the crest, injected velocities or manually assigned riding states.
const Break=preload("res://surf_break.gd")
const Ride=preload("res://surf_run.gd")
var errors=[]
var checks=0
var context=""

func verify(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(context+" "+label)

func catch_wave(spot,id:int)->Ride:
 var s=57.
 var t=lerpf(spot.arrival(id,s),spot.arrival(id-1,s),.14)
 var wave=spot.sample(s,t)
 var r=Ride.new()
 r.enter(spot,spot.at(s,wave.x-1.75),t)
 r.tick(1.,0.,1.)
 verify(r.phase==Ride.Phase.RIDING and r.caught_id==id,"caught the intended wave")
 return r

func load_board(r:Ride):
 r.tick(.7,0.,0.,true,true)
 verify(r.charge>.99 and r.grab==0.,"build spring on the water without grabbing")
 verify(r.hand_drag>.74 and r.chain==1,"reach for water once")

func climb(r:Ride,dt:float,pump:=0.):
 for j in ceili(1.6/dt):
  if r.cross_wave>-.13:break
  r.tick(dt,1.,0.,true)
 verify(r.carve>.7 and r.side_speed>2.,"load the right rail")
 r.tick(25./60.,0.,pump,true)
 verify(r.cross_wave>.4 and r.cross_wave<1.6,"carry momentum up the wall")

func flight(r:Ride,dt:float,direction:float,stop_at:float,tuck:bool,lip:bool)->float:
 verify(r.pop() and not r.pop(),"launch once")
 var peak=0.
 var turning=true
 var coasted=false
 var held=false
 var used_lip=false
 var contacts=r.landings
 var max_rate=0.
 for j in ceili(2.6/dt):
  if absf(r.spin)>=stop_at:turning=false
  var rate=r.spin_rate*direction
  var turn=direction if r.height>.05 and turning else 0.
  var yaw=r.yaw+r.spin
  r.tick(dt,turn,0.,false,tuck)
  max_rate=maxf(max_rate,absf(angle_difference(yaw,r.spin+r.yaw))/dt)
  if not turning and rate>r.spin_rate*direction and r.spin_rate*direction>0.:coasted=true
  peak=maxf(peak,r.height)
  used_lip=used_lip or r.lip_launch
  held=held or r.grab>.95
  if r.landings>contacts or r.phase!=Ride.Phase.RIDING:break
 verify(peak>.7 and used_lip==lip,"launch from the correct part of the face")
 verify(held==tuck and r.hand_drag==0.,"hand releases the wall before grabbing")
 verify(direction==0. or coasted,"angular momentum outlasts the steering key")
 verify(max_rate<11.,"no abrupt heading reset on contact")
 verify(r.height==0. and r.landings==contacts+1 and not r.lip_launch,"exactly one touchdown")
 return peak

func check_landing(r:Ride,degrees:int):
 verify(r.phase==Ride.Phase.RIDING and r.landing_quality>.57,"ride away aligned")
 verify(r.last_rotation==degrees and r.spin==0. and r.spin_rate==0.,"count completed rotation")
 verify(r.glide>.45 and r.chain>0 and r.action_time>0.,"transmit speed and show result")
 r.tick(.1,0.,0.)
 verify(r.compression>.45 and r.grab==0.,"bend knees after impact and release rail")
 r.tick(.5,0.,0.)
 verify(r.compression==0. and r.landing==0.,"stand back up")

func check_recovery(r:Ride):
 verify(r.phase==Ride.Phase.FALLEN and not r.pop(),"crossed fins catch water")
 verify(r.chain==0 and r.grab==0. and r.charge==0. and r.spin==0.,"clear trick on wipeout")
 var previous=r.caught_id
 r.tick(1.5,0.,0.,true,true)
 verify(r.phase==Ride.Phase.PADDLING and r.charge==0. and r.action_text=="","recover on board")
 for j in 300:
  r.tick(1./30.,0.,1.)
  if r.phase==Ride.Phase.RIDING:break
 verify(r.phase==Ride.Phase.RIDING and r.caught_id>previous,"paddle into the next set")

func check_sets(spot):
 var dt=1./60.
 for id in 24:
  context="%s crest %d"%[spot.NAMES[spot.index],id]
  var small=catch_wave(spot,id)
  var hop=flight(small,dt,0.,0.,false,false)
  check_landing(small,0)
  var loaded=catch_wave(spot,id)
  load_board(loaded)
  var spring=flight(loaded,dt,0.,0.,true,false)
  check_landing(loaded,0)
  var high=catch_wave(spot,id)
  load_board(high)
  climb(high,dt)
  var lip=flight(high,dt,1. if id%2==0 else -1.,5.35,true,true)
  verify(spring>hop+.2 and lip>spring+.1,"charge and wave height both increase lift")
  verify(high.chain>=2 and high.action_text.contains("抓板"),"link a wall touch with a grabbed spin")
  check_landing(high,360)
  var missed=catch_wave(spot,id)
  load_board(missed)
  flight(missed,dt,1.,2.7,true,false)
  check_recovery(missed)

func check_transitions(spot):
 for fps in [20,30,60,120,144]:
  var dt=1./float(fps)
  context="%s %d Hz"%[spot.NAMES[spot.index],fps]
  var r=catch_wave(spot,0)
  load_board(r)
  climb(r,dt)
  var before=r.speed
  for j in fps:
   r.tick(dt,-1.,0.,true)
   if r.glide>.65:break
  verify(r.carve>.65 and r.speed>before and r.hand_drag<.1,"cut back, withdraw hand and gain speed")
  verify(r.chain>=2 and r.action_text=="压板回切","recognize the reversal")
  r.tick(22./60.,0.,0.,true)
  flight(r,dt,1.,5.35,true,false)
  verify(r.chain>=3,"carry the cutback into an aerial")
  check_landing(r,360)
  r.tick(5.,0.,0.)
  verify(r.chain==0 and r.action_text=="","expire an idle line")

func check_controls(spot):
 context=spot.NAMES[spot.index]
 var r=catch_wave(spot,0)
 r.tick(.2,0.,0.,true,true)
 verify(r.charge>.2 and r.charge<.5 and r.grab==0.,"partial crouch")
 var initial=r.charge
 var point=r.point()
 r.tick(0.,1.,1.)
 verify(r.charge==initial and r.point()==point,"freeze movement and charge for photos")
 r.tick(.45,0.,0.)
 verify(r.charge==0. and r.hand_drag==0.,"cancel before jumping")
 var dt=1./60.
 r=catch_wave(spot,0)
 load_board(r)
 climb(r,dt)
 flight(r,dt,-1.,5.35,false,true)
 verify(r.action_text.begins_with("空中转体"),"turning does not force a grab")
 check_landing(r,360)
 if spot.index==1:
  # A taller set and a last pump allow two turns on the outer break.
  r=catch_wave(spot,15)
  load_board(r)
  climb(r,dt,1.)
  flight(r,dt,1.,11.42,true,true)
  check_landing(r,720)

func exercise()->bool:
 for i in Break.NAMES.size():
  var spot=Break.new(i)
  check_sets(spot)
  check_transitions(spot)
  check_controls(spot)
 return true

func _initialize():
 if call("exercise")!=true:errors.append("scenario interrupted")
 print("SURF TRICKS ",checks," checks ",errors.size()," issues ",errors.slice(0,15))
 quit(1 if errors else 0)
