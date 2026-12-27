extends SceneTree
var g
var n
var v
var folder
func _initialize():call_deferred("start")
func frames(k):
 for j in k:await process_frame
func snap(k,delay=15):
 await frames(delay)
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 img.resize(1024,576,Image.INTERPOLATE_LANCZOS)
 print("image ",k,"  ",img.save_png(folder.path_join(k+".png")))
func start():
 folder=OS.get_cmdline_user_args()[-1]
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 n=g.nav
 v=g.voyage
 await snap("arrival",33)
 g.pitch=-1.52
 await snap("boots")
 g.pitch=-1.232
 g.low=true
 await snap("knees",41)
 g.low=false
 g.pitch=-.11
 await frames(30)
 v.show(1)
 await snap("fold",28)
 v.show(0)
 await frames(22)
 v.transition("drive")
 await snap("grip",52)
 g.pitch=-.57
 await snap("helmclose",25)
 n.autopilot()
 g.pitch=-.212
 await snap("power",64)
 g.pitch=-.527
 await snap("lever",17)
 n.cancel_cruise()
 n.speed=0.
 await frames(33)
 g.pitch=-1.43
 await snap("drivelegs")
 g.yaw=-.716
 g.pitch=-.24
 await snap("turnlook")
 v.transition("stop")
 await frames(43)
 v.transition("seat",1)
 await frames(41)
 g.pitch=-1.366
 await snap("sitdown")
 g.leave_scene()
