extends Node3D
# Launch from the side of the boat. The reef, waves and boat stay in the world.
const Ride=preload("res://surf_run.gd")
const Rig=preload("res://surf_rig.gd")
const Spray=preload("res://surf_effects.gd")
const Sea=preload("res://surf_sea.gd")
const SPLASH=preload("res://assets/breach.wav")
const HANDOFF=1.04
var g
var v
var sea=Sea.new()
var run
var active=false
var rig
var effects
var keys={}
var orbit=0.
var elevation=0.
var lens_offset=0.
var follow=1.
var looking=false
var camera_y=0.
var chase=0.
var prior_fov=65.
var frozen_fov=65.
var surf_sound=AudioStreamPlayer.new()
var spray_sound=AudioStreamPlayer.new()
var wind=AudioStreamPlayer.new()
var start_view=Transform3D.IDENTITY
var waiting_board
var spot

func setup(host):
 g=host
 v=g.voyage
 add_child(sea)
 sea.setup(g)
 for sound in [surf_sound,spray_sound,wind]:add_child(sound)
 wind.volume_db=-60.
 surf_sound.stream=g.WASH
 spray_sound.stream=SPLASH
 surf_sound.volume_db=-24.

func init_kit():
 if rig:return
 rig=Rig.new()
 add_child(rig)
 rig.setup(g)
 rig.visible=false
 effects=Spray.new()
 add_child(effects)
 effects.setup(g,self)
 effects.visible=false
 waiting_board=rig.deck.duplicate()
 add_child(waiting_board)

func board_point(reef):
 # Launch clear of the bow, wheel and cabin. If the boat is already on
 # the face, put the board on the low side, alongside the next shoulder.
 var n=g.nav
 var u=reef.local(n.point).y
 var best=-INF
 var offset=reef.line
 for a in [-1.15,-.83,-.52,-.27,0.,.32,.65,.97,1.31]:
  var dir=reef.line.rotated(a)
  var across=dir.dot(reef.side)
  var alignment=dir.dot(n.forward())
  if alignment>.55:continue
  var score=.16*dir.dot(reef.line)+.38*across-absf(alignment)-.36*alignment
  score-=maxf(.0,u+4.95*across+4.8)*.75
  if score>best:
   best=score
   offset=dir
 return n.point+offset*4.95

func face_board(reef):
 var n=g.nav
 var eye=n.point+g.pos.rotated(-n.course)
 g.yaw=angle_difference(n.course,n.angle(board_point(reef)-eye))
 g.pitch=-.23

# Move the ocean's detail grid with the camera transition, keeping the
# same world-space crests and contact points through the hand-off.
func sea_center()->Vector2:
 return g.nav.point.lerp(run.point(),smoothstep(0.,HANDOFF,run.age))

func on_deck():
 spot=sea.nearby(g.nav.point) if g.nav.moored<0 and not g.nav.steering else null
 if not spot:
  if waiting_board:waiting_board.visible=false
  return
 init_kit()
 var p=board_point(spot)
 waiting_board.visible=true
 waiting_board.transform=board_frame(p,.91,0.,0.,0.)

func begin():
 if active or g.nav.moored>=0 or g.nav.steering or g.sitting or g.changing_seat:return
 if v.panel or v.camera_mode or v.in_talk or v.fishing.phase or v.taking:return
 spot=sea.nearby(g.nav.point)
 if not spot:return
 init_kit()
 start_view=g.camera.global_transform
 prior_fov=g.camera.fov
 g.body.visible=false
 g.planks.stop()
 g.vel=Vector2.ZERO
 g.zoom=false
 g.paused_motion=false
 g.low=false
 v.first=0.
 v.remain=0.
 v.kit.root.visible=false
 v.kit.lift=0.
 v.kit.showing=0.
 v.kit.pull(0)
 g.nav.anchored=true
 active=true
 waiting_board.visible=false
 rig.visible=true
 effects.visible=true
 run=Ride.new()
 run.enter(spot,board_point(spot),g.clock,g.nav.point)
 g.sea_mat.set_shader_parameter("surfing",true)
 cancel_input()
 chase=0.
 orbit=1.06
 elevation=.0
 follow=1.
 lens_offset=0.
 effects.reset()
 position_board(0.,true)
 effects.tick(0.)
 sound_state()

func leave():
 if not active:return
 active=false
 cancel_input()
 g.paused_motion=false
 rig.visible=false
 effects.visible=false
 effects.reset()
 g.body.visible=not g.nav.aboard_tern()
 g.camera.fov=prior_fov
 g.sea_mat.set_shader_parameter("surfing",false)
 g.sea_mat.set_shader_parameter("board_trail",null)
 v.reset_position()
 if g.nav.aboard_tern():g.yaw=.0
 g.site.refresh()
 hush()
 on_deck()

func hush():
 for a in [spray_sound,surf_sound,wind]:a.stop()
func sound_state():
 if not active:return
 if g.quiet or g.muted:
  hush()
  return
 # A paused stream reports playing=false. Resume its playhead before
 # testing it so freezing a ride for a photo never restarts the loop.
 var paused=g.paused_motion or v.panel!=0
 for a in [surf_sound,spray_sound,wind]:a.stream_paused=paused
 if paused:return
 if not surf_sound.playing:surf_sound.play(1.37)
 # Reuse the ocean wind recording, with independent speed and gain.
 if not wind.stream:wind.stream=load("res://assets/wind.wav")
 if not wind.playing:wind.play()
 var riding=run.phase==Ride.Phase.RIDING
 var rush=smoothstep(3.,17.,run.speed) if riding else .0
 var cutting=(.68*rush+.32*absf(run.bank)+.15*run.carve+.11*run.hand_drag)*(1.-smoothstep(.0,.26,run.height)) if riding else .0
 var nearby=run.wave.z*smoothstep(1.,12.,run.wave.y)
 surf_sound.pitch_scale=.87+cutting*.52-run.tube*.17
 surf_sound.volume_db=minf(-8.,-21.+cutting*10.+nearby*4.+run.tube*2.)
 wind.pitch_scale=.76+.55*rush+.09*run.grab
 wind.volume_db=minf(-16.,-53.+30.*rush+run.glide*2.+minf(1.,run.height)*3.-4.*run.tube+.32*absf(run.spin_rate))
func splash(strength):
 effects.splash(strength)
 if g.muted or g.quiet:return
 spray_sound.pitch_scale=1.5-.31*strength
 spray_sound.volume_db=-14.+strength*4.5
 spray_sound.play()

func cancel_input():
 keys.clear()
 looking=false
 # A buffered stroke must not catch a wave after a pause or focus loss.
 if run:run.stroke_hold=0.
func move_camera(event):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
  looking=event.pressed
 if g.paused_motion and event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:lens_offset=maxf(-44.,lens_offset-4.)
  if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:lens_offset=minf(15.,lens_offset+4.)
 if event is InputEventMouseMotion and looking:
  orbit=wrapf(orbit+event.relative.x*.005,-PI,PI)
  elevation=clampf(elevation+event.relative.y*.005,-1.1,3.7)
  if g.paused_motion:follow=maxf(0.,follow-event.relative.length()*.014)
func key(k,down):
 if not down:
  keys.erase(k)
  return
 match k:
  KEY_ESCAPE:v.show(v.PAUSE)
  KEY_H,KEY_F1:v.show(v.HELP)
  KEY_R:v.transition("surf_back")
  KEY_F2:v.hidden=not v.hidden
  KEY_T:v.sunset()
  KEY_V:g.stable=not g.stable
  KEY_Q:
   if v.flash<=.0:v.capture(spot.NAMES[spot.index]+"冲浪",false,false,false)
  KEY_P:
   g.paused_motion=not g.paused_motion
   frozen_fov=g.camera.fov
   lens_offset=0.
   cancel_input()
  KEY_SPACE:
   if not g.paused_motion:run.pop()
  KEY_A,KEY_D,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SHIFT,KEY_E:
   if not g.paused_motion:keys[k]=true
func held(a,b):
 return float(keys.has(a) or keys.has(b))
func tick_motion(dt):
 if dt<=0.:return
 var steering=held(KEY_D,KEY_RIGHT)-held(KEY_A,KEY_LEFT)
 var power=held(KEY_W,KEY_UP)-held(KEY_S,KEY_DOWN)
 var landings=run.landings
 var before=run.phase
 var spill=run.result_time
 run.tick(dt,steering,power,keys.has(KEY_SHIFT),keys.has(KEY_E))
 if landings!=run.landings and run.phase!=Ride.Phase.FALLEN:
  splash(.73+.39*absf(run.bank)+.16*smoothstep(10.,18.,run.speed)+.24*(1.-run.landing_quality))
 if run.phase==Ride.Phase.FALLEN and spill<.25 and run.result_time>=.25:splash(1.83)
 if before==Ride.Phase.FALLEN and run.phase==Ride.Phase.PADDLING:splash(.65)
func render(dt):
 position_board(dt)
 effects.tick(dt)
 sound_state()

func position_board(dt,snap=false):
 var frame=board_frame(run.point(),run.yaw,run.bank,run.height,run.vertical,run.spin)
 var blend=1. if snap else 1.-exp(-dt*21.)
 rig.basis=rig.basis.slerp(frame.basis,blend).orthonormalized()
 rig.position=frame.origin
 rig.pose(run,dt,snap)
 follow_wave(dt,snap)

# The floating prop and the ridden board rest on the very same contact patch.
func board_frame(p:Vector2,yaw:float,bank:float,lift:float,vertical:float,spin:=0.)->Transform3D:
 var squash=smoothstep(.0,.63,lift)
 var air_pitch=clampf(vertical*.062,-.22,.294)
 # At lift-off the board clears the contact patch. Ease back onto the
 # surface beneath the rotated nose and tail on the way down.
 var level=1.-squash
 var deck_height:float=g.surface_y(p)
 var bow:=0.
 var tilt:=0.
 if level>0.:
  var face=spot.line.rotated(yaw+spin)
  var right=Vector2(-face.y,face.x)
  var front=g.surface_y(p+face*.96)
  var rear=g.surface_y(p-face*.96)
  var left=g.surface_y(p-right*.35)
  var upper=g.surface_y(p+right*.35)
  bow=atan2(front-rear,1.92)
  tilt=clampf(atan2(upper-left,.7)-bank*.28,-.71,.81)
  deck_height=maxf(deck_height,lerpf(deck_height,(front+rear)*.5,.91*level))
 var attitude=spot.axes*Basis.from_euler(Vector3(bow*level+.038+air_pitch,-yaw-spin,tilt*level-.23*bank*squash))
 return Transform3D(attitude,g.nav.world(p,deck_height+.017+lift))

func follow_wave(dt,snap):
 var riding=run.phase==Ride.Phase.RIDING
 # Watch the set arrive from the side. Ease into the line rather than
 # whipping around on a catch, a fall or the release of free look.
 if dt>0.:
  var target=1. if riding else .65*smoothstep(-10.,-1.5,run.u)
  if run.phase==Ride.Phase.FALLEN:target=.83
  chase=lerpf(chase,target,1.-exp(-dt*(2.5 if riding else 1.75)))
 if not looking and dt>0.:
  var desired=lerpf(1.48,.23-run.bank*.09,chase)
  var turn=angle_difference(orbit,desired)*(1.-exp(-dt*3.75))
  orbit+=clampf(turn,-1.84*dt,1.84*dt)
  elevation=lerpf(elevation,.0,1.-exp(-dt*3.17))
 if dt>0.:
  follow=lerpf(follow,.0 if looking else 1.,1.-exp(-dt*5.))
 var base=rig.position-Vector3.UP*run.height
 var side=spot.axes.x
 var direction=-spot.axes.z
 var boom=-(direction*cos(orbit)+side*sin(orbit))
 var dist=lerpf(5.84,6.63,chase)
 var start=run.point()
 var end=start+Vector2(boom.x,boom.z)*dist
 var gap=Geometry2D.get_closest_point_to_segment(g.nav.point,start,end).distance_to(g.nav.point)
 var close=1.-smoothstep(2.95,4.95,gap)
 dist=lerpf(dist,clampf(start.distance_to(g.nav.point)-3.2,2.,dist),close)
 var cam=base+boom*dist
 var target_y=base.y+lerpf(2.34,1.55,chase)+elevation+run.height*.35+close*.58
 camera_y=target_y if snap or (looking and dt<=0.) else lerpf(camera_y,target_y,1.-exp(-dt*(5.7 if g.stable else 8.4)))
 cam.y=maxf(camera_y,g.surface_y(Vector2(cam.x,cam.z))+.58)
 # In a barrel the lens must remain below the roof and on the open side
 # of the wall, including when orbiting a frozen jump.
 var local=spot.local(Vector2(cam.x,cam.z))
 var wave=spot.sample(local.x,g.clock)
 if wave.y>1.:
  var across=local.y-wave.x
  var cover=smoothstep(1.,4.5,wave.y)*smoothstep(-5.,-3.,run.cross_wave)
  var pull=smoothstep(.4,.95,chase) if across<0. else 1.
  cam+=side*(clampf(across,-4.38,2.7)-across)*cover*pull
  cam.y=maxf(camera_y,g.surface_y(Vector2(cam.x,cam.z))+.55)
 if (cam-base).dot(side)>.32:
  var contact=rig.position.y+.12
  for j in range(2,8):
   var u=j*.125
   var check=run.point().lerp(Vector2(cam.x,cam.z),u)
   cam.y=maxf(cam.y,contact+(g.surface_y(check)+.45*u-contact)/u)
 var focus=base+Vector3.UP*(lerpf(1.48,2.07,chase)+run.height*.51)
 focus+=direction*lerpf(-.5,1.46,chase)+side*(.42+run.side_speed*.114)
 var aim=(rig.position+Vector3.UP*.72).lerp(focus,follow)
 var view=Transform3D(Basis.IDENTITY,cam).looking_at(aim,Vector3.UP)
 g.camera.global_transform=start_view.interpolate_with(view,smoothstep(0.,HANDOFF,run.age))
 var rush=smoothstep(4.,18.,run.speed)
 var goal=65.+(1.6 if g.stable else 6.3)*rush
 if riding and not g.stable:
  goal+=1.55*smoothstep(.0,1.7,run.height)-.8*run.charge+.55*run.carve
 if g.paused_motion:g.camera.fov=clampf(frozen_fov+lens_offset,20.,88.)
 elif snap:g.camera.fov=prior_fov
 else:g.camera.fov=lerpf(g.camera.fov,goal,1.-exp(-dt*4.3))
