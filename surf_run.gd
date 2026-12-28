extends RefCounted
# Board coordinates are fixed to the reef, not to a course or a particular wave.
const Break=preload("res://surf_break.gd")
enum Phase { PADDLING, RIDING, FALLEN }
const GRAVITY=9.81
const CROUCH=.13
const HIGH=3.05
const LOW=-5.3
const LATE=-13.
const STAND=.68
const LAST_STROKE=-5.4
var spot
var phase=Phase.PADDLING
var s=0.
var u=0.
var clock=0.
var age=0.
var elapsed=0.
var speed=0.
var side_speed=0.
var bank=0.
var yaw=0.
var height=0.
var vertical=0.
var launch_speed=0.
var air_y=0.
var landing=0.
var jump_hold=0.
var takeoff=0.
var result_time=0.
var danger=0.
var fall_side=0.
var landings=0
var wave=Vector4.ZERO
var front=Vector4.ZERO
var cross_wave=0.
var paddle_speed=0.
var recovery=0.
var boat=Vector2.INF
var stroke=0.
var stroke_hold=0.
var throttle=0.
var returning=false
var caught_id=-INF
var tube=0.
var tube_time=0.
var rail=0.
var cut_ready=false
var glide=0.
var outside=0.

func enter(reef,point_:Vector2,t:float,hull=Vector2.INF):
 spot=reef
 if hull.is_finite():boat=spot.local(hull)
 var q=spot.local(point_)
 s=q.x
 u=q.y
 clock=t
 update_wave()
 yaw=.91

func point()->Vector2:
 return spot.at(s,u)

func update_wave():
 front=spot.front(s,clock)
 wave=spot.section(s,clock,front,boat)
 cross_wave=u-wave.x

func incoming_id()->int:
 # Ignore a spent crest, including the one the rider just came off.
 var id=int(front.w)
 if front.x<LAST_STROKE or front.w==caught_id:id+=1
 return id

func pop()->bool:
 if phase!=Phase.RIDING or elapsed<STAND or height>0. or jump_hold>0. or speed<4.:return false
 jump_hold=1.36
 takeoff=CROUCH
 return true

func tick(dt:float,steer:float,pump:float):
 # Integrate across a moving face in small steps, even at low frame rates.
 if dt<=0.:return
 var steps=maxi(1,ceili(dt*120.))
 for j in steps:_advance(dt/steps,steer,pump)

func _advance(dt:float,steer:float,pump:float):
 clock+=dt
 age+=dt
 landing=move_toward(landing,0.,dt*1.96)
 jump_hold=maxf(0.,jump_hold-dt)
 recovery=maxf(0.,recovery-dt)
 glide=move_toward(glide,0.,dt*.78)
 var last_u=u
 if phase==Phase.RIDING:
  ride(dt,steer,pump)
 else:
  paddle(dt,steer,pump)
 # Keep the nose and fins clear of the anchored hull.
 var off=Vector2(s,u)-boat
 if off.length_squared()<4.6*4.6:
  var edge=boat+off.normalized()*4.6
  s=edge.x
  u=edge.y
  update_wave()
 if phase==Phase.RIDING:
  var turn=atan2((u-last_u)/dt,maxf(4.,speed))
  yaw=lerp_angle(yaw,turn,1.-exp(-dt*6.8))

func paddle(dt:float,steer:float,pump:float):
 var falling=phase==Phase.FALLEN
 if falling:
  result_time+=dt
  if result_time>=1.42:
   phase=Phase.PADDLING
   result_time=0.
   fall_side=0.
   recovery=.32
   bank=0.
  steer=0.
  pump=0.
 bank=move_toward(bank,steer*.27,dt*2.8)
 # A few strokes build momentum. A last stroke counts across the crest,
 # but floating, backing off or missing a whole wave never starts a ride.
 stroke=move_toward(stroke,maxf(0.,pump),dt*(3.8 if pump>0. else 1.55))
 stroke_hold=maxf(0.,stroke_hold-dt)
 if pump>0. and stroke>.48:stroke_hold=.68
 if pump<0.:stroke_hold=0.
 # Paddle across the flats, then turn along the reef. No pursuit of the
 # moving peak. A soft backwash keeps the waiting board below the overhang.
 var along=smoothstep(-6.,-.9,u)
 var across=stroke*5.85*(1.-along)+minf(0.,pump)*4.3
 if falling:across=clampf(-1.85-u,-4.3,2.65)
 if wave.y>1.8 and cross_wave>-.4:
  across=minf(across,-minf(4.8,2.8*(cross_wave+.4)))
 if not returning and s<boat.x and s>boat.x-8. and absf(u-boat.y)<4.6 and stroke>0.:
  across=-4.7*stroke
 if u< -22.:across=maxf(across,clampf(-21.-u,0.,4.))
 if u>2.:across=minf(across,clampf(1.-u,-4.,0.))
 paddle_speed=move_toward(paddle_speed,across,dt*10.5)
 u+=paddle_speed*dt
 # Follow the rip back to an open shoulder. Leave enough room to
 # turn downstream of a boat anchored right at the end of the reef.
 var remaining=spot.length-s
 if remaining<37.:returning=true
 if returning:
  var turn=spot.length-77.
  if boat.is_finite() and boat.y> -11.:turn=maxf(turn,boat.x+11.)
  if s<turn or (remaining>46. and s<turn+19. and front.x>15.):returning=false
 var line_speed=lerpf(.72,1.64,along)
 if returning:line_speed=-10.6
 elif s<32.:line_speed=4.8
 var drive=stroke*line_speed-steer*4.6
 # With W held, D can angle the approach without paddling backwards
 # against the peel. A/D on their own still reposition along the reef.
 if pump>0. and not returning:drive=clampf(drive,stroke*.88,4.8)
 if not returning and s>=boat.x and s<boat.x+7.5 and absf(u-boat.y)<6.:
  drive=maxf(drive,stroke*3.6)
 # Let the next wave reach the board before we run out of reef.
 if pump>0. and not returning:drive=minf(drive,maxf(0.,remaining-45.))
 speed=move_toward(speed,drive,dt*(14. if returning or speed< -1. else 9.2))
 s=clampf(s+speed*dt,5.,spot.length-5.)
 var heading=atan2(paddle_speed,speed) if absf(speed)+absf(paddle_speed)>.45 else .91
 if not falling:yaw=lerp_angle(yaw,heading,1.-exp(-dt*4.3))
 update_wave()
 if falling or returning or recovery>0. or stroke_hold<=0. or front.w==caught_id:return
 if s<22. or speed<-.25 or Vector2(s,u).distance_squared_to(boat)<7.3*7.3:return
 if s<boat.x and boat.x-s<27. and absf(boat.y)<7.:return
 if front.x<LAST_STROKE or front.x>17.5 or wave.y<spot.height*.405:return
 if cross_wave< -3.8 or cross_wave>.95:return
 phase=Phase.RIDING
 caught_id=front.w
 elapsed=0.
 # Carry the actual paddle velocity through the pop-up, with no pose,
 # position or speed snap. Water takes the load as the rider stands.
 side_speed=paddle_speed
 paddle_speed=0.
 stroke=0.
 stroke_hold=0.

func ride(dt:float,steer:float,pump:float):
 elapsed+=dt
 if takeoff>0.:
  takeoff=maxf(0.,takeoff-dt)
  if takeoff==0.:
   height=.001
   air_y=Break.floor_y(cross_wave,wave.y)+height
   launch_speed=3.64+.079*speed+.36*smoothstep(-1.,3.,cross_wave)
   vertical=launch_speed
 var airborne=height>0.
 var load=smoothstep(.08,STAND,elapsed)
 var steep=power_slope(cross_wave)
 var pressure=clampf(wave.y/spot.height,0.,1.2)
 throttle=move_toward(throttle,pump,dt*5.5)
 bank=lerpf(bank,steer,1.-exp(-dt*(3.2 if airborne else 7.6)))
 if not airborne:
  # Rail inertia outlasts the key press. Inside the useful band, release
  # to keep the chosen line. Only the two margins give a gentle nudge.
  var guard=smoothstep(2.4,4.55,-cross_wave)-smoothstep(1.45,2.95,cross_wave)
  var gravity=-.046-.21*steep+guard*(1.-absf(steer)*.85)*1.95
  var carve=bank*clampf(.345*speed,2.7,4.8)*load
  side_speed=lerpf(side_speed,carve+gravity,1.-exp(-dt*5.9))
 else:
  side_speed=move_toward(side_speed,steer*1.85,dt*2.45)
 # Slow down as the open shoulder flattens. The pocket pushes from
 # behind. Climb to store height, then convert it into down-line speed.
 var push=clampf((2.-front.x)*.25,-3.7,2.55)
 var drive=throttle*(3.3 if throttle>0. else 6.4)
 var drop=clampf(-side_speed*steep*1.28,-2.25,3.15)
 var target=front.z+push+load*(drive+drop+rail*.9+glide*2.15)
 target-=absf(bank)*.55+1.25*(1.-pressure)
 var response=lerpf(14.,8.4,load) if not airborne else .85
 speed=move_toward(speed,clampf(target,3.6,19.8),dt*response)
 s+=sqrt(maxf(0.,speed*speed-.62*side_speed*side_speed))*dt
 var previous_ridge=wave.x
 u+=side_speed*dt
 update_wave()
 if airborne:
  air_y+=vertical*dt-.5*GRAVITY*dt*dt
  vertical-=GRAVITY*dt
  height=maxf(0.,air_y-Break.floor_y(cross_wave,wave.y))
  if height<=0.:
   vertical=0.
   landing=1.
   landings+=1
   if absf(bank)<.55 and cross_wave> -3.55 and cross_wave<2.1:
    glide=maxf(glide,.55)
   else:speed*=.91
 else:
  # Water carries the fins, but a board in the air has its own trajectory.
  var drift=wave.x-previous_ridge
  u+=drift
  cross_wave+=drift
 update_line(dt)
 var predicted=cross_wave+side_speed*.35
 danger=maxf(smoothstep(1.55,HIGH,predicted),smoothstep(6.5,-LATE,-front.x))
 danger=maxf(danger,smoothstep(3.65,-LOW,-predicted))
 var lip=cross_wave>HIGH
 var closed=front.x<LATE or (cross_wave< -4.25 and wave.w>.42)
 outside=outside+dt if lip or closed else maxf(0.,outside-2.*dt)
 if height>0.:return
 if outside>.14:
  release(true,1. if lip else -1.)
 elif cross_wave<LOW or wave.y<spot.height*.29 or front.x>23.:
  release(false,0.)

func update_line(dt):
 # Linking a high trim, cutback, or tube exit returns a little momentum.
 # These are independent choices, with no gates, score or required combo.
 var contact=height<=0. and elapsed>STAND
 var trimming=contact and cross_wave>.48 and cross_wave<2.2 and absf(side_speed)<1.3
 rail=move_toward(rail,1. if trimming else 0.,dt*(1.65 if trimming else 2.8))
 if contact and cross_wave>.57 and side_speed>.3:cut_ready=true
 if cut_ready and cross_wave<-.45:
  if contact and side_speed< -2.2 and bank<-.45:glide=1.
  cut_ready=false
 # The fold in surf_profile.gdshaderinc covers the board only once it
 # pitches overhead. A fleeting brush with spray isn't a tube ride.
 tube=wave.z*smoothstep(4.6,8.,wave.y)*smoothstep(-4.65,-2.4,cross_wave)
 tube*=1.-smoothstep(1.75,2.8,cross_wave)
 if tube>.8 and contact:tube_time+=dt
 elif tube<.46:
  if tube_time>.65 and front.x>7. and contact:glide=1.
  tube_time=0.

func power_slope(x:float)->float:
 return (Break.floor_y(x+.18,wave.y)-Break.floor_y(x-.18,wave.y))/.36

func release(wipeout:bool,side:float):
 phase=Phase.FALLEN if wipeout else Phase.PADDLING
 fall_side=side
 result_time=0.
 elapsed=0.
 danger=0.
 outside=0.
 takeoff=0.
 vertical=0.
 height=0.
 landing=0.
 recovery=1.
 paddle_speed=clampf(side_speed,-3.,2.)
 side_speed=0.
 throttle=0.
 rail=0.
 cut_ready=false
 tube=0.
 tube_time=0.
 glide=0.
