extends Node
# An off-screen, reflected view of the island and boats, excluding the sea and first-person rig.
const WATER_VIEW=9
var target:SubViewport
var mirror:Camera3D
var g
var env:Environment
var enabled=false
var captured:=-INF
var last_camera:=Transform3D.IDENTITY
var last_lights:=0
func invalidate():
 captured=-INF
func setup(scene):
 g=scene
 if DisplayServer.get_name()=="headless" or g.args.has("no_mirror"):return
 env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color.TRANSPARENT
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("acc6cb")
 env.ambient_light_energy=.81
 env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 target=SubViewport.new()
 target.name="ReflectedWaterfront"
 target.size=Vector2i(576,324)
 target.world_3d=g.get_world_3d()
 target.transparent_bg=true
 target.gui_disable_input=true
 target.mesh_lod_threshold=9.0
 target.positional_shadow_atlas_size=0
 target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(target)
 mirror=Camera3D.new()
 mirror.name="LagoonCamera"
 mirror.cull_mask=1<<(WATER_VIEW-1)
 mirror.environment=env
 mirror.near=.219
 mirror.far=252.
 target.add_child(mirror)
 mirror.current=true
 for node in g.site.find_children("*","VisualInstance3D",true,false):
  if node is MeshInstance3D or node is MultiMeshInstance3D:
   # Small ground cover is obscured by the shoreline in the water reflection.
   if node is MultiMeshInstance3D:
    if node.visibility_range_end>0. or node.name.begins_with("Shrub") or node.name.begins_with("Stone"):continue
   if node.name in ["Fittings","ShoreDetails","Village1","Village2","Village3","Village4","Village5"]:continue
   node.set_layer_mask_value(WATER_VIEW,true)
 g.sea_mat.set_shader_parameter("port_view",target.get_texture())
 tick()
func tick():
 if target==null:return
 var pos=g.camera.global_position
 var aim=-g.camera.global_basis.z
 var visible=false
 if aim.y<.56:
  for i in 3:
   var ctr=g.site.piers[i].global_position+Vector3(0,0,-28. if i==0 else -6.)
   var to=ctr-pos
   var radius=39. if i==0 else 8.
   if to.length()<183. and (to.length()<radius or aim.dot(to)>.28*to.length()-radius):
    visible=true
    break
 if visible!=enabled:
  enabled=visible
  g.sea_mat.set_shader_parameter("show_port",enabled)
  invalidate()
  if not enabled:target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 if not visible:return
 var width=g.get_viewport().get_visible_rect().size.aspect()
 var sz=Vector2i(clampi(roundi(324.*width),288,912),324)
 # A frozen sea may still be photographed, relit or viewed from a new angle.
 # Skip only an identical reflection, never a moving frame.
 var lights:=int(g.evening)+2*int(g.lit)+4*int(g.site.tern.spot.visible)
 if captured==g.clock and last_camera==g.camera.global_transform and mirror.fov==g.camera.fov and target.size==sz and lights==last_lights:return
 captured=g.clock
 last_camera=g.camera.global_transform
 last_lights=lights
 target.render_target_update_mode=SubViewport.UPDATE_ONCE
 if target.size!=sz:target.size=sz
 env.ambient_light_energy=.398 if g.evening else .804
 var view=g.camera.global_basis
 var flip=Vector3(1.,-1.,1.)
 mirror.global_transform=Transform3D(Basis(view.x*flip,-view.y*flip,view.z*flip),pos*flip)
 mirror.fov=g.camera.fov
func detach():
 if target==null:return
 g.sea_mat.set_shader_parameter("show_port",false)
 g.sea_mat.set_shader_parameter("port_view",null)
 target.render_target_update_mode=SubViewport.UPDATE_DISABLED

