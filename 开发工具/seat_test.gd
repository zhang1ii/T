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
 await frames(18)
 for k in [1,2,3,4]:
  if k!=1:
   n.moor(2 if k==2 else 0)
   g.site.refresh()
  v.transition("seat",k)
  await frames(38)
  g.pitch=-1.396
  await snap("rest"+str(k),16)
  var rig=g.body
  print("seat ",k," ground ",n.dock_height(g.pos)," hip ",rig.jacket.position," knee ",rig.limbs[0].Shin.position)
  v.transition("stand")
  await frames(35)
 g.leave_scene()
