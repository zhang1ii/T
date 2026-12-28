extends Node3D
# Local board wake and ballistic spray. Breakers keep running without a rider.
const MAX_DROPS=540
const SPRAY=preload("res://surf_spray.gdshader")
var g
var course
var mist=MultiMesh.new()
var drops=[]
var rng=RandomNumberGenerator.new()
var froth=0.
var path=PackedVector4Array()
var sweep=0.

func setup(host,surf):
 g=host
 course=surf
 rng.seed=1517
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
 froth=0.
 sweep=0.
 mist.visible_instance_count=0
 var p=course.run.point()
 path.fill(Vector4(p.x,p.y,0.,0.))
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
 var active=run.phase==run.Phase.RIDING and run.height<.02
 var rail=clampf(absf(run.side_speed)*.22,0.,1.)
 var strength=smoothstep(.0,15.,run.speed)*(.91+.26*rail+.22*run.glide) if active else .0
 var p=run.point()
 sweep+=dt
 if sweep>=.071:
  sweep-=.071
  for j in range(path.size()-1,0,-1):path[j]=path[j-1]
 path[0]=Vector4(p.x,p.y,.0,strength)
 var bow=-course.rig.basis.z
 g.sea_mat.set_shader_parameter("board_bow",Vector2(bow.x,bow.z).normalized())
 g.sea_mat.set_shader_parameter("surf_state",Vector2(run.height,strength))
 g.sea_mat.set_shader_parameter("board_trail",path)
 var surf_base=course.rig.position
 var axis=course.rig.basis.x
 var lift=maxf(absf(run.bank),rail)
 froth+=dt*strength*(231.+lift*168.+run.landing*122.)
 while froth>=1.:
  froth-=1.
  var side=1. if rng.randf()>.5 else -1.
  var power=.58+strength*.21+maxf(.0,-side*run.bank)*1.04+.42*run.landing
  var end=surf_base+axis*(side*.245)-bow*rng.randf_range(.14,1.12)
  var v=axis*side*rng.randf_range(.72,2.71)*power+Vector3.UP*rng.randf_range(.56,3.21)*power
  v+=bow*rng.randf_range(-1.76,1.64)
  add_drop(end,v,rng.randf_range(.018,.097)*power,.51,.83)
 var count=0
 var camera=g.camera.global_basis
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
  mist.set_instance_color(count,Color(tint,alpha))
  count+=1
 mist.visible_instance_count=count
