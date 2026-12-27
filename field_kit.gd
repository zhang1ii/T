extends Node3D
# A physical chart and loose prints. Interactions project through the camera onto
# the paper rather than relying on a separate menu or clickable legend.
const CHART=preload("res://paper_chart.gd")
const STOCK=preload("res://paper.gdshader")
var view=SubViewport.new()
var chart=CHART.new()
var v
var cam
var page
var mat
var back
var verso
var lift=.0
var wanted=0
var style=0
var turn=.0
var flipping=0.
var showing=0.
var active=""
var pulse=.0
var root
var grips=[]
var hand_mount
var thumb
var rest=0.
var back_to=0
var dims=Vector2.ONE
var idle=false
var picked=0
var album_open=false
var paper_text
func setup(host):
 v=host
 cam=v.g.camera
 view.size=Vector2i(1680,1032)
 view.disable_3d=true
 view.transparent_bg=false
 view.gui_disable_input=true
 view.msaa_2d=Viewport.MSAA_4X
 view.render_target_update_mode=SubViewport.UPDATE_ONCE
 view.use_hdr_2d=false
 add_child(view)
 view.add_child(chart)
 chart.setup(v)
 root=Node3D.new()
 add_child(root)
 page=make_sheet(19,root)
 mat=page.material_override
 mat.set_shader_parameter("ink",view.get_texture())
 back=make_sheet(18,root)
 verso=back.material_override
 verso.set_shader_parameter("form",2)
 verso.set_shader_parameter("ink",view.get_texture())
 back.position=Vector3(.013,.005,-.026)
 back.rotation.z=-.048
 back.visible=false
 root.visible=false
func make_sheet(layer,node):
 var mesh=PlaneMesh.new()
 mesh.orientation=PlaneMesh.FACE_Z
 mesh.size=Vector2(1.,1.)
 mesh.subdivide_depth=23
 mesh.subdivide_width=47
 var thing=MeshInstance3D.new()
 thing.mesh=mesh
 thing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 thing.extra_cull_margin=1.
 var paint=ShaderMaterial.new()
 paint.shader=STOCK
 paint.render_priority=layer
 paint.set_shader_parameter("tooth",v.g.tex("surf.png"))
 thing.material_override=paint
 node.add_child(thing)
 return thing
func update_map():
 chart.queue_redraw()
 view.render_target_update_mode=SubViewport.UPDATE_ONCE
func hover(cursor):
 if wanted!=1 or lift<.681:return -1
 var transform_inv=page.global_transform.affine_inverse()
 var origin=transform_inv*cam.project_ray_origin(cursor)
 var aim=transform_inv.basis*cam.project_ray_normal(cursor)
 if absf(aim.z)<.0001:return -1
 var p=origin-aim*(origin.z/aim.z)
 var pick=chart.pick((Vector2(p.x,-p.y)+Vector2(.5,.5))*chart.SHEET)
 if chart.hovered!=pick:
  chart.hovered=pick
  update_map()
 return pick
func pull(mode,file="",angle=0.):
 if mode==style and active!=file and mode==2:
  flipping=1.
  turn=angle
 if mode!=wanted and mode>0:
  if mode!=style:lift=.0
  wanted=mode
  style=mode
  showing=.0
 elif mode==0:
  wanted=0
  return
 active=file
 root.visible=true
 back.visible=mode==2 and v.diary.film.size()>1
 var tex=v.diary.photo(file) if file else null
 mat.set_shader_parameter("form",0 if mode==1 else (1 if tex else 2))
 mat.set_shader_parameter("ink",tex if tex else view.get_texture())
 if mode==1:
  chart.hovered=-1
  update_map()
 else:
  if not tex and mode==2:back.visible=true
func show_print(file,seconds):
 if file=="":return
 pull(3,file)
 showing=seconds
func update(dt):
 if showing>.0:
  showing-=dt
  if showing<=0 and wanted==3:wanted=0
 var old=lift
 lift=move_toward(lift,1. if wanted else 0.,dt*(3.46 if wanted else 4.23))
 if lift<=.0001:
  root.visible=false
  return
 flipping=move_toward(flipping,.0,dt*3.86)
 rest+=dt
 var f=smoothstep(.0,1.,lift)
 var sz=cam.get_viewport().get_visible_rect().size
 var halfh=tan(deg_to_rad(cam.fov*.5))*.242
 var aspect=sz.x/sz.y
 var h=halfh*minf(1.742,aspect*1.042)
 if style==2:h*=.878
 elif style==3:h*=.428
 var w=h*(1.628 if style==1 else 1.57)
 dims=Vector2(w,h)
 var bob=0. if v.g.stable else sin(rest*1.17)*.0042
 var offset=Vector2(.0,.034+bob)
 if style==3:offset=Vector2(-.61,-.424)
 root.position=Vector3(halfh*(offset.x-.34*(1.-f)),halfh*(-2.05*(1.-f)+offset.y),-.242)
 root.rotation=Vector3(-.122-(1.-f)*.67,.019+(1.-f)*.319,-.022+bob-(1.-f)*.291+(.125 if style==3 else .0))
 root.scale=Vector3(w,h,w)
 page.rotation.z=turn*flipping*.165
 page.position=Vector3(-.27*turn*flipping,-.06*flipping,.054*flipping)
 mat.set_shader_parameter("unfold",f)
 mat.set_shader_parameter("light",1. if v.g.evening else .0)
 mat.set_shader_parameter("curl",flipping)
 if style==1 and lift>.95 and old<=.95:hover(v.cursor)
func position_of(uv):
 var p=page.to_global(Vector3(uv.x-.5,.5-uv.y,.0))
 return cam.unproject_position(p)

