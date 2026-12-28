extends Node3D
# Launch from the side of the boat. The reef, waves and boat stay in the world.
const Ride=preload("res://surf_run.gd")
const Rig=preload("res://surf_rig.gd")
const Spray=preload("res://surf_effects.gd")
const Sea=preload("res://surf_sea.gd")
const SPLASH=preload("res://assets/breach.wav")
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
var prior_fov=65.
var surf_sound=AudioStreamPlayer.new()
var spray_sound=AudioStreamPlayer.new()
var start_view=Transform3D.IDENTITY
var waiting_board
var spot

func setup(host):
 g=host
 v=g.voyage
 add_child(sea)
 sea.setup(g)
 for sound in [surf_sound,spray_sound]:add_child(sound)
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

func on_deck():
 spot=sea.nearby(g.nav.point) if g.nav.moored<0 and not g.nav.steering else null
 if not spot:
  if waiting_board:waiting_board.visible=false
  return
 init_kit()
 var p=board_point(spot)
 var heading=spot.line.rotated(.91)
 var slope=g.surface_y(p+heading)-g.surface_y(p-heading)
 waiting_board.visible=true
 waiting_board.position=g.nav.world(p,g.surface_y(p)+.014)
 waiting_board.basis=spot.axes*Basis.from_euler(Vector3(atan2(slope,2.),-.91,.055*sin(g.clock*1.3)))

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
 active=true
 waiting_board.visible=false
 rig.visible=true
 effects.visible=true
 run=Ride.new()
 run.enter(spot,board_point(spot),g.clock,g.nav.point)
 g.sea_mat.set_shader_parameter("surfing",true)
 cancel_input()
 orbit=.56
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
 for a in [spray_sound,surf_sound]:a.stop()
func sound_state():
 if not active:return
 if g.quiet or g.muted:
  hush()
  return
 if not surf_sound.playing:surf_sound.play(1.37)
 for a in [surf_sound,spray_sound]:a.stream_paused=g.paused_motion or v.panel!=0
 var cutting=run.phase==Ride.Phase.RIDING and run.height<.12
 var rush=minf(1.,run.speed*.08+absf(run.bank)*.42) if cutting else .0
 var barrel=run.wave.z*smoothstep(1.,9.,run.wave.y)
 surf_sound.pitch_scale=.85+rush*.49-barrel*.19
 surf_sound.volume_db=-21.+rush*10.+barrel*5.
func splash(strength):
 effects.splash(strength)
 if g.muted or g.quiet:return
 spray_sound.pitch_scale=1.5-.31*strength
 spray_sound.volume_db=-14.+strength*4.5
 spray_sound.play()

func cancel_input():
 keys.clear()
 looking=false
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
   cancel_input()
  KEY_SPACE:
   if not g.paused_motion:run.pop()
  KEY_A,KEY_D,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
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
 run.tick(dt,steering,power)
 if landings!=run.landings:splash(.86)
 if run.phase==Ride.Phase.FALLEN and spill<.25 and run.result_time>=.25:splash(1.83)
 if before==Ride.Phase.FALLEN and run.phase==Ride.Phase.PADDLING:splash(.65)
func render(dt):
 position_board(dt)
 effects.tick(dt)
 sound_state()

func position_board(dt,snap=false):
 var p=run.point()
 var axes=spot.axes
 var face=spot.line.rotated(run.yaw)
 var right=Vector2(-face.y,face.x)
 var front=g.surface_y(p+face*.96)
 var rear=g.surface_y(p-face*.96)
 var left=g.surface_y(p-right*.35)
 var upper=g.surface_y(p+right*.35)
 var center=g.surface_y(p)
 var slope=atan2(upper-left,.7)
 var bow=atan2(front-rear,1.92)
 var tilt=clampf(slope-run.bank*.22,-.69,.81)
 var squash=smoothstep(.0,.63,run.height)
 var air_pitch=clampf(run.vertical*.062,-.22,.294)
 var basis=axes*Basis.from_euler(Vector3(bow+.038+air_pitch,-run.yaw,tilt-.16*run.bank*squash))
 var blend=1. if snap else 1.-exp(-dt*21.)
 rig.basis=rig.basis.slerp(basis,blend).orthonormalized()
 var deck_height=maxf(center,lerpf(center,(front+rear)*.5,.91))
 rig.position=g.nav.world(p,deck_height+.017+run.height)
 rig.pose(run,dt,snap)
 follow_wave(dt,snap)

func follow_wave(dt,snap):
 var riding=run.phase==Ride.Phase.RIDING
 if not looking and dt>0.:
  var desired=.23-run.bank*.075 if riding else .31
  orbit=lerp_angle(orbit,desired,1.-exp(-dt*3.3))
  elevation=lerpf(elevation,.0,1.-exp(-dt*3.17))
 if dt>0.:
  follow=lerpf(follow,.0 if looking else 1.,1.-exp(-dt*5.))
  lens_offset=move_toward(lens_offset,0.,dt*72.)
 var base=rig.position-Vector3.UP*run.height
 var side=spot.axes.x
 var direction=-spot.axes.z
 var dist=6.55
 var cam=base-(direction*cos(orbit)+side*sin(orbit))*dist
 var target_y=base.y+1.48+elevation+run.height*.35
 camera_y=target_y if snap or (looking and dt<=0.) else lerpf(camera_y,target_y,1.-exp(-dt*(5.7 if g.stable else 8.4)))
 cam.y=maxf(camera_y,g.surface_y(Vector2(cam.x,cam.z))+.58)
 # In a barrel the lens must remain below the roof and on the open side
 # of the wall, including when orbiting a frozen jump.
 var local=spot.local(Vector2(cam.x,cam.z))
 var wave=spot.sample(local.x,g.clock)
 if wave.y>2. and (riding or run.cross_wave> -4.4):
  var across=local.y-wave.x
  var limit=clampf(across,-4.38,2.7)
  cam+=side*(limit-across)
  cam.y=maxf(camera_y,g.surface_y(Vector2(cam.x,cam.z))+.55)
 if (cam-base).dot(side)>.32:
  var contact=rig.position.y+.12
  for j in range(2,8):
   var u=j*.125
   var check=run.point().lerp(Vector2(cam.x,cam.z),u)
   cam.y=maxf(cam.y,contact+(g.surface_y(check)+.45*u-contact)/u)
 var focus=base+Vector3.UP*(2.07+run.height*.51)+direction*1.46+side*(.42+run.side_speed*.114)
 var aim=(rig.position+Vector3.UP*.72).lerp(focus,follow)
 var view=Transform3D(Basis.IDENTITY,cam).looking_at(aim,Vector3.UP)
 g.camera.global_transform=start_view.interpolate_with(view,smoothstep(0.,.73,run.age))
 var goal=(64.5+minf(1.,run.speed/13.)*5.)+lens_offset
 g.camera.fov=goal if snap or g.paused_motion else lerpf(g.camera.fov,goal,1.-exp(-dt*6.))
