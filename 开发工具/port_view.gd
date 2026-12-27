extends SceneTree
var g
var n
var v
var folder
func _initialize():call_deferred("start")
func frames(k):
 for j in k:await process_frame
func snap(k,delay=17):
 await frames(delay)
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
 g.set_sun(true)
 g.pos=Vector2(.1,-6.228)
 g.pitch=.0
 g.yaw=.0
 await snap("sunset")
 g.leave_scene()
