extends RefCounted
# Board coordinates are fixed to the reef, not to a course or a particular wave.
const Break=preload("res://surf_break.gd")
enum Phase { PADDLING, RIDING, FALLEN }
const GRAVITY=9.81
const CROUCH=.13
const HIGH=3.04
const LOW=-5.3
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
var cross_wave=0.
var paddle_speed=0.
var recovery=0.
var boat=Vector2(INF,INF)

func enter(reef,point_:Vector2,t:float,hull=Vector2.INF):
 spot=reef
 if hull.is_finite():boat=spot.local(hull)
 var q=spot.local(point_)
 s=q.x
 u=q.y
 clock=t
 wave=spot.sample(s,t)
 cross_wave=u-wave.x
 yaw=.91

func point()->Vector2:
 return spot.at(s,u)

func pop()->bool:
 if phase!=Phase.RIDING or elapsed<.68 or height>0. or jump_hold>0. or speed<4.:return false
 jump_hold=1.36
 takeoff=CROUCH
 return true

func tick(dt:float,steer:float,pump:float):
 # Integrate across a moving face in small steps, even at low frame rates.
 var steps=maxi(1,ceili(dt*100.))
 for j in steps:_advance(dt/steps,steer,pump)

func _advance(dt:float,steer:float,pump:float):
 clock+=dt
 age+=dt
 landing=move_toward(landing,0.,dt*1.96)
 jump_hold=maxf(0.,jump_hold-dt)
 recovery=maxf(0.,recovery-dt)
 var last_u=u
 if phase==Phase.RIDING:
  ride(dt,steer,pump)
 else:
  paddle(dt,steer,pump)
 # Keep the nose and fins clear of the anchored hull even when paddling back.
 var off=Vector2(s,u)-boat
 if off.length_squared()<4.6*4.6:
  var edge=boat+off.normalized()*4.6
  s=edge.x
  u=edge.y
 wave=spot.sample(s,clock)
 cross_wave=u-wave.x
 if phase==Phase.RIDING:
  var turn=atan2((u-last_u)/dt,maxf(4.,speed))
  yaw=lerp_angle(yaw,turn,1.-exp(-dt*9.))

func paddle(dt:float,steer:float,pump:float):
 var falling=phase==Phase.FALLEN
 if falling:
  result_time+=dt
  if result_time>=1.34:
   phase=Phase.PADDLING
   result_time=0.
   fall_side=0.
   recovery=.56
   bank=0.
  steer=0.
  pump=0.
 bank=move_toward(bank,steer*.27,dt*2.8)
 # Paddle towards the next unbroken face. The current pushes a waiting
 # board away from the wall before it can drift through the overhang.
 var front=spot.phase(s,clock)
 var open=front> -11. and front<28. and wave.y>spot.height*.53 and s<spot.length-48.
 var aim=wave.x-.91 if open else -.9
 var across=clampf((aim-u)*2.,-3.,4.8)*maxf(0.,pump)+minf(0.,pump)*3.8
 if falling:across=clampf(-1.4-u,-4.2,2.3)
 if wave.y>2. and cross_wave>-.18:
  across=minf(across,-1.65-2.6*maxf(0.,cross_wave))
 if u< -21.:across=maxf(across,clampf(-22.-u,-3.8,4.))
 if u>2.:across=minf(across,clampf(3.-u,-4.,4.))
 paddle_speed=move_toward(paddle_speed,across,dt*10.)
 u+=paddle_speed*dt
 var line_speed=1.8 if open else .53
 if s>spot.length-48.:line_speed=-5.2
 elif s<31.:line_speed=4.3
 speed=move_toward(speed,-steer*4.7+maxf(0.,pump)*line_speed,dt*8.)
 s+=speed*dt
 if s<5. or s>spot.length-5.:
  s=clampf(s,5.,spot.length-5.)
  speed=0.
 var heading=atan2(paddle_speed,speed) if absf(speed)+absf(paddle_speed)>.45 else .91
 if not falling:yaw=lerp_angle(yaw,heading,1.-exp(-dt*4.3))
 if not falling and recovery<=0. and pump>0. and open and cross_wave>=-3.35 and cross_wave<1.7:
  phase=Phase.RIDING
  elapsed=0.
  speed=maxf(4.35,speed)
  side_speed=.0
  paddle_speed=.0

func ride(dt:float,steer:float,pump:float):
 elapsed+=dt
 var front=spot.phase(s,clock)
 var floor_level=Break.floor_y(cross_wave,wave.y)
 if takeoff>0.:
  takeoff=maxf(0.,takeoff-dt)
  if takeoff==0.:
   height=.001
   air_y=floor_level+height
   launch_speed=3.65+.074*speed+.39*smoothstep(-1.,3.,cross_wave)
   vertical=launch_speed
 var airborne=height>0.
 var pressure=clampf(wave.y/spot.height,0.,1.)
 var trim=clampf(-front*.18,-2.8,1.55)+.47*sin(.14*s-.55*clock)
 var target_speed=spot.speed+trim+(2.1 if pump>0. else 5.8)*pump
 target_speed-=absf(bank)*.65+side_speed*.31+2.7*(1.-pressure)
 speed=move_toward(speed,clampf(target_speed,3.6,18.),dt*(.64 if airborne else 7.8))
 bank=lerpf(bank,steer,1.-exp(-dt*(3. if airborne else 8.2)))
 if not airborne:
  # A cut back down the face turns height into speed. Release the rail
  # to trim, or keep cutting out until the swell passes under the board.
  var gravity=-.27-.32*power_slope(cross_wave)
  if steer==0.:gravity+=clampf((-cross_wave-.11)*.94,-2.4,2.4)
  var carve=bank*clampf(.36*speed,2.35,4.55)
  side_speed=lerpf(side_speed,carve+gravity,1.-exp(-dt*6.5))
 else:
  side_speed+=steer*dt*.72
 s+=sqrt(maxf(4.,speed*speed-.66*side_speed*side_speed))*dt
 var next=spot.sample(s,clock)
 var next_cross=cross_wave+side_speed*dt
 u=next.x+next_cross
 if airborne:
  air_y+=vertical*dt-.5*GRAVITY*dt*dt
  vertical-=GRAVITY*dt
  height=maxf(0.,air_y-Break.floor_y(next_cross,next.y))
  if height<=0.:
   vertical=0.
   landing=1.
   landings+=1
 var predicted=next_cross+side_speed*.26
 danger=maxf(smoothstep(1.17,HIGH,predicted),smoothstep(9.,18.,-front))
 if not airborne and (next_cross>HIGH or front< -18. or (next_cross< -4.1 and next.w>.26)):
  release(true,1. if next_cross>HIGH else -1.)
 elif not airborne and (next_cross<LOW or next.y<spot.height*.30 or front>34.):
  release(false,0.)

func power_slope(x:float)->float:
 return (Break.floor_y(x+.18,wave.y)-Break.floor_y(x-.18,wave.y))/.36

func release(wipeout:bool,side:float):
 phase=Phase.FALLEN if wipeout else Phase.PADDLING
 fall_side=side
 result_time=0.
 elapsed=0.
 danger=0.
 takeoff=0.
 vertical=0.
 height=0.
 landing=0.
 recovery=1.
 paddle_speed=clampf(side_speed,-3.,2.)
 side_speed=0.
