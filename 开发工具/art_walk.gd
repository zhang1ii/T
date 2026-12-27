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
 print("records ",g.site.island.records)
 await snap("launch",38)
 v.show(1)
 await snap("map",30)
 v.show(0)
 n.point=Vector2(7.5,-27.1)
 g.pos=Vector2(.0,-1.621)
 g.pitch=-.066
 await snap("bay")
 n.moor(0)
 g.site.refresh()
 g.pos=Vector2(.045,.296)
 g.pitch=-.109
 await snap("pier")
 n.target=1
 v.show(1)
 await snap("course",29)
 v.show(0)
 await frames(27)
 g.pos=Vector2(.105,-5.529)
 g.pitch=.038
 await snap("dock")
 g.pos=Vector2(-1.884,-8.707)
 g.pitch=.002
 await snap("porch")
 g.pos=Vector2(.02,-9.084)
 g.pitch=.053
 await snap("lane")
 g.pos=Vector2(.552,-18.132)
 await snap("village")
 g.pos=Vector2(4.901,-7.812)
 g.yaw=-.103
 g.pitch=.075
 await snap("shop")
 g.pos=Vector2(.6,-24.29)
 g.yaw=-.13
 g.pitch=.092
 await snap("blue")
 g.yaw=-1.38
 g.pitch=-.139
 await snap("garden")
 g.pos=Vector2(5.472,-21.996)
 g.yaw=-1.528
 g.pitch=-.122
 await snap("walkout")
 g.pos=Vector2(16.71,-19.889)
 g.yaw=1.712
 g.pitch=-.127
 await snap("strand2")
 g.yaw=2.57
 g.pitch=-.11
 await snap("cove2")
 g.pos=Vector2(5.42,-18.54)
 g.yaw=2.772
 g.pitch=-.098
 await snap("home")
 g.set_sun(true)
 g.pos=Vector2(.1,-6.228)
 g.pitch=.0
 g.yaw=.0
 await snap("sunset")
 g.leave_scene()


