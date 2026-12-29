extends "res://开发工具/sea_benchmark.gd"
# Companion to the fixed views. Inspect the real lens, tall overhangs, deck
# clearance and a turn followed by an engine stop. No frames enter perf data.
# godot --resolution 1600x900 --script 开发工具/boat_views.gd -- sandbox shots /absolute/output

func roof_samples(img:Image) -> int:
 # The Tern's red roof and the raft's flag and lifebuoy stand out against
 # blue water. This detects a folded sheet hiding a hull even when the
 # single-valued waterline query at the bottom of a barrel is clear.
 var count:=0
 for y in range(180,730,3):
  for x in range(515,1085,3):
   var c:=img.get_pixel(x,y)
   if c.r8>115 and c.r>1.45*c.g and c.r>1.6*c.b:count+=1
 return count

func capture(label:String,eye:=Vector3.INF,aim:=Vector3.ZERO) -> void:
 var transform:Transform3D=g.camera.global_transform
 var fov:float=g.camera.fov
 var external:=eye.is_finite()
 if external:
  g.camera.look_at_from_position(eye,aim)
  g.camera.fov=66.
  g.camera.set_cull_mask_value(g.body.HEAD_LAYER,true)
 g.reflection.tick()
 for j in 14:await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(label+".png"))!=OK:
  errors.append("Capture failed "+label)
 else:
  var info:=state()
  info.exterior=external
  info.heave=g.motion.heave
  info.pitch=g.motion.pitch
  info.roll=g.motion.roll
  info.impact=g.motion.impact
  info.wake_knots=g.wake.count
  info.spray_pool=g.wake.pool.visible_instance_count
  info.black_pixels=black_pixels(img)
  if info.black_pixels>8:errors.append("%s has %d pure black pixels"%[label,info.black_pixels])
  if nav.tern and not external:
   info.roof_samples=roof_samples(img)
   if info.roof_samples<35:errors.append(label+" cabin hidden by the lip")
  if "_side_" in label:
   info.hull_samples=roof_samples(img)
   if info.hull_samples<35:errors.append(label+" hull hidden in side view")
  results[label]=info
  print("VIEW ",label," height ",info.heave," impact ",info.impact)
 g.camera.global_transform=transform
 g.camera.fov=fov
 g.camera.set_cull_mask_value(g.body.HEAD_LAYER,false)

func strike(tern:bool) -> void:
 var id:="tern" if tern else "raft"
 var reef=g.surf.sea.spots[1]
 var speed:float=nav.TERN_BOOST if tern else nav.BOOST_SPEED
 var dir:Vector2=reef.side
 place(reef.at(128.,0.)-dir*speed*2.,reef.arrival(7,128.)-2.,tern)
 nav.unmoor()
 nav.course=nav.angle(dir)
 g.motion.sync(nav,g.ocean,g.clock)
 if tern:g.voyage.helm_view()
 else:
  g.pos=Vector2(-.581,1.98)
  g.eye=1.48
  g.pitch=-.192
 for tick in range(1,195):
  # Hold the command speed. Pilot and the boat continue solving drag,
  # yaw, waves and collision response in the normal game loop.
  nav.speed=speed
  g._process(STEP)
  if tick in [75,102,114,120,126,133,142,151,186]:
   await capture(id+"_%03d"%tick)
  if tick in [114,126,142]:
   var aim:Vector3=nav.world(nav.point,g.motion.heave+.92)
   # Look along the open barrel, below the lip. The same camera offset
   # works for both vessels without changing their physics or the wave.
   var flank:Vector2=reef.line*8.5-dir*4.5
   await capture(id+"_side_%03d"%tick,aim+nav.world(flank,1.5),aim)

func turn(tern:bool) -> void:
 var id:="tern" if tern else "raft"
 place(Vector2(944.,521.),7.,tern)
 sail(Vector2.UP)
 for i in 248:g._process(STEP)
 nav.route=[nav.point+Vector2(143.,-36.)]
 for i in 61:g._process(STEP)
 var aim:Vector3=nav.world(nav.point+Vector2(-4.,4.))
 var eye:=aim+Vector3(4.,23.,12.)
 await capture(id+"_turn",eye,aim)
 nav.stop(true)
 for i in 172:g._process(STEP)
 await capture(id+"_stopped",eye,aim)
 if g.wake.count>0 or g.wake.pool.visible_instance_count>0:errors.append(id+" wake never retired")

func shots() -> void:
 g.voyage.hud.visible=false
 for tern in [false,true]:
  await strike(tern)
  await turn(tern)
