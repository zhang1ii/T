extends RefCounted
# Position the lens after solving the hull. No camera settings feed back into motion.
enum View { RAFT, STERN, CHASE }
const Break=preload("res://surf_break.gd")
# Masthead, stern corners and bow rail in the pilot boat's sailing frame.
const MARKS=[Vector3(0.,4.02,-.46),Vector3(-1.14,.35,2.64),Vector3(1.14,.35,2.64),Vector3(0.,1.41,-3.39)]

var mode := -1
var point := Vector2.ZERO
var time := -1.
var level := .0
var tilt := Vector3.ZERO
var heading := .0
var distance := 8.9
var clearance := .0
var elevation := .0
var lift_angle := .0
var pull := .0
var offset := .0
var look := Vector2.ZERO
var free_look := .0
var tube := .0
var roof := .0
var arm_y := -INF

# The sea can be held still while the player looks around. Don't let filters
# creep in a frozen frame or drag the previous shot through a change of vessel.
func advance(g,view:int,y:float,dt:float)->float:
 var step:=clampf(g.clock-time,.0,dt)
 if mode!=view or point.distance_squared_to(g.nav.point)>9. or absf(g.clock-time)>.1:
  mode=view
  level=y
  tilt=Vector3.ZERO
  heading=g.nav.course
  clearance=.0
  lift_angle=.0
  pull=.0
  offset=.0
  look=Vector2(g.yaw,g.pitch)
  free_look=.0
  tube=.0
  roof=.0
  arm_y=-INF
  elevation=.0
  distance=.0
  step=dt
 point=g.nav.point
 time=g.clock
 return step

func deck(g,eye:Vector3,follow:float,dt:float):
 var step:=advance(g,View.STERN if g.nav.tern else View.RAFT,eye.y,dt)
 var target:Vector3=g.bob.get_euler()*follow
 target.x=clampf(target.x,-.085,.085)
 target.z=clampf(target.z,-.055,.055)
 tilt=tilt.lerp(target,1.-exp(-step*10.))
 if g.stable or follow==.0:tilt=Vector3.ZERO
 if g.nav.moored<0:
  # Follow the heave, retaining enough headroom over the wheel even on impact.
  var dip:float=.0 if g.stable or g.voyage.camera_mode else .047*g.motion.impact
  level=lerpf(level,eye.y-dip,1.-exp(-step*(5.5 if g.stable else 12.)))
  level=clampf(level,eye.y-.11,eye.y+.19)
  var floor_y:float=g.surface_y(Vector2(eye.x,eye.z))+.37
  clearance=maxf(floor_y-level,clearance*exp(-step*8.))
  eye.y=level+clearance
 else:
  level=eye.y
  clearance=.0
 g.camera.global_position=eye
 g.camera.global_basis=Basis(Vector3.UP,g.nav.course)*Basis.from_euler(tilt)*Basis.from_euler(Vector3(g.pitch,g.yaw,0.))

# The buoyancy surface deliberately omits the roof. Use the same column
# as barrel_section(k = 4.25) to find the rolling lip. Only the two
# render slots can be relevant, regardless of the number of distant reefs.
func pocket(g,arm:Vector2,step:float):
 var glance:=.0
 var compression:=.0
 var cover:=.0
 for spot:Break in g.surf.sea.assigned:
  if not spot:continue
  var q:=spot.local(g.nav.point)
  if absf(q.y)>34. or q.x<.0 or q.x>spot.length:continue
  var w:=spot.sample(q.x,g.clock)
  var u:=q.y-w.x
  var lip:=lerpf(7.9,-.94,w.z)-6.32*sin(w.z*1.63)
  var approaching:=1.-smoothstep(-.36,.36,arm.dot(spot.side))
  var priority:=smoothstep(.38,.95,w.z)*smoothstep(3.,9.,w.y)
  var head:=smoothstep(lip-10.,lip+1.,u)*(1.-smoothstep(5.,12.,u))
  var tail:=smoothstep(lip-15.,lip-3.,u)*(1.-smoothstep(8.,19.,u))
  var crossing:=priority*lerpf(tail,head,approaching)
  # Aim toward the open end as the curtain falls. At speed the bow
  # clears the lip quickly, but a following sea can still cover the stern.
  if crossing>compression:
   var speed:=smoothstep(9.,18.,absf(g.nav.speed))
   var plunging:=smoothstep(.46,.97,w.z)*(1.-smoothstep(.08,.5,absf(g.yaw)))
   var turn:=lerpf(.86,-.924,approaching)
   glance=crossing*plunging*lerpf(turn,.54*maxf(.0,1.-2.*approaching),speed)
  compression=maxf(compression,crossing)
  var inside:=1.-lerpf(smoothstep(-.8,3.8,u),smoothstep(3.93,4.9,u),approaching)
  cover=maxf(cover,crossing*inside*lerpf(.84,1.,approaching))
 # Never steer against the mouse or pan through a photograph. Resume
 # gradually from the current angle once the player releases the view.
 var next:=Vector2(g.yaw,g.pitch)
 free_look=.55 if look!=next or g.zoom or g.voyage.camera_mode else maxf(.0,free_look-step)
 look=next
 if free_look<=0.:
  var rate:=.87 if g.stable else 1.04
  offset=move_toward(offset,lerpf(offset,glance,1.-exp(-step*6.)),step*rate)
 tube=lerpf(tube,compression,1.-exp(-step*12.))
 roof=lerpf(roof,cover,1.-exp(-step*17.))

# While shortening the arm, frame the mast and stern together. The deck
# may tilt well beyond the camera's own orbit on the shoulder of a breaker.
func frame_angle(g,eye:Vector3,axis:Vector3)->float:
 var frame:Transform3D=g.site.tern.frame
 var back:=Vector3(axis.x,.0,axis.z).normalized()
 var low:=INF
 var high:=-INF
 for mark in MARKS:
  var ray:Vector3=eye-frame*mark
  var angle:=atan2(ray.y,ray.dot(back))
  low=minf(low,angle)
  high=maxf(high,angle)
 return (high+low)*.5

func chase(g,origin:Vector3,wide:bool,dt:float)->float:
 var step:=advance(g,View.CHASE,origin.y,dt)
 var rush:=smoothstep(15.86,g.nav.TERN_BOOST,absf(g.nav.speed))*(.45 if g.stable else 1.)
 var target:float=(13.6 if wide else 8.9)+1.64*rush
 distance=target if distance<=0. else lerpf(distance,target,1.-exp(-step*8.))
 heading=lerp_angle(heading,g.nav.course,1.-exp(-step*(8. if g.stable else 13.)))
 level=lerpf(level,origin.y,1.-exp(-step*(4.8 if g.stable else 7.5)))
 level=clampf(level,origin.y-.51,origin.y+.86)
 var orbit:=Basis.from_euler(Vector3(clampf(g.pitch,-1.08,-.12),heading+g.yaw,0.))
 var focus:=origin+Vector3.UP*1.35
 var lag:=Vector3.UP*(level-origin.y)
 pocket(g,Vector2(orbit.z.x,orbit.z.z),step)
 if absf(offset)>.00001:orbit=Basis(Vector3.UP,offset)*orbit
 var reach:=lerpf(distance,7.1-.55*absf(offset),tube)
 var eye:=focus+(orbit.z*reach+lag).normalized()*reach
 # Shader-displaced water has no collider for SpringArm3D. Probe the sightline
 # to the wheelhouse, rising immediately but releasing slowly after a crest.
 var start:=Vector2(origin.x,origin.z)
 var end:=Vector2(eye.x,eye.z)
 var cabin:=focus.y+1.1
 var required:=-INF
 var highest:=origin.y
 var minimum:=.0
 for i in range(1,5):
  var u:=i*.25
  var water:float=g.surface_y(start.lerp(end,u))+.65
  highest=maxf(highest,water)
  minimum=water
  var lift:float=cabin+(water-cabin)/u
  required=maxf(required,lift if i==4 else minf(lift,eye.y+17.))
 # A slow boat may spend several seconds in the pocket. Bring the arm
 # forward when an intervening wall would completely mask the wheelhouse.
 var block:=smoothstep(1.,8.,required-eye.y)*(1.-smoothstep(8.,22.,g.nav.speed))
 pull=lerpf(pull,block,1.-exp(-step*6.))
 eye=eye.lerp(focus,.29*pull*(1.-tube))
 var lead:=highest+reach*(.9-.27*pull)*smoothstep(1.4,10.,highest)
 var goal:=maxf(required,lead)
 elevation=lerpf(elevation,goal,1.-exp(-step*(12. if goal>elevation else 4.)))
 elevation=maxf(elevation,highest)
 var aim:=focus+lag-orbit.z*1.5+Vector3.UP*1.04
 var arm:=Vector2(eye.x-aim.x,eye.z-aim.z).length()
 var horizon:=atan2(eye.y-aim.y,arm)
 # The arm passes beneath the lip, then rises to follow the crest.
 # A high manual orbit still looks down from above. Keep the lens clear
 # of the water even if the lower face rises faster than the hull.
 if pull>.01:minimum=g.surface_y(Vector2(eye.x,eye.z))+.65
 var duck:=roof*(1.-smoothstep(.38,.84,orbit.z.y))
 eye.y=lerpf(maxf(eye.y,elevation),origin.y+.86,duck)
 if tube>.01 and is_finite(arm_y):eye.y=clampf(eye.y,arm_y-step*39.,arm_y+step*69.)
 eye.y=maxf(eye.y,minimum)
 arm_y=eye.y
 # Only smooth the change imposed by passing water. Mouse look is immediate.
 var correction:=atan2(eye.y-aim.y,arm)-horizon
 var grip:=maxf(smoothstep(.08,.57,tube),.48*smoothstep(.13,.36,absf(g.motion.pitch)))
 if grip>0.:
  correction=lerpf(correction,frame_angle(g,eye,orbit.z)-horizon,grip)
 var previous:=lift_angle
 var gain:=lerpf(7.,19.,grip) if g.stable else lerpf(11.,24.,grip)
 lift_angle=lerpf(lift_angle,correction,1.-exp(-step*gain))
 var limit:=lerpf(minf(.26 if g.stable else .18,deg_to_rad(g.camera.fov)*.22),.042,grip)
 lift_angle=clampf(lift_angle,correction-limit,correction+limit)
 lift_angle=move_toward(previous,lift_angle,(2.8 if g.stable else 3.1)*step)
 g.camera.global_position=eye
 g.camera.global_basis=Basis.from_euler(Vector3(-horizon-lift_angle,heading+g.yaw+offset,0.))
 return 61.+4.5*rush
