extends RefCounted
# Along the reef in metres, then across the moving face. Positive cross is up the wave.
enum Phase { READY, RIDING, FALLEN, FINISHED }
const START=Vector2(-103.,56.)
const LINE=Vector2(.857492926,-.514495755)
const RIGHT=Vector2(.514495755,.857492926)
const LENGTH=220.
const GATES=[Vector2(24.,.0),Vector2(54.,-2.76),Vector2(86.,1.66),Vector2(117.,-2.87),Vector2(149.,1.77),Vector2(182.,-2.63)]
const WIDTH=2.03
const HIGH=4.52
const LOW=-6.36
const GRAVITY=9.81
const CROUCH=.13
var phase=Phase.READY
var distance=0.
var cross_wave=0.
var speed=0.
var side_speed=0.
var bank=0.
var age=0.
var elapsed=0.
var height=0.
var vertical=0.
var air_time=0.
var takeoff=0.
var launch_speed=0.
var landing=0.
var jump_hold=0.
var passes=0
var next_gate=0
var flags=0
var chain=0
var bonus=0
var boost=0.
var result_time=0.
var message=""
var message_left=0.
var danger=0.
var fall_side=0.
var landings=0

# The same functions displace the vertices in water.gdshader.
func drift():
 return -.83*minf(elapsed,29.)-.24*maxf(0.,elapsed-29.)
func ridge(s):
 return drift()+.72*sin(.087*s-.47*age)+.26*sin(.177*s+.21*age)
func at(s,u):
 return START+LINE*s+RIGHT*(ridge(s)+u)
func point():
 return at(distance,cross_wave)
func swell(p:Vector2):
 var s=(p-START).dot(LINE)
 var u=(p-START).dot(RIGHT)-ridge(s)
 var q=(u-4.43)/ (3.91 if u<4.43 else 7.62)
 var peak=3.54+.43*sin(.105*s-.69*age)+.23*sin(.258*s-.42*age)
 return peak*exp(-q*q)-.24*exp(-.069*(u+3.35)*(u+3.35))
func score():
 return roundi(distance)+bonus
func label(value):
 message=value
 message_left=1.32
func launch():
 if phase!=Phase.READY:return
 phase=Phase.RIDING
 speed=5.4
func pop():
 if phase!=Phase.RIDING or height>0. or jump_hold>0. or speed<4.:return false
 jump_hold=1.36
 air_time=0.
 takeoff=CROUCH
 return true
func tick(delta,steer,pump):
 # Small substeps keep buoy crossings, landings and wipeouts independent of FPS.
 var steps=maxi(1,ceili(delta*100.))
 for j in steps:_advance(delta/float(steps),steer,pump)
func _advance(dt,steer,pump):
 age+=dt
 message_left=maxf(0.,message_left-dt)
 landing=move_toward(landing,0.,dt*1.96)
 jump_hold=maxf(0.,jump_hold-dt)
 boost=move_toward(boost,0.,dt)
 if phase==Phase.READY:return
 if phase!=Phase.RIDING:
  result_time+=dt
  takeoff=0.
  if height>0.:
   height=maxf(0.,height+vertical*dt-.5*GRAVITY*dt*dt)
   vertical=vertical-GRAVITY*dt if height>0. else .0
  bank=move_toward(bank,.0,dt*2.46)
  side_speed=move_toward(side_speed,.0,dt*11.)
  return
 elapsed+=dt
 var old=distance
 var old_cross=cross_wave
 if takeoff>0.:
  takeoff=maxf(0.,takeoff-dt)
  if takeoff==0.:
   height=.001
   launch_speed=3.53+.077*speed+.39*smoothstep(-1.,3.2,cross_wave)
   vertical=launch_speed
 var airborne=height>0.
 var edge=absf(cross_wave+.77)
 var pocket=1.-smoothstep(1.,5.,edge)
 var power=7.35+1.42*pocket+3.34*pump+1.58*minf(1.,boost)
 power-=absf(bank)*.87+side_speed*.096
 speed=move_toward(speed,clampf(power,4.2,14.),dt*(.6 if airborne else 5.7))
 if not airborne:
  bank=lerpf(bank,steer,1.-exp(-dt*(6.4 if bank*steer>0. else 9.1)))
  # Rail pressure turns the board. Releasing it lets the board trim along the face.
  var trim=-.103-.24*sin(.098*distance-.319*age)
  if steer==0.:trim-=signf(cross_wave+.83)*smoothstep(3.5,5.27,edge)*.94
  var carve=bank*clampf(.58*speed,3.57,6.35)
  side_speed=lerpf(side_speed,carve+trim,1.-exp(-dt*(5.3 if side_speed*steer>0. else 9.3)))
 else:
  bank=lerpf(bank,steer,1.-exp(-dt*3.1))
  side_speed+=steer*dt*.88
 distance=minf(LENGTH,distance+sqrt(maxf(4.,speed*speed-.63*side_speed*side_speed))*dt)
 cross_wave+=side_speed*dt
 if airborne:
  air_time+=dt
  height+=vertical*dt-.5*GRAVITY*dt*dt
  vertical-=GRAVITY*dt
  if height<=0.:
   height=0.
   vertical=0.
   landing=1.
   landings+=1
   if absf(cross_wave+.88)<4.55:
    bonus+=30
    label("稳稳落板   +30")
 if next_gate<GATES.size() and distance>=GATES[next_gate].x:
  var mark=GATES[next_gate]
  var u=lerpf(old_cross,cross_wave,inverse_lerp(old,distance,mark.x))
  if absf(mark.y-u)<=WIDTH:
   passes+=1
   flags|=1<<next_gate
   chain+=1
   var reward=100+25*(chain-1)
   bonus+=reward
   boost=1.64
   label(("连续穿旗 ×%d" % chain if chain>1 else "穿过旗门")+"   +%d" % reward)
  else:
   chain=0
   label("错过一组旗门")
  next_gate+=1
 var danger_at=HIGH if cross_wave>0. else -LOW
 danger=smoothstep(danger_at-2.23,danger_at,absf(cross_wave+side_speed*.285))
 if cross_wave>=HIGH or cross_wave<=LOW:
  phase=Phase.FALLEN
  fall_side=signf(cross_wave)
  message_left=0.
 elif distance>=LENGTH:
  phase=Phase.FINISHED
  bonus+=250
  message_left=0.
