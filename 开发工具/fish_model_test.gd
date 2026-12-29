extends SceneTree
const Fish=preload("res://fish_model.gd")
const Book=preload("res://fish_book.gd")
var errors=[]
var checks=0
func check(ok,label):
 checks+=1
 if not ok:errors.append(label)
func _initialize():call_deferred("run")
func run():
 var fish=Fish.new()
 root.add_child(fish)
 print("Shapes ",fish.forms.keys()," • clips ",fish.motion.get_animation_list())
 check(fish.skeleton.get_bone_count()==7,"seven weighted bones")
 check(fish.forms.size()==Book.KEYS.size(),"a model per species")
 var fan=fish.skeleton.find_bone("Fan")
 for clip in ["Glide","Thrash","Breath"]:
  fish.animate(clip,.36)
  var start=fish.skeleton.get_bone_pose_rotation(fan)
  fish.animate(clip,.18)
  check(start.angle_to(fish.skeleton.get_bone_pose_rotation(fan))>.009,"tail moves "+clip)
 for id in fish.forms:
  var i=Book.KEYS.find(id)
  check(i>=0,id+" stable key")
  if i<0:continue
  fish.select(i)
  var obj=fish.specimen
  var box=obj.mesh.get_aabb()
  check(obj.skin!=null and obj.get_node(obj.skeleton)==fish.skeleton,id+" skeleton path")
  check(absf(box.size.x-1.)<.019 and absf(box.get_center().x)<.012,id+" metre "+str(box))
  check(obj.mesh.get_surface_count()==4,id+" surfaces")
  var required=Mesh.ARRAY_FORMAT_VERTEX|Mesh.ARRAY_FORMAT_NORMAL|Mesh.ARRAY_FORMAT_BONES|Mesh.ARRAY_FORMAT_WEIGHTS|Mesh.ARRAY_FORMAT_COLOR|Mesh.ARRAY_FORMAT_TEX_UV
  for j in obj.mesh.get_surface_count():
   check(obj.mesh.surface_get_format(j)&required==required,id+" normals, pigment, UVs and skin")
   check(obj.get_active_material(j).get_shader_parameter("part")>=0,id+" surface tag")
  check(fish.forms.values().filter(func(o):return o.visible).size()==1,id+" only selected mesh")
  fish.select(i,true)
  check(obj.get_active_material(0).get_shader_parameter("silhouette"),id+" unknown")
 print("FISH RIG ",checks," checks, ",errors.size()," issues ",errors)
 await process_frame
 fish.queue_free()
 await process_frame
 quit(errors.size())
