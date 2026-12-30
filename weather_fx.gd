extends Node3D
# Rain recycles in three world-aligned volumes. The bolt is anchored to
# the strike, not to the camera, and stays identical across return strokes.
const RAIN=preload("res://weather_rain.gdshader")
const BOLT=preload("res://weather_bolt.gdshader")
const DROPS:=12288
const STRANDS:=64+5*16+5*8+3
const EPOCH:=128.
const WRAP:=60.

var g
var drops:=MultiMeshInstance3D.new()
var bolt:=MultiMeshInstance3D.new()
var rain_mat:=ShaderMaterial.new()
var bolt_mat:=ShaderMaterial.new()
var rng:=RandomNumberGenerator.new()
var advection:=Vector2.ZERO
var _drift_x:=0.
var _drift_z:=0.
var last_eye:=Vector3.INF
var last_time:=-INF
var eye_velocity:=Vector3.ZERO
var last_strike:=-1
var strands:=0

func setup(game)->void:
 g=game
 rain_mat.shader=RAIN
 bolt_mat.shader=BOLT
 bolt_mat.set_shader_parameter("vapour",g.tex("surf.png"))
 _pool(drops,"Shower",rain_mat,DROPS,33.)
 _pool(bolt,"Lightning",bolt_mat,STRANDS,520.)
 rng.seed=94701
 var pool:=drops.multimesh
 for i in DROPS:
  pool.set_instance_transform(i,Transform3D.IDENTITY)
  pool.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))

func _pool(node:MultiMeshInstance3D,label:String,mat:ShaderMaterial,count:int,radius:float)->void:
 var pool:=MultiMesh.new()
 pool.transform_format=MultiMesh.TRANSFORM_3D
 pool.use_custom_data=true
 pool.mesh=QuadMesh.new()
 pool.instance_count=count
 pool.visible_instance_count=0
 node.name=label
 node.multimesh=pool
 node.material_override=mat
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 node.custom_aabb=AABB(-Vector3.ONE*radius,Vector3.ONE*radius*2.)
 node.visible=false
 add_child(node)

func tick(dt:float)->void:
 if g==null:return
 var weather=g.weather
 var rain:float=clampf(weather.rain,0.,1.)
 var flash:float=clampf(weather.flash,0.,1.)
 var eye:Vector3=g.camera.global_position
 if rain>.001:
  var wind:Vector2=weather.wind*.62
  var t:float=g.clock
  var elapsed:=t-last_time
  # A camera cut, fast travel or a jump in simulation time must not
  # streak the next frame. A frozen scene retains its last exposure.
  if not last_eye.is_finite() or elapsed<0. or elapsed>.25 or eye.distance_squared_to(last_eye)>20.:
   eye_velocity=Vector3.ZERO
  elif elapsed>.00001 and dt>0.:
   var measured:=((eye-last_eye)/elapsed).limit_length(34.)
   eye_velocity=eye_velocity.lerp(measured,1.-exp(-12.*elapsed))
  if elapsed>0. and dt>0.:
   # Accumulate as doubles. Repeated Vector2 rounding would shift the
   # shower at different frame rates over a long passage.
   var step:=minf(elapsed,dt)
   _drift_x=fposmod(_drift_x+wind.x*step,WRAP)
   _drift_z=fposmod(_drift_z+wind.y*step,WRAP)
   advection=Vector2(_drift_x,_drift_z)
  last_time=t
  last_eye=eye
  drops.global_position=eye
  rain_mat.set_shader_parameter("seconds",fposmod(t,EPOCH))
  rain_mat.set_shader_parameter("advection",advection)
  rain_mat.set_shader_parameter("wind",wind)
  rain_mat.set_shader_parameter("eye_velocity",eye_velocity)
  rain_mat.set_shader_parameter("rain",rain)
  rain_mat.set_shader_parameter("flash",flash)
  rain_mat.set_shader_parameter("dusk",float(g.evening))
  drops.multimesh.visible_instance_count=roundi(rain*DROPS)
  drops.visible=true
 elif drops.visible:
  drops.visible=false
  drops.multimesh.visible_instance_count=0
  last_eye=Vector3.INF
  last_time=-INF
 if flash>.001:
  if strands==0 or last_strike!=weather.bolt_id:
   last_strike=weather.bolt_id
   _strike(weather.bolt_position,eye)
  # The return stroke outshines light reflected by the hull and islands,
  # but the intervening rain still softens distant filaments.
  var transmission:=1.-.46*rain*smoothstep(0.,740.,eye.distance_to(bolt.global_position))
  bolt_mat.set_shader_parameter("flash",flash*transmission)
  bolt.visible=true
 elif bolt.visible:
  bolt.visible=false

func _element(at:Vector3,data:Vector3,power:float)->void:
 var mesh:=bolt.multimesh
 mesh.set_instance_transform(strands,Transform3D(Basis.IDENTITY,at))
 mesh.set_instance_custom_data(strands,Color(data.x,data.y,data.z,power))
 strands+=1

# Midpoint displacement adds an irregular, progressively finer branching
# structure. Every branch begins exactly on its parent channel.
func _fork(start:Vector3,end:Vector3,n:int,width:float,strength:float)->PackedVector3Array:
 var points:=PackedVector3Array()
 points.resize(n+1)
 points[0]=start
 points[n]=end
 var stride:=n
 while stride>1:
  for i in range(0,n,stride):
   var bend:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.35,.35),rng.randf_range(-1.,1.))
   points[i+(stride>>1)]=points[i].lerp(points[i+stride],.5)+bend*width
  stride>>=1
  width*=.55
 for i in n:
  var scale:=strength
  if strength<1.:
   scale*=1.-.9*smoothstep(.38,1.,float(i+1)/n)
  else:
   # Let the main channel emerge from inside the illuminated cloud.
   scale*=.014+.986*smoothstep(0.,.119,float(i)/n)
  _element(points[i].lerp(points[i+1],.5),points[i+1]-points[i],scale)
 return points

func _strike(at:Vector3,eye:Vector3)->void:
 bolt.global_position=at
 rng.seed=7857+last_strike*6361
 strands=0
 var h:=clampf(at.distance_to(eye)*.294,54.,254.)
 var top:=Vector3(rng.randf_range(-.16,.16),1.,rng.randf_range(-.16,.16))*h
 var trunk:=_fork(top,Vector3.ZERO,64,h*.136,1.)
 # Spread the side strokes across the initial horizon. These axes stay
 # fixed for the whole discharge even if the spectator turns.
 var forward:=Vector3(at.x-eye.x,0.,at.z-eye.z).normalized()
 if forward.is_zero_approx():forward=Vector3.FORWARD
 var across:=forward.cross(Vector3.UP)
 for j in 5:
  var p:=trunk[5+j*9+rng.randi_range(0,6)]
  var side:=1. if j%2==0 else -1.
  var d:=across*(side*rng.randf_range(.15,.31))+Vector3.DOWN*rng.randf_range(.105,.25)+forward*rng.randf_range(-.12,.12)
  var twigs:=_fork(p,p+d*h,16,h*.052,.57)
  var q:=twigs[rng.randi_range(4,10)]
  _fork(q,q+(across*(side*.05)+Vector3.DOWN*.145-forward*.09)*h,8,h*.019,.31)
 _element(top,Vector3(1.3*h,.52*h,rng.randf()),-.26)
 _element(top+Vector3(.07*h,.034*h,0.),Vector3(.51*h,.27*h,rng.randf()),-.39)
 _element(Vector3.ZERO,Vector3(.21*h,.21*h,rng.randf()),-.45)
 bolt.multimesh.visible_instance_count=strands

func detach()->void:
 for node in [drops,bolt]:
  node.visible=false
  if node.multimesh:node.multimesh.visible_instance_count=0
 bolt_mat.set_shader_parameter("vapour",null)
 g=null
