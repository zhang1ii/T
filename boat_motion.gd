extends RefCounted
# Driven after Pilot.tick at <= 1/60 s. The engine owns speed and turn.
# Waves act on the same world point/course through a separate velocity.
const Pilot=preload("res://pilot.gd")
const Ocean=preload("res://ocean_swell.gd")
const GRAVITY=9.81
const LOOK_AHEAD=.075  # s, shorter than a quarter heave cycle for both hulls

# Probe coordinates are (starboard, forward), in metres at the waterline.
# Pairs at bow, beam and stern, plus the keel under the centre of mass.
class Hull:
 var sites:=PackedVector2Array()
 var draft:=.34
 var response:=1.      # Effective area per unit mass, relative to the raft
 var lift_hz:=1.78
 var rock_hz:=1.44
 var yaw_response:=.38
 var roll_limit:=.48
 var pitch_limit:=.56
 var trim:=.023
 var pitch_arm:=0.
 var roll_arm:=0.
 func _init(tern:bool):
  if tern:
   sites=PackedVector2Array([Vector2(-.48,2.45),Vector2(.48,2.45),Vector2(-.98,0.),
    Vector2(.98,0.),Vector2(-.84,-2.45),Vector2(.84,-2.45),Vector2.ZERO])
   draft=.54
   response=.61
   lift_hz=1.37
   rock_hz=1.02
   yaw_response=.26
   roll_limit=.34
   pitch_limit=.42
   trim=.068
  else:
   sites=PackedVector2Array([Vector2(-1.51,2.14),Vector2(1.51,2.14),Vector2(-1.62,0.),
    Vector2(1.62,0.),Vector2(-1.51,-2.14),Vector2(1.51,-2.14),Vector2.ZERO])
  for site in sites:
   pitch_arm+=site.y*site.y
   roll_arm+=site.x*site.x

var raft:=Hull.new(false)
var tern:=Hull.new(true)
var hull:=raft
var probes:=hull.sites
var heights:=PackedFloat32Array()
var contacts:=PackedFloat32Array()
var water:=Ocean.State.new()

var heave:=0.
var pitch:=0.
var roll:=0.
var vertical:=0.
var pitch_rate:=0.
var roll_rate:=0.
var yaw_rate:=0.
var drift:=Vector2.ZERO
var grade:=0.
var keel_grade:=0.
var projected:=1.
var velocity:=Vector2.ZERO
var relative_velocity:=Vector2.ZERO
var impact:=0.
var side_hit:=0.
var contact:=1.
var last_point:=Vector2.INF
var last_time:=-INF
var last_berth:=-1

func _init():
 heights.resize(probes.size())
 contacts.resize(probes.size())

func sync(nav:Pilot,ocean:Ocean,time:float):
 _solve(nav,ocean,time,0.,true,true)

func step(nav:Pilot,ocean:Ocean,time:float,dt:float,anchored:bool):
 var reset:=last_point.distance_squared_to(nav.point)>1. or last_berth!=nav.moored or (hull==tern)!=nav.tern
 reset=reset or absf(time-last_time-dt)>.001
 if dt<=0.:
  if reset or last_point!=nav.point:sync(nav,ocean,time)
  return
 _solve(nav,ocean,time,dt,anchored or nav.moored>=0,reset)

func _restore(nav:Pilot):
 hull=tern if nav.tern else raft
 probes=hull.sites
 grade=0.
 keel_grade=0.
 projected=1.
 heave=0.
 pitch=0.
 roll=0.
 vertical=0.
 pitch_rate=0.
 roll_rate=0.
 impact=0.
 side_hit=0.

func _solve(nav:Pilot,ocean:Ocean,time:float,dt:float,fixed:bool,reset:bool):
 if reset:_restore(nav)
 if reset or fixed:
  drift=Vector2.ZERO
  yaw_rate=0.
 var bow:=nav.forward()
 var side:=Vector2(-bow.y,bow.x)
 # The fitted grade sees the face before the keel reaches it. The steeper
 # local normal catches short, folding shoulders between bow and stern.
 # Keep the slow following-sea push. At speed a steep descent diverts
 # thrust down the slope, and a heeled hull has more lateral drag.
 var direction:=signf(nav.speed)
 var climb:=maxf(0.,maxf(grade*direction,.75*keel_grade*direction)-.08)
 var descent:=maxf(0.,maxf(-grade*direction,-.48*keel_grade*direction)-.18)
 descent*=smoothstep(6.,16.,absf(nav.speed))
 var heel:=smoothstep(12.,22.,absf(nav.speed))*sin(roll)
 var projection:=cos(pitch)/sqrt(1.+2.7*climb*climb+descent*descent+5.*heel*heel)
 # Entry can brake sharply. Let speed recover more gradually after the lip.
 projected=projection if reset else clampf(projection,projected-dt*8.,projected+dt*3.7)
 var loss:Vector2=bow*nav.speed*(1.-projected)
 velocity=bow*nav.speed+drift-loss
 var centre:Vector2=nav.point+(drift-loss)*dt
 var current:=Vector2.ZERO
 var wet_arm:=Vector2.ZERO
 var shear:=.0
 var mean:=.0
 var incline:=.0
 var bank:=.0
 var rising:=.0
 var wet:=.0
 var support:=-INF
 var support_rate:=.0
 var predicted:=-INF
 var slam:=.0
 var slap:=.0
 var flow:=Vector2.ZERO
 var force:=Vector2.ZERO
 var torque:=.0
 var sin_pitch:=sin(pitch)
 var sin_roll:=sin(roll)*cos(pitch)
 # Follow the physical tips on a banked hull while sampling the central
 # keel vertically below the reference point used by the scene.
 var attitude:=Basis.from_euler(Vector3(pitch,0.,roll))
 for i in probes.size():
  var site:Vector2=probes[i]
  var arm:=Vector2.ZERO
  if site!=Vector2.ZERO:
   var tip:=attitude*Vector3(site.x,-hull.draft,-site.y)
   arm=side*tip.x-bow*tip.z
  ocean.sample(centre+arm,time,water)
  var h:=water.height
  heights[i]=h
  # The symmetric probe layout makes the three columns of the fitted
  # plane orthogonal. The two moments give its pitch and roll directly.
  mean+=h
  incline+=h*site.y
  bank+=h*site.x
  var depth:=h-heave-site.x*sin_roll-site.y*sin_pitch
  var load:=smoothstep(-hull.draft,.05,depth)
  contacts[i]=1. if reset else load
  wet+=load
  var normal:=Vector2(water.normal.x,water.normal.z)
  var local_speed:Vector2=velocity+Vector2(arm.y,-arm.x)*(nav.turn+yaw_rate)
  # Encounter velocity dH/dt = partial_t H + v dot grad H.
  var rise:=water.velocity.y-normal.dot(local_speed)/maxf(.37,water.normal.y)
  rising+=clampf(rise,-32.,32.)
  var at_site:=rise-pitch_rate*site.y-roll_rate*site.x
  var closing:=at_site-vertical
  if depth>support:
   support=depth
   support_rate=clampf(at_site,-28.,28.)
  # Anticipate only a rapidly closing face. Reuse the encounter velocity
  # rather than querying another set of future surface positions.
  predicted=maxf(predicted,depth+clampf(at_site,0.,28.)*LOOK_AHEAD)
  var hit:=smoothstep(2.6,10.,closing)*load
  slam=maxf(slam,hit)
  var beam:=-water.direction.dot(side)*water.breaking*load
  if absf(beam)>absf(slap):slap=beam
  var v:=Vector2(water.velocity.x,water.velocity.z)
  flow+=v
  # Drag towards the orbital flow; additional downhill pressure and
  # momentum from the tumbling lip. A breaking head sea costs more speed.
  var approach:=maxf(.0,-local_speed.dot(water.direction))
  var push:=normal*(6.1+hit*8.)+water.direction*water.breaking*(7.4+.4*approach)
  # Form drag on a steep face grows with the square of entry speed.
  push+=normal*(.08*approach*approach*hit)
  var pressure:=((v-water.current).limit_length(7.)*1.35+push)*load
  force+=pressure
  current+=water.current*load
  wet_arm+=arm*load
  shear-=arm.cross(water.current)*load
  # Lateral resistance is centred slightly aft of the wave pressure.
  torque-=(arm+bow*.32).cross(pressure)
 var share:=1./probes.size()
 mean*=share
 flow*=share
 var last_contact:=contact
 contact=wet*share
 var mooring:=.14 if nav.moored>=0 else 1.
 var power:=clampf(nav.speed/(nav.TERN_BOOST if nav.tern else nav.BOOST_SPEED),0.,1.)
 var slope:=1.-.22*power
 grade=incline/hull.pitch_arm
 keel_grade=-Vector2(water.normal.x,water.normal.z).dot(bow)/maxf(.13,water.normal.y)
 var target_pitch:=atan(grade)*slope+hull.trim*power*power
 var target_roll:=atan(bank/hull.roll_arm)*slope-clampf(nav.speed*nav.turn*.0045,-.075,.075)
 target_pitch=clampf(target_pitch,-hull.pitch_limit,hull.pitch_limit)*mooring
 target_roll=clampf(target_roll,-hull.roll_limit,hull.roll_limit)*mooring
 # Keep support under the keel on a narrow crest. An immersed end of
 # the hull contributes extra lift when its angular travel runs out.
 var crest:=heave+maxf(support,predicted-.55)
 var bias:=.56*smoothstep(.3,1.6,crest-mean)
 var level:=maxf(mean,heights[-1]-.3*hull.draft)
 level=lerpf(level,maxf(level,crest-.66),bias)
 # At the pitch stop transfer the load to heave as the bow crosses
 # the crest. Do not add another impulse on the rising face.
 var bow_stop:=smoothstep(.78,1.,pitch/hull.pitch_limit)*(1.-smoothstep(.0,8.,support_rate))
 level=lerpf(level,maxf(level,heave+support-hull.draft),bow_stop)*mooring
 if reset:
  heave=level
  pitch=target_pitch
  roll=target_roll
  contact=1.
 else:
  var follow:=lerpf(.61,.96,smoothstep(.2,2.,absf(rising*share)))
  var rate:=lerpf(rising*share,support_rate,bias*.69)*mooring*follow
  _float(dt,level,rate,heights[-1]*mooring,target_pitch,target_roll,last_contact)
  impact=maxf(slam,impact*exp(-6.2*dt))
  side_hit*=exp(-7.*dt)
  if absf(slap)>absf(side_hit):side_hit=slap
 if not fixed:
  # Take the moment of local current minus the wet-area weighted mean.
  # Uniform flow translates the boat, while a vortex also steers it.
  if wet>.001:torque+=1.8*(shear+wet_arm.cross(current)/wet)
  _move(nav,dt,bow,side,loss,force*share,current*share,torque)
  # A collision can also redirect the motor leg. Report the combined
  # displacement without feeding roundoff back into the next step.
  if nav.boundary and not reset:velocity=(nav.point-last_point)/dt
 relative_velocity=velocity-flow
 last_time=time
 last_point=nav.point
 last_berth=nav.moored

func _float(dt:float,level:float,rate:float,keel:float,target_pitch:float,target_roll:float,last_contact:float):
 # Damped springs in the moving water frame, with faster response under
 # deep immersion. The low-load side retains momentum over the crest.
 var lift:=TAU*hull.lift_hz+7.*smoothstep(.1,.9,absf(level-heave))
 var accel:=(lift*(level-heave)+1.59*(rate-vertical))*lift
 # Average wet area across the release step. Once clear, the retreating
 # surface cannot pull the hull down faster than gravity. Limit wet
 # entrainment by the available drop, allowing existing momentum to persist.
 var wet:=smoothstep(.0,.09,.5*(contact+last_contact))
 if accel< -GRAVITY:accel=lerpf(-GRAVITY,accel,wet)
 var fall_speed:=sqrt(2.*GRAVITY*maxf(3.,water.strength))
 vertical=maxf(vertical+accel*dt,minf(vertical-GRAVITY*dt,-fall_speed))
 heave+=dt*vertical
 # A narrow high crest can outrun the spring: enforce the keel contact
 # limit on the rising side and release it immediately on the downslope.
 heave=maxf(heave,keel-hull.draft*.84)
 var rock:=TAU*hull.rock_hz+2.5*smoothstep(.2,1.,absf(grade))
 pitch_rate+=((target_pitch-pitch)*rock-1.56*pitch_rate)*rock*dt
 roll_rate+=((target_roll-roll)*rock-1.56*roll_rate)*rock*dt
 pitch+=pitch_rate*dt
 roll+=roll_rate*dt

func _move(nav:Pilot,dt:float,bow:Vector2,side:Vector2,loss:Vector2,force:Vector2,current:Vector2,torque:float):
 # Navigation can counter-steer close to a waypoint. Still allow a wave
 # to push the hull, even under power. Keep wave drift out of engine RPM.
 var assist:=.0
 if nav.cruise and not nav.route.is_empty():
  assist=1.-smoothstep(1.,13.,nav.point.distance_to(nav.route[0]))
 drift+=(force*hull.response+current*1.45+side*current.dot(side)*.59)*dt
 var ahead:=drift.dot(bow)*exp(-(1.45+assist*6.)*dt)
 var across:=drift.dot(side)*exp(-(2.04+assist*8.)*dt)
 drift=(bow*ahead+side*across).limit_length(8.+.23*absf(nav.speed))
 yaw_rate+=hull.yaw_response*torque*hull.response/(hull.pitch_arm+hull.roll_arm)*dt
 yaw_rate=clampf(yaw_rate*exp(-(2.72+assist*5.)*dt),-.42,.42)
 nav.course=wrapf(nav.course+yaw_rate*dt,-PI,PI)
 var delta:=(drift-loss)*dt
 var moved:=nav.displace(delta)
 if nav.boundary and moved.length()+.0005<delta.length():
  drift=(moved/dt+loss).limit_length(drift.length())
 velocity=bow*nav.speed+drift-loss
