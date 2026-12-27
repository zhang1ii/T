extends SceneTree
var g
var n
var v
var folder
var errors=[]
var max_step=0.
func _initialize():call_deferred("start")
func frames(num):
 for j in num:await process_frame
func snap(k,delay=8):
 if DisplayServer.get_name()=="headless":return
 await frames(delay)
 await RenderingServer.frame_post_draw
 var img=root.get_texture().get_image()
 img.resize(1024,576,Image.INTERPOLATE_LANCZOS)
 img.save_png(folder.path_join(k+".png"))
func camera(yaw,pitch):
 g.yaw=yaw
 g.pitch=pitch
 g.vel=Vector2.ZERO
 for _i in 6:g._process(.05)
func move_to(point):
 var p=Vector2(point.x,-point.y)
 g.yaw=n.angle(p-g.pos)
 var dist=g.pos.distance_to(p)
 var j=0
 while dist>.048 and j<800:
  var from=g.pos
  g.vel=g.pos.direction_to(p)*(minf(2.26,dist/.0333333)+.28666)
  g._process(.0333333)
  var dh=abs(n.dock_height(g.pos)-n.dock_height(from))
  if dh>max_step:max_step=dh
  if dh>.093:
   errors.append(["height",from,g.pos,dh])
  if from.distance_to(g.pos)<.001:
   errors.append(["blocked",g.pos,p])
   g.pos=p
   return
  dist=g.pos.distance_to(p)
  j+=1
 if j>=800:errors.append(["stuck",g.pos,p])
func to_room(x,y):
 move_to(n.STUDIO+Vector2(x,y).rotated(n.STUDIO_ANGLE))
func atelier():
 to_room(1.043,-4.571)
 camera(n.STUDIO_ANGLE,.021)
 await snap("entry")
 to_room(1.043,-3.747)
 camera(n.STUDIO_ANGLE,-.266)
 await snap("steps")
 to_room(1.043,-3.128)
 if n.on_sand(g.pos):errors.append("no wood at door")
 camera(n.STUDIO_ANGLE+.281,-.098)
 await snap("workshop")
 to_room(1.043,-1.371)
 camera(n.STUDIO_ANGLE+.878,-.186)
 await snap("timber")
 to_room(1.074,.34)
 camera(n.STUDIO_ANGLE-.05,-.094)
 await snap("prints")
 to_room(1.035,1.049)
 camera(n.STUDIO_ANGLE+2.715,-.118)
 await snap("seaview")
 to_room(-.812,1.076)
 camera(n.STUDIO_ANGLE-2.887,-.331)
 await snap("plane")
 to_room(1.087,1.071)
 to_room(1.081,-1.024)
 to_room(-1.025,-1.277)
 camera(n.STUDIO_ANGLE-3.094,-.283)
 await snap("sill")
 g.set_sun(true)
 camera(n.STUDIO_ANGLE-.689,-.083)
 await snap("eveningRoom")
 g.set_sun(false)
 to_room(1.021,-1.178)
 to_room(1.021,-4.588)
 if not n.on_sand(g.pos):errors.append("no sand below stairs")
func start():
 folder=OS.get_cmdline_user_args()[-1]
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.stable=true
 n=g.nav
 v=g.voyage
 n.moor(0)
 g.site.refresh()
 camera(0.,-.109)
 print("beach index cells: ",n.beach_cells.size())
 move_to(Vector2(.082,10.))
 move_to(Vector2(.611,16.3))
 camera(0.,-.126)
 await snap("street")
 move_to(Vector2(.611,24.844))
 camera(-1.22,-.13)
 await snap("lane2")
 move_to(Vector2(5.47,24.844))
 move_to(Vector2(5.49,20.103))
 camera(-1.87,-.098)
 await snap("cove")
 move_to(Vector2(6.371,21.773))
 move_to(Vector2(9.282,22.367))
 await atelier()
 move_to(Vector2(14.075,22.46))
 move_to(Vector2(15.412,22.523))
 move_to(Vector2(15.513,20.012))
 move_to(Vector2(16.877,20.004))
 camera(.0,-.612)
 print("seat action ",v.action)
 if v.action!="strand":errors.append(["beach bench",v.action])
 v.use()
 await frames(53)
 for j in 8:g._process(.05)
 await snap("beach")
 if not g.sitting:errors.append(["didn't sit"])
 v.use()
 await frames(47)
 for j in 5:g._process(.05)
 if g.sitting:errors.append(["didn't stand"])
 move_to(Vector2(15.596,19.388))
 move_to(Vector2(14.821,18.792))
 camera(1.043,-.119)
 await snap("canoe")
 move_to(Vector2(10.994,17.832))
 camera(1.83,-.181)
 await snap("strand")
 move_to(Vector2(7.337,17.638))
 move_to(Vector2(7.043,18.374))
 move_to(Vector2(5.5,18.558))
 move_to(Vector2(5.434,16.112))
 move_to(Vector2(.37,16.069))
 move_to(Vector2(.0,7.77))
 move_to(Vector2(0.,.26))
 # Walk the same path counterclockwise, checking the opposite side of every threshold.
 for point in [Vector2(0,7.77),Vector2(.37,15.673),Vector2(5.41,15.683),Vector2(5.5,18.558),Vector2(7.043,18.374),Vector2(7.337,17.638),Vector2(10.994,17.832),Vector2(14.821,18.792),Vector2(15.596,19.388),Vector2(16.877,20.004),Vector2(15.513,20.012),Vector2(15.412,22.523),Vector2(14.075,22.46),Vector2(9.282,22.367),Vector2(6.371,21.773),Vector2(5.49,20.103),Vector2(5.47,24.844),Vector2(.611,24.844),Vector2(.611,16.3),Vector2(.082,10.),Vector2(.046,.015)]:
  move_to(point)
 print("RESULT ",errors.size()," problems, maximum step ",max_step," ",errors.slice(0,9))
 g.leave_scene()
