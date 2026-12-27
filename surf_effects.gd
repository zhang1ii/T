extends Node3D
# Floats, pennants and water thrown off the rail. One multimesh for all the spray.
const MAX_DROPS=540
const SPRAY=preload("res://surf_spray.gdshader")
var g
var course
var gates=[]
var fabric=ImmediateMesh.new()
var mist=MultiMesh.new()
var drops=[]
var rng=RandomNumberGenerator.new()
var froth=0.
var cap=0.
var path=PackedVector4Array()
var sweep=0.

func setup(host,surf):
 g=host
 course=surf
 rng.seed=1517
 for j in course.run.GATES.size()+1:
  for k in 2:
   var buoy=course.rig.make_float(self)
   gates.append(buoy)
 var flags=MeshInstance3D.new()
 flags.mesh=fabric
 var canvas=StandardMaterial3D.new()
 canvas.vertex_color_use_as_albedo=true
 canvas.cull_mode=BaseMaterial3D.CULL_DISABLED
 canvas.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 flags.material_override=canvas
 add_child(flags)
 var spray=MultiMeshInstance3D.new()
 mist.transform_format=MultiMesh.TRANSFORM_3D
 mist.use_colors=true
 mist.mesh=QuadMesh.new()
 mist.instance_count=MAX_DROPS
 mist.visible_instance_count=0
 spray.multimesh=mist
 var water=ShaderMaterial.new()
 water.shader=SPRAY
 water.set_shader_parameter("speckle",g.tex("surf.png"))
 spray.material_override=water
 spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(spray)
 path.resize(14)
func reset():
 drops.clear()
 cap=0.
 froth=0.
 sweep=0.
 mist.visible_instance_count=0
 var p=course.run.point()
 path.fill(Vector4(p.x,p.y,0.,0.))
func cloth(buoy,s,t,u):
 var w=sin(t*6.37-u*5.61+s*2.19)
 var x=s*(.02+.927*u)
 return buoy.global_transform*Vector3(x,1.505-u*.256+.076*u*w,.194*w*u+.185*u)
func pennant(buoy,s,t,col):
 for j in 8:
  var u=j/8.
  var v=(j+1.)/8.
  var p=cloth(buoy,s,t,u)
  var q=cloth(buoy,s,t,v)
  var r=p-Vector3.UP*(.51*(1.-u))
  var m=q-Vector3.UP*(.51*(1.-v))
  fabric.surface_set_color(Color("fff3ce") if j==1 or j==6 else col)
  for pt in [p,q,r,r,q,m]:fabric.surface_add_vertex(pt)
func show_gates(run):
 fabric.clear_surfaces()
 var drawing=false
 for j in run.GATES.size()+1:
  var finish=j==run.GATES.size()
  var mark=Vector2(run.LENGTH,0.) if finish else run.GATES[j]
  var delta=mark.x-run.distance
  var seen=delta> -10. and delta<79.
  for k in 2:
   var n=gates[2*j+k]
   n.visible=seen
   if not seen:continue
   var sign_=-1. if k==0 else 1.
   var p=run.at(mark.x,mark.y+sign_*(5.6 if finish else run.WIDTH))
   var y=g.surface_y(p)
   n.position=Vector3(p.x,y-.021,p.y)
   n.basis=course.axes*Basis.from_euler(Vector3(.082*sin(run.age*2.1+j),.0,.09*sin(run.age*2.45+k+j)+sign_*.051))
   if not drawing:
    drawing=true
    fabric.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
   var colour=Color("fa3514").srgb_to_linear() if not finish else Color("ffc72c").srgb_to_linear()
   if run.flags & (1<<j):colour=Color("3de7bf")
   pennant(n,-sign_,run.age+j*2.37,colour)
 if drawing:fabric.surface_end()

func add_drop(p,vel,radius,life,alpha):
 if drops.size()<MAX_DROPS:drops.append([p,vel,radius,life,alpha,.0])
func splash(amount):
 var center=course.rig.global_position
 for j in int(90*amount):
  var a=rng.randf_range(0.,TAU)
  var vec=Vector3(cos(a),0,sin(a))
  var velocity=vec*rng.randf_range(.85,4.3)+Vector3.UP*rng.randf_range(1.1,5.)*amount
  add_drop(center+vec*.22,velocity,rng.randf_range(.029,.24)*amount,.72,.93)
func tick(dt):
 var run=course.run
 show_gates(run)
 var active=run.phase==run.Phase.RIDING and run.height<.02
 var strength=clampf(run.speed/9.,.0,1.23) if active else .0
 var p=run.point()
 sweep+=dt
 if sweep>=.071:
  sweep-=.071
  for j in range(path.size()-1,0,-1):path[j]=path[j-1]
 path[0]=Vector4(p.x,p.y,.0,strength)
 var bow=-course.rig.basis.z
 g.sea_mat.set_shader_parameter("board_bow",Vector2(bow.x,bow.z).normalized())
 g.sea_mat.set_shader_parameter("surf_state",Vector4(run.age,run.drift(),run.height,strength))
 g.sea_mat.set_shader_parameter("board_trail",path)
 var surf_base=course.rig.position
 var axis=course.rig.basis.x
 var lift=absf(run.bank)
 froth+=dt*strength*(289.+lift*167.)
 while froth>=1.:
  froth-=1.
  var side=1. if rng.randf()>.5 else -1.
  var power=.71+maxf(.0,-side*run.bank)*1.11+.45*run.landing
  var end=surf_base+axis*(side*.245)-bow*rng.randf_range(.14,1.12)
  var v=axis*side*rng.randf_range(.72,2.71)*power+Vector3.UP*rng.randf_range(.56,3.21)*power
  v+=bow*rng.randf_range(-1.76,1.64)
  add_drop(end,v,rng.randf_range(.018,.097)*power,.51,.83)
 cap+=dt*324.
 while cap>=1.:
  cap-=1.
  var s=run.distance+rng.randf_range(-6.,26.)
  var at=run.at(s,rng.randf_range(3.63,4.77))
  var crest=g.nav.world(at,run.swell(at)+.066)
  var vel=-course.axes.x*rng.randf_range(1.37,3.97)+Vector3.UP*rng.randf_range(.18,2.83)
  add_drop(crest,vel,rng.randf_range(.18,1.21),.62,.48)
 var count=0
 var camera=g.camera.global_basis
 var eye=g.camera.global_position
 var sight=surf_base+Vector3.UP*.63-eye
 var inv_length=1./maxf(.001,sight.length_squared())
 var tint=Color(1.19,1.42,1.49) if not g.evening else Color(1.26,.919,.691)
 for j in range(drops.size()-1,-1,-1):
  var d=drops[j]
  d[5]+=dt
  var t=d[5]
  if t>d[3]:
   drops.remove_at(j)
   continue
  var center=d[0]+d[1]*t-Vector3.UP*4.905*t*t
  var fade=1.-t/d[3]
  var r=d[2]*(1.18-.34*fade)
  mist.set_instance_transform(count,Transform3D(camera*Basis.from_scale(Vector3(r,r*1.32,1.)),center))
  var alpha=d[4]*sqrt(fade)
  if d[2]>.155 and d[4]<.5:
   var u=clampf((center-eye).dot(sight)*inv_length,0.,1.)
   var off=center.distance_to(eye+sight*u)
   alpha*=lerpf(.06+.94*smoothstep(.42,1.52,off),1.,smoothstep(.78,1.,u))
  mist.set_instance_color(count,Color(tint,alpha))
  count+=1
 mist.visible_instance_count=count
