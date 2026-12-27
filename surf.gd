extends Node3D
# One optional ride in the same bay. The boat and its selected port stay where they were.
const Ride=preload("res://surf_run.gd")
const Rig=preload("res://surf_rig.gd")
const Spray=preload("res://surf_effects.gd")
const SPLASH=preload("res://assets/breach.wav")
const CHIME=preload("res://assets/bell.wav")
const RECORD="mana_surf_best"
var g
var v
var run=Ride.new()
var axes=Basis(Vector3(Ride.RIGHT.x,0.,Ride.RIGHT.y),Vector3.UP,-Vector3(Ride.LINE.x,0.,Ride.LINE.y))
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
var previous_pause=false
var previous_hidden=false
var record=false
var spill=false
var surf_sound=AudioStreamPlayer.new()
var spray_sound=AudioStreamPlayer.new()
var bell=AudioStreamPlayer.new()
var hint_time=0.
func setup(host):
 g=host
 v=g.voyage
 visible=false
 for sound in [surf_sound,spray_sound,bell]:add_child(sound)
 surf_sound.stream=g.WASH
 spray_sound.stream=SPLASH
 bell.stream=CHIME
 surf_sound.volume_db=-24.
 bell.volume_db=-15.
 hint_time=10.
func init_kit():
 if rig:return
 rig=Rig.new()
 add_child(rig)
 rig.setup(g)
 effects=Spray.new()
 add_child(effects)
 effects.setup(g,self)
func begin():
 init_kit()
 if not active:
  prior_fov=g.camera.fov
  previous_pause=g.paused_motion
  previous_hidden=v.hidden
  if g.nav.steering:v.reset_position()
  g.body.visible=false
  g.planks.stop()
  g.raft.visible=g.nav.moored>=0
  g.sea_mat.set_shader_parameter("surf_line",Vector4(Ride.START.x,Ride.START.y,Ride.LINE.x,Ride.LINE.y))
  g.sea_mat.set_shader_parameter("surfing",true)
  g.pod.visible=false
  g.pod.hush()
 active=true
 visible=true
 run=Ride.new()
 g.paused_motion=false
 v.hidden=false
 hint_time=0.
 v.kit.root.visible=false
 v.kit.lift=0.
 v.kit.showing=0.
 v.kit.pull(0)
 g.zoom=false
 record=false
 spill=false
 cancel_input()
 orbit=.88
 elevation=.0
 follow=1.
 lens_offset=0.
 effects.reset()
 position_board(0.,true)
 effects.tick(0.)
 sound_state()
func leave(on_deck):
 if not active:return
 active=false
 visible=false
 cancel_input()
 g.paused_motion=previous_pause
 v.hidden=previous_hidden
 g.raft.visible=true
 g.body.visible=true
 g.pod.visible=true
 g.camera.fov=prior_fov
 g.sea_mat.set_shader_parameter("surfing",false)
 g.sea_mat.set_shader_parameter("board_trail",null)
 if on_deck:v.reset_position()
 g.site.refresh()
 hush()
func hush():
 for a in [spray_sound,bell,surf_sound]:a.stop()
func sound_state():
 if not active:return
 if g.quiet or g.muted:
  hush()
  return
 if not surf_sound.playing:surf_sound.play(1.37)
 var paused=g.paused_motion or v.panel!=0
 for a in [surf_sound,spray_sound,bell]:a.stream_paused=paused
 var cutting=run.phase==Ride.Phase.RIDING and run.height<.12
 var rush=minf(1.,run.speed*.08+absf(run.bank)*.42) if cutting else .0
 surf_sound.pitch_scale=1.07+rush*.57
 surf_sound.volume_db=-22.+rush*14.
func sound(a,pitch,db):
 if g.muted or g.quiet:return
 a.pitch_scale=pitch
 a.volume_db=db
 a.play()
func best():
 return int(g.diary.bag.get(RECORD,0))
func cancel_input():
 keys.clear()
 looking=false
func move_camera(event):
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
  looking=event.pressed
 if g.paused_motion and event is InputEventMouseButton and event.pressed:
  if event.button_index==MOUSE_BUTTON_WHEEL_UP:lens_offset=maxf(-32.,lens_offset-4.)
  if event.button_index==MOUSE_BUTTON_WHEEL_DOWN:lens_offset=minf(12.,lens_offset+4.)
 if event is InputEventMouseMotion and looking:
  orbit=wrapf(orbit+event.relative.x*.005,-PI,PI)
  elevation=clampf(elevation+event.relative.y*.005,-1.1,2.91)
  if g.paused_motion:follow=maxf(0.,follow-event.relative.length()*.014)
func key(k,down):
 if not down:
  keys.erase(k)
  return
 match k:
  KEY_ESCAPE:
   cancel_input()
   v.show(v.PAUSE)
  KEY_H,KEY_F1:
   cancel_input()
   v.show(v.HELP)
  KEY_R,KEY_B:
   v.transition("surf_back",1 if k==KEY_R else 0)
  KEY_F2:v.hidden=not v.hidden
  KEY_T:v.sunset()
  KEY_V:g.stable=not g.stable
  KEY_Q:
   if v.flash<=.0:v.capture("玛纳冲浪",false,false,false)
  KEY_P:
   if run.phase==Ride.Phase.RIDING:
    g.paused_motion=not g.paused_motion
    cancel_input()
  KEY_SPACE,KEY_E,KEY_ENTER:
   if g.paused_motion:g.paused_motion=false
   elif run.phase==Ride.Phase.READY:run.launch()
   elif run.phase==Ride.Phase.RIDING:
    if k==KEY_SPACE:run.pop()
   elif run.result_time>.46:v.transition("surf")
  KEY_A,KEY_D,KEY_W,KEY_S,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN:
   if g.paused_motion:return
   if k in [KEY_W,KEY_UP] and run.phase==Ride.Phase.READY:run.launch()
   keys[k]=true
func held(a,b):
 return float(keys.has(a) or keys.has(b))
func tick_motion(dt):
 if dt<=0.:return
 var steering=held(KEY_D,KEY_RIGHT)-held(KEY_A,KEY_LEFT)
 var power=held(KEY_W,KEY_UP)-held(KEY_S,KEY_DOWN)
 var passed=run.passes
 var landings=run.landings
 var before=run.phase
 run.tick(dt,steering,power)
 if passed!=run.passes:sound(bell,1.26+run.chain*.08,-14.)
 if landings!=run.landings:
  effects.splash(.86)
  sound(spray_sound,1.25,-10.)
 if before==Ride.Phase.RIDING and run.phase!=before:
  record=run.score()>best()
  if record:
   g.diary.bag[RECORD]=run.score()
   v.save()
  if run.phase==Ride.Phase.FINISHED:sound(bell,.94,-8.)
 if run.phase==Ride.Phase.FALLEN and run.result_time>=.25 and not spill:
  spill=true
  effects.splash(1.83)
  sound(spray_sound,.91,-5.)
func render(dt):
 position_board(dt)
 effects.tick(dt)
 sound_state()
func position_board(dt,snap=false):
 var p=run.point()
 var speed=maxf(5.,run.speed)
 var yaw=atan2(run.side_speed-.83,speed)
 if run.phase==Ride.Phase.READY:yaw=-.21
 var face=Ride.LINE.rotated(yaw)
 var right=Vector2(-face.y,face.x)
 var front=g.surface_y(p+face*.96)
 var rear=g.surface_y(p-face*.96)
 var left=g.surface_y(p-right*.35)
 var upper=g.surface_y(p+right*.35)
 var center=g.surface_y(p)
 var slope=atan2(upper-left,.7)
 var bow=atan2(front-rear,1.92)
 var tilt=clampf(slope-run.bank*.25,-.66,.75)
 var squash=smoothstep(.0,.63,run.height)
 var air_pitch=clampf(run.vertical*.062,-.22,.294)
 var basis=axes*Basis.from_euler(Vector3(bow+.038+air_pitch,-yaw,tilt-.16*run.bank*squash))
 var blend=1. if snap else 1.-exp(-dt*21.)
 rig.basis=rig.basis.slerp(basis,blend).orthonormalized()
 var deck_height=maxf(center,lerpf(center,(front+rear)*.5,.91))
 rig.position=g.nav.world(p,deck_height+.017+run.height)
 rig.pose(run,dt,snap)
 # The camera follows the wave, not the board's roll. Keep the lens clear of the crest.
 if not looking and dt>0.:
  var desired=.86 if run.phase==Ride.Phase.READY else (.147-yaw*.38)
  if run.phase==Ride.Phase.FINISHED:desired=.85
  orbit=lerp_angle(orbit,desired,1.-exp(-dt*3.3))
  elevation=lerpf(elevation,.0,1.-exp(-dt*3.17))
 if dt>0.:
  follow=lerpf(follow,.0 if looking else 1.,1.-exp(-dt*5.))
  lens_offset=move_toward(lens_offset,0.,dt*72.)
 var ready=run.phase==Ride.Phase.READY
 var base=rig.position-Vector3.UP*run.height
 var side=axes.x
 var direction=-axes.z
 var dist=4.32 if ready else 4.96
 var cam=base-(direction*cos(orbit)+side*sin(orbit))*dist
 var rise=1.49 if ready else 2.27
 if run.phase==Ride.Phase.FALLEN:rise+=minf(run.result_time,1.)*.77
 var target_y=base.y+rise+elevation+run.height*.39
 camera_y=target_y if snap or (looking and dt<=0.) else lerpf(camera_y,target_y,1.-exp(-dt*(5.7 if g.stable else 8.4)))
 cam.y=maxf(camera_y,g.surface_y(Vector2(cam.x,cam.z))+.83)
 # A camera above the back of the crest can still have the wave between it
 # and the rider. Keep the whole sightline clear when orbiting over the lip.
 if (cam-base).dot(side)>.32:
  var contact=rig.position.y+.12
  for j in range(2,8):
   var u=j*.125
   var check=p.lerp(Vector2(cam.x,cam.z),u)
   cam.y=maxf(cam.y,contact+(g.surface_y(check)+.45*u-contact)/u)
 var focus=base+Vector3.UP*(.943+run.height*.51)+direction*(.12 if ready else 1.47)
 if not ready:focus+=side*(run.side_speed*.242)
 var aim=(rig.position+Vector3.UP*.676).lerp(focus,follow)
 g.camera.global_position=cam
 g.camera.look_at(aim,Vector3.UP)
 var goal=(46. if ready else 51.6+minf(1.,run.speed/13.)*6.5)+lens_offset
 g.camera.fov=goal if snap or g.paused_motion else lerpf(g.camera.fov,goal,1.-exp(-dt*6.))
