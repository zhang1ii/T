extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --script 开发工具/ocean_gust.gd -- sandbox shots /absolute/output
# A/B/A at one frozen instant. Only the extra wind on the spray changes.
func shot_count()->int:
 return 3

func difference(a:Image,b:Image)->float:
 var total:=0.
 var n:=0
 for y in range(3,SIZE.y,7):
  for x in range(3,SIZE.x,7):
   var c:=a.get_pixel(x,y)-b.get_pixel(x,y)
   total+=absf(c.r)+absf(c.g)+absf(c.b)
   n+=1
 return total/(3.*n)

func shots()->void:
 g.voyage.hud.visible=false
 var reef=g.ocean.spots[1]
 place(reef.at(96.,-18.),53.81)
 g.camera.look_at_from_position(nav.world(reef.at(109.,-28.),3.5),nav.world(reef.at(136.,-2.),5.9))
 g.camera.fov=57.
 g.reflection.tick()
 var point:Vector2=reef.at(136.,0.)
 var still:float=g.surface_y(point)
 var images:=[]
 for label in ["before","wind","restored"]:
  if label=="wind":
   g.ocean.weather.set_field(&"gust",point,89.,reef.line*15.,Vector2.ZERO)
  elif label=="restored":
   g.ocean.weather.remove(&"gust")
  g.surf.sea.update(g.sea_center())
  for j in 26:await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if img==null or img.get_size()!=SIZE or img.save_png(output.path_join(label+".png"))!=OK:
   errors.append("Cannot read "+label)
   return
  if g.surface_y(point)!=still:errors.append("wind changed waterline")
  images.append(img)
  results[label]=state()
 var displacement:=difference(images[0],images[1])
 var residual:=difference(images[0],images[2])
 results.wind.mean_change=displacement
 results.restored.mean_change=residual
 print("GUST mean RGB difference ",displacement," restored ",residual)
 if displacement<.001 or displacement<residual*2.:errors.append("missing or stale wind on spray")
