extends Node3D
const PACK=preload("res://assets/dolphin.glb")
const SKIN=preload("res://pelagic.gdshader")
const PLUNGE=preload("res://assets/breach.wav")
var g
var swimmers=[]
var pool=[]
var parts=[]
var rings=[]
var trail=[]
var next=22.
var age=-1.
var count=0
var cursor=0
var span=0.
var actor=Vector2.ZERO
var view=Vector2.UP
var axis=Vector2.RIGHT
var foam=MeshInstance3D.new()
var rng=RandomNumberGenerator.new()
var visible_body=[false,false,false]
var special=false
func setup(host):
 g=host
 rng.seed=36641
 var proto=PACK.instantiate()
 var base=proto.find_children("*","MeshInstance3D",true,false)[0]
 var geometry=base.mesh
 for i in geometry.get_surface_count():
  var src=geometry.surface_get_material(i)
  var m=ShaderMaterial.new()
  m.shader=SKIN
  m.set_shader_parameter("pigment",src.albedo_color)
  m.set_shader_parameter("part",["WetSkin","Dorsal","Fin","Flipper","Rim","Eye","Gleam"].find(src.resource_name))
  m.set_shader_parameter("fleck",g.tex("surf.png"))
  parts.append(m)
 proto.free()
 for k in 3:
  var n=MeshInstance3D.new()
  n.mesh=geometry
  n.name="Swimmer"+str(k)
  for j in geometry.get_surface_count():n.set_surface_override_material(j,parts[j])
  add_child(n)
  n.visible=false
  n.extra_cull_margin=1.
  n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  swimmers.append(n)
 for j in 6:
  var s=AudioStreamPlayer3D.new()
  s.max_distance=68.
  s.unit_size=8.6
  s.stream=PLUNGE
  add_child(s)
  pool.append(s)
 foam.mesh=ImmediateMesh.new()
 var mat=StandardMaterial3D.new()
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mat.vertex_color_use_as_albedo=true
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 foam.material_override=mat
 foam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(foam)
 sync_water(PackedVector3Array())
func hush():
 for s in pool:s.stop()
func visible_subject(v):
 for j in 3:
  if visible_body[j] and v.in_frame(swimmers[j].position,.01):return true
 return false
func invite(wait):
 special=true
 next=wait
 if age>6.:age=-1.
func begin(look):
 for n in swimmers:n.visible=false
 age=0.
 count+=1
 actor=Vector2(g.camera.global_position.x,g.camera.global_position.z)
 view=look.normalized()
 axis=Vector2(-view.y,view.x)*(1. if count%2 else -1.)
 if g.nav.moored==2:
  view=Vector2(0,-1)
  axis=Vector2(1.,0.)
  actor=g.nav.BERTH[2]+Vector2(.16,-7.312)
  span=11.46
 else:
  span=17.37
  if g.nav.moored==0:
   view=Vector2(.891,.455)
   axis=Vector2(.455,-.891)
   actor=g.nav.BERTH[0]
   span=17.64
 special=false
func tick(dt):
 if age<0.:
  if not g.nav.steering:next-=dt
  if next<=0. and dt>0. and g.pitch>-.46 and g.pitch<.4 and not g.nav.steering and not g.voyage.panel:
   if g.nav.moored==2 or (special and g.nav.moored==0) or (g.nav.moored<0 and g.nav.nearest<0 and g.nav.point.distance_to(g.nav.ROCK)>75.):
    begin(Vector2(-g.camera.global_basis.z.x,-g.camera.global_basis.z.z))
  return
 var traces=PackedVector3Array()
 var before=age
 age+=dt
 # Independent flight times. The head follows the tangent of a ballistic arc.
 for k in 3:
  var n=swimmers[k]
  var size=[1.,.844,.941][k]
  var speed=[7.22,7.56,6.83][k]
  var gap=[2.09,2.25,2.29][k]
  var offset=[4.11,4.76,5.51][k]
  var y=span+[0.,3.43,1.595][k]+sin(age*.81+k)*.45
  var x=(age-offset)*speed+[.16,1.93,-3.721][k]
  var at=actor+axis*x+view*y
  var u=g.surface_y(at)
  var peak=[1.369,.825,1.048][k]
  var j=clampi(roundi((age-offset)/gap),-1,1)
  var center=offset+gap*j
  if j!=0:peak*=.42+.2*k
  var t=age-center
  var h=peak-4.905*t*t
  var v=Vector3(axis.x*speed,-9.81*t,axis.y*speed).normalized()
  var fly=smoothstep(-.86,.239,h)
  var up=Vector3.UP
  var right=v.cross(up).normalized()
  var basis=Basis(right,right.cross(v).normalized(),-v)
  n.position=g.nav.world(at,u+maxf(-1.92,h))
  n.basis=basis*Basis(Vector3.FORWARD,.189*sin(2.69*age+k))*Basis.from_scale(Vector3.ONE*size)
  n.set_instance_shader_parameter("beat",Vector4(age*9.2+k*2.7,fly,1.-.69*fly,.042*sin(t*4.)))
  n.visible=h> -1.53
  visible_body[k]=h>-.161 and n.visible
  traces.append(Vector3(at.x,at.y,smoothstep(-1.56,-.174,h)*(1.-.51*fly)))
  var crossing=sqrt(peak/4.905)
  for sign_ in [-1,1]:
   var when=center+sign_*crossing
   if before<when and when<=age:
    var p=at+axis*(.388*sign_)
    splash(g.nav.world(p,g.surface_y(p)+.02),(.626 if sign_<0 else 1.)*size,sign_>0)
 for j in range(rings.size()-1,-1,-1):
  if g.clock-rings[j].z>=2.91:rings.remove_at(j)
 update_spray()
 sync_water(traces)
 if age>11.76:
  for n in swimmers:n.visible=false
  visible_body=[false,false,false]
  age=-1.
  next=rng.randf_range(24.,41.) if g.nav.moored==2 else rng.randf_range(78.,146.)
func splash(p,weight,loud):
 rings.append(Vector4(p.x,p.z,g.clock,weight))
 if rings.size()>8:rings.pop_front()
 if not g.quiet and not g.muted:
  var sound=pool[cursor%pool.size()]
  cursor+=1
  sound.position=p
  sound.volume_db=-9.2 if loud else -16.3
  sound.pitch_scale=rng.randf_range(.882,1.154) if loud else rng.randf_range(1.2,1.44)
  sound.play()
 for j in 94:
  var ang=rng.randf_range(.0,TAU)
  var r=rng.randf_range(.58,2.61)*weight
  var velocity=Vector3(cos(ang)*r+axis.x*1.41,rng.randf_range(.89,5.46)*weight,sin(ang)*r+axis.y*1.41)
  var off=Vector3(axis.x,0.,axis.y)*rng.randf_range(-.37,.37)
  trail.append([p+off,velocity,g.clock,rng.randf_range(.012,.061)])
func sync_water(locations):
 var hashes=PackedVector4Array(rings)
 g.sea_mat.set_shader_parameter("washes",hashes.size())
 hashes.resize(8)
 locations.resize(3)
 g.sea_mat.set_shader_parameter("rings",hashes)
 g.sea_mat.set_shader_parameter("pod",locations)
func update_spray():
 var m=foam.mesh
 m.clear_surfaces()
 if trail.is_empty():return
 var right=g.camera.global_basis.x
 var start=false
 for i in range(trail.size()-1,-1,-1):
  var d=trail[i]
  var t=g.clock-d[2]
  var delta=d[1]*t-Vector3.UP*4.905*t*t
  if delta.y<-.01:
   trail.remove_at(i)
   continue
  if not start:
   m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
   start=true
  var p=d[0]+delta
  var w=d[3]*(1.-.64*t)
  var tint=Color(.85,.942,1.,.761) if not g.evening else Color(1.,.832,.615,.616)
  m.surface_set_color(tint)
  m.surface_add_vertex(p-right*w)
  m.surface_add_vertex(p+right*w)
  m.surface_add_vertex(p+Vector3.UP*w*2.5)
 if start:m.surface_end()
