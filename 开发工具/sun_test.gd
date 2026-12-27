extends SceneTree
var g
var n
var v
var folder
func _initialize():call_deferred("start")
func frames(k):
 for j in k:await process_frame
func snap(k,delay=17):
 await frames(6)
 var begin=Time.get_ticks_usec()
 await frames(delay)
 var spent=(Time.get_ticks_usec()-begin)*.001/delay
 print("frame ",k," ",snappedf(spent,.1),"ms, ",int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))," submissions, ",int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)*.001),"k tris")
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 img.resize(1112,626,Image.INTERPOLATE_LANCZOS)
 print("image ",k,"  ",img.save_png(folder.path_join(k+".png"))," ",v.action)
func start():
 folder=OS.get_cmdline_user_args()[-1]
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 n=g.nav
 v=g.voyage
 await frames(30)
 g.stable=true
 n.moor(0)
 g.site.refresh()
 for deg in [123,-122,72]:
  var a=deg_to_rad(deg)
  var el=deg_to_rad(41.)
  var sun=Vector3(sin(a)*cos(el),sin(el),-cos(a)*cos(el))
  g.light.look_at(-sun)
  for m in [g.sky_mat,g.sea_mat]+g.rock_mats.values():
   m.set_shader_parameter("sun",sun)
   m.set_shader_parameter("angle",.595-a/TAU)
  g.pos=Vector2(.065,1.445)
  g.yaw=0.
  g.pitch=-.121
  await snap("solar"+str(deg))
  g.pos=Vector2(.56,-19.35)
  g.pitch=.046
  await snap("house"+str(deg))
  g.pos=Vector2(7.127,-21.76)
  g.pitch=-.152
  g.yaw=-1.582
  await snap("sea"+str(deg))
 g.leave_scene()
