extends Node3D
# One shared rig. Each specimen has a unit nose-to-tail length.
const PACK=preload("res://assets/reef_fish.glb")
const SKIN=preload("res://fish_skin.gdshader")
const Book=preload("res://fish_book.gd")
var forms={}
var palette={}
var motion:AnimationPlayer
var skeleton:Skeleton3D
var specimen:MeshInstance3D
var index=-1
var unknown=false

func _init():
 var pack=PACK.instantiate()
 add_child(pack)
 motion=pack.find_children("*","AnimationPlayer",true,false)[0]
 motion.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 for clip in ["Glide","Breath","Thrash"]:
  motion.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
 skeleton=pack.find_children("*","Skeleton3D",true,false)[0]
 for part in pack.find_children("*","MeshInstance3D",true,false):
  forms[String(part.name)]=part
  part.visible=false
  part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  part.extra_cull_margin=.6

func select(i:int,hidden_species=false):
 if index==i and unknown==hidden_species:return
 if specimen:specimen.visible=false
 index=i
 unknown=hidden_species
 specimen=forms[Book.KEYS[i]]
 specimen.visible=true
 for j in specimen.mesh.get_surface_count():
  var key=Vector3i(i,j,int(unknown))
  if not palette.has(key):
   var material=ShaderMaterial.new()
   material.shader=SKIN
   material.set_shader_parameter("part",["Scale","Fin","Cheek","Lens"].find(specimen.mesh.surface_get_material(j).resource_name))
   material.set_shader_parameter("species",i)
   material.set_shader_parameter("silhouette",unknown)
   palette[key]=material
  specimen.set_surface_override_material(j,palette[key])

func animate(clip:String,dt:float,rate=1.):
 if motion.current_animation!=clip:motion.play(clip,.12)
 motion.advance(dt*rate)
