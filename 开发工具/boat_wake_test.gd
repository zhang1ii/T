extends SceneTree
# Exercise the render inputs directly, without assets or a player save.
const Wake=preload("res://boat_wake.gd")
var wake:=Wake.new()
var nav=preload("res://pilot.gd").new()
var motion=preload("res://boat_motion.gd").new()
var camera:=Camera3D.new()
var sea_mat:=ShaderMaterial.new()
var clock:=3.7
var evening:=false
var checks:=0
var failures:=0

func _initialize():
 call_deferred("run")

func tex(_path):
 return PlaceholderTexture2D.new()

func check(ok:bool,label:String):
 checks+=1
 if not ok:
  failures+=1
  print("FAIL ",label)

func advance(steps:int,dt:=1./60.):
 for j in steps:
  clock+=dt
  nav.course+=nav.turn*dt
  motion.velocity=nav.forward()*nav.speed
  motion.relative_velocity=motion.velocity
  nav.point+=motion.velocity*dt
  camera.position=nav.world(nav.point,3.)
  wake.tick(dt)

func run():
 root.add_child(wake)
 root.add_child(camera)
 sea_mat.shader=load("res://water.gdshader")
 wake.setup(self)
 var uniforms:=sea_mat.shader.get_shader_uniform_list()
 var bound:=false
 for entry in uniforms:
  if entry.name=="wake_track":bound=true
 check(bound and not Wake.SPRAY.get_shader_uniform_list().is_empty(),"water includes the trail and both shaders compile")
 motion.contacts.fill(1.)
 nav.point=Vector2(12288.,-4096.)
 advance(5)
 check(not wake.count and not wake.pool.visible_instance_count,"no idle draw")
 nav.speed=19.
 advance(180)
 check(wake.count==Wake.KNOTS and wake.pool.visible_instance_count==Wake.DROPS,"bounded spray and history")
 check(sea_mat.get_shader_parameter("wake_track")==wake.track and sea_mat.get_shader_parameter("wake_nodes")==Wake.KNOTS,"water receives the archived path")
 var previous:=wake.track[0]
 nav.turn=1.1
 advance(60)
 check(wake.load_state.z>.2,"outer rail carries turn load")
 check(previous in wake.track and absf(previous.x-wake.track[0].x)>1.,"turn keeps old world points")
 var frozen:=wake.track.duplicate()
 var cursor:=wake.cursor
 evening=true
 for j in 60:wake.tick(.0)
 check(wake.track==frozen and wake.cursor==cursor and wake.dusk,"freeze plume and knots while lighting changes")
 nav.stop()
 advance(30)
 check(wake.count>0 and previous in wake.track,"foam lingers after cutting power")
 advance(121)
 check(not wake.count and not wake.pool.visible_instance_count,"wake and spray expire")
 for i in [0,2,4]:motion.contacts[i]=0.
 motion.contact=.5
 motion.side_hit=-.9
 advance(5)
 check(not wake.cursor and wake.load_state.w==.0,"no splash on an exposed rail")
 motion.side_hit=.9
 advance(1)
 check(wake.cursor>0 and wake.load_state.w>.8,"beam slap with engine off")
 motion.contacts.fill(1.)
 motion.contact=1.
 motion.side_hit=.0
 motion.impact=.92
 advance(1)
 check(wake.cursor>4 and wake.load_state.y>.9,"landing splash")
 motion.contact=.0
 motion.contacts.fill(.0)
 nav.speed=23.
 advance(60)
 check(not wake.pool.visible_instance_count and not wake.count,"airborne propeller draws no wash")
 motion.contact=1.
 motion.contacts.fill(1.)
 motion.impact=.0
 advance(60)
 nav.tern=true
 wake.tick(.0)
 check(not wake.count and not wake.pool.visible_instance_count,"ship switch clears the trail")
 advance(60)
 nav.point=Vector2.ZERO
 advance(1)
 check(wake.count==1 and absf(wake.track[0].x)<3.,"no streak across a teleport")
 camera.position=Vector3(0.,3.,120.)
 clock+=.02
 wake.tick(.02)
 check(not wake.count and not wake.pool.visible_instance_count,"no distant transparent batch")
 advance(30)
 clock=0.
 wake.tick(.0)
 check(not wake.count and not wake.pool.visible_instance_count,"time reset")
 nav.speed=.0
 motion.relative_velocity=nav.forward()*19.
 motion.velocity=Vector2.ZERO
 clock+=.02
 wake.tick(.02)
 check(wake.load_state.x>.95,"current striking an unpowered bow")
 motion.relative_velocity=Vector2.ZERO
 nav.speed=23.
 clock+=.02
 wake.tick(.02)
 check(wake.load_state.x==.0 and sea_mat.get_shader_parameter("wake_tip").w>.3,"motor wash separate from relative bow speed")
 var reference:=-1
 for fps in [20,30,60,144]:
  clock=0.
  nav.point=Vector2(200.,-129.)
  nav.speed=16.
  wake.tick(.0)
  advance(2*fps,1./fps)
  if reference<0:reference=wake.cursor
  check(absi(wake.cursor-reference)<=2 and wake.count==10,"constant emission rate at "+str(fps))
 nav.moor(0)
 advance(30)
 check(not wake.count and not wake.pool.visible_instance_count,"no permanent berth foam")
 print("BOAT WAKE ",checks," checks ",failures," failures")
 wake.free()
 camera.free()
 quit(1 if failures else 0)
