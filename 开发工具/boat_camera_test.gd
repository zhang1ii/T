extends SceneTree
# godot --headless --script 开发工具/boat_camera_test.gd -- sandbox
var g
var n
var camera:Camera3D
var checks:=0
var errors:=[]

func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox"):
  push_error("Requires -- sandbox")
  quit(2)
  return
 # A headless display may create a square 64 px root. Match the real
 # framing before testing the deck and the mast against the frustum.
 if DisplayServer.get_name()=="headless":root.size=Vector2i(1600,900)
 if not root.get_visible_rect().size.is_equal_approx(Vector2(1600,900)):
  push_error("Expected 1600x900, got "+str(root.get_visible_rect()))
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(label)

func tap(code):
 var event:=InputEventKey.new()
 event.physical_keycode=code
 event.pressed=true
 g._unhandled_input(event)

func place(tern:bool,p:Vector2,course:float,t:float):
 n.stop()
 n.tern=tern
 n.moored=-1
 n.point=p
 n.course=course
 n.find_nearby()
 g.clock=t
 g.stable=false
 g.site.tern.wide_view=false
 g.voyage.reset_position()
 n.steering=true
 if tern:g.voyage.helm_view()
 else:
  g.pos=Vector2(-.581,1.98)
  g.eye=1.48
  g.pitch=-.192
 g._process(0.)

func radius()->float:
 return camera.global_position.distance_to(g.site.tern.frame.origin+Vector3.UP*1.35)

func step(speed:float,dt:float):
 # Supply the engine speed in sandbox. Never change the solved hull or camera.
 n.speed=speed
 g._process(dt)

func lenses():
 place(true,Vector2(944.,521.),0.,13.2)
 for i in 60:step(12.,1./60.)
 check(absf(radius()-8.9)<.1 and absf(camera.fov-61.)<.1,"normal lens")
 for i in 60:step(n.TERN_BOOST,1./60.)
 check(radius()>10. and camera.fov>64.,"boost pulls back and widens")
 tap(KEY_Z)
 for i in 60:step(n.TERN_BOOST,1./60.)
 check(radius()>14.5,"boost in wide chase")
 tap(KEY_P)
 var held:=camera.global_transform
 for i in 12:g._process(1./30.)
 check(held.is_equal_approx(camera.global_transform),"frozen chase does not drift")
 tap(KEY_P)
 tap(KEY_Q)
 for i in 60:g._process(1./60.)
 check(g.voyage.camera_mode and absf(camera.fov-g.voyage.lens)<.05 and radius()>13.,"photo lens")
 tap(KEY_Q)

func crossing(tern:bool,stable:bool,reverse:bool,fps:int)->Vector3:
 var spot=g.surf.sea.spots[1]
 var dir:Vector2=-spot.side if reverse else spot.side
 var speed:float=n.TERN_BOOST if tern else n.BOOST_SPEED
 place(tern,spot.at(128.,.0)-dir*speed*2.,n.angle(dir),spot.arrival(7,128.)-2.)
 if stable:tap(KEY_V)
 var clearance:=INF
 var peak:=.0
 var bank:=.0
 var swing:=.0
 var hidden:=0
 var blocked:=0
 var previous:=camera.global_basis
 for j in 4*fps:
  step(speed,1./fps)
  var eye:=camera.global_position
  clearance=minf(clearance,eye.y-g.surface_y(Vector2(eye.x,eye.z)))
  peak=maxf(peak,g.motion.heave)
  bank=maxf(bank,absf(camera.global_basis.x.y))
  var angle:=previous.get_rotation_quaternion().angle_to(camera.global_basis.get_rotation_quaternion())
  swing=maxf(swing,rad_to_deg(angle))
  previous=camera.global_basis
  if tern:
   var cabin:Vector3=g.site.tern.frame.origin+Vector3.UP*2.16
   if not camera.is_position_in_frustum(cabin):hidden+=1
   # Check the same waterline as the hull. The overhanging lip still needs
   # a rendered pass as it is not part of this single-valued height field.
   for i in range(3,10):
    var ray:=cabin.lerp(eye,i*.1)
    if ray.y<g.surface_y(Vector2(ray.x,ray.z)):
     blocked+=1
     break
 var label:="tern=%s stable=%s reverse=%s fps=%d"%[tern,stable,reverse,fps]
 print(label," crest=%.2fm clearance=%.2fm bank=%.2f° max frame rotation=%.2f° lost=%d blocked=%d"%[peak,clearance,rad_to_deg(asin(bank)),swing,hidden,blocked])
 check(peak>5. and clearance>.32,"lens clears water "+label)
 check(hidden==0 and swing*fps<250.,"hull framed and no camera cuts "+label)
 if tern:check(blocked<=fps*.25,"no sustained waterline obstruction "+label)
 check(bank<(.0001 if tern or stable else .061),"horizon "+label)
 return n.world(n.point,n.course)

func pan_angle()->float:
 var axis:=camera.global_basis.z
 return wrapf(atan2(axis.x,axis.z)-g.boat_camera.heading,-PI,PI)
func pan(reverse:bool,sign_x:float):
 var speed:float=n.TERN_BOOST if reverse else 8.
 var reef=g.surf.sea.spots[1]
 var dir:Vector2=-reef.side if reverse else reef.side
 place(true,reef.at(128.,.0)-dir*speed*2.,n.angle(dir),reef.arrival(7,128.)-2.)
 for i in 148:step(speed,1./60.)
 var start:=pan_angle()
 var worst:=.0
 for i in 45:
  var event:=InputEventMouseMotion.new()
  event.relative=Vector2(4.5*sign_x,.3)
  var angle:=pan_angle()
  var input:float=g.yaw
  g._unhandled_input(event)
  step(speed,1./60.)
  var turn:=angle_difference(input,g.yaw)
  var actual:=angle_difference(angle,pan_angle())
  worst=maxf(worst,absf(actual-turn))
 var label:="reverse=%s turn=%.1f"%[reverse,sign_x]
 print(label," initial=",rad_to_deg(start)," actual=",rad_to_deg(pan_angle())," worst=",rad_to_deg(worst))
 check(absf(start)>.27,label+" in a moving tube")
 check(worst<.0001,label+" immediate mouse pan")
 var angle:=pan_angle()
 var click:=InputEventMouseButton.new()
 click.button_index=MOUSE_BUTTON_RIGHT
 click.pressed=true
 g._unhandled_input(click)
 for i in 55:step(speed,1./60.)
 check(absf(angle_difference(angle,pan_angle()))<.0001,label+" preserve composition with zoom")
 click.pressed=false
 g._unhandled_input(click)
 tap(KEY_Q)
 for i in 60:g._process(1./60.)
 check(g.voyage.camera_mode and absf(angle_difference(angle,pan_angle()))<.0001,label+" preserve photo composition")
 tap(KEY_Q)

func run():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 n=g.nav
 camera=g.camera
 lenses()
 for tern in [false,true]:
  for reverse in [false,true]:
   var fps:=30 if reverse else 60
   var end:=crossing(tern,false,reverse,fps)
   var steady:=crossing(tern,true,reverse,fps)
   check(end.distance_to(steady)<.001,"V leaves course and travel untouched")
 for reverse in [false,true]:
  pan(reverse,-1.)
  pan(reverse,1.)
 if checks!=53:errors.append("incomplete camera checks")
 print("BOAT CAMERA ",checks," checks, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)
