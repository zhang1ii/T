extends SceneTree
# Original prints for the workshop wall, photographed in this world using a sandbox profile.
var g
var n
func _initialize():call_deferred("start")
func frames(k):
 for j in k:await process_frame
func snap(key,eye,where,fov,dusk=false):
 g.set_sun(dusk)
 g.camera.global_position=eye
 g.camera.look_at(where)
 g.camera.fov=fov
 g.reflection.tick()
 await frames(20)
 await RenderingServer.frame_post_draw
 var picture=root.get_texture().get_image()
 picture.resize(640,360,Image.INTERPOLATE_LANCZOS)
 var path=ProjectSettings.globalize_path("res://assets/island/card_"+key+".jpg")
 print("card ",key," ",picture.save_jpg(path,.938))
func start():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 n=g.nav
 n.moor(0)
 g.site.refresh()
 await frames(41)
 g.set_process(false)
 g.voyage.hud.visible=false
 g.body.visible=false
 var home=g.site.piers[0].global_position
 var light=g.site.piers[1].global_position
 await snap("canoe",home+Vector3(6.128,1.936,-23.142),home+Vector3(12.934,.982,-20.306),39.)
 await snap("lantern",light+Vector3(-6.436,2.4,18.384),light+Vector3(.32,6.807,-7.993),39.,true)
 await snap("mana",home+Vector3(-8.377,3.581,23.653),home+Vector3(-1.922,4.41,-18.68),34.)
 await snap("coast",home+Vector3(14.448,1.533,-18.838),home+Vector3(1.791,1.383,-6.644),39.,true)
 g.leave_scene()
