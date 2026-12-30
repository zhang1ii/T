extends Node3D
# The board and fingertip leave tracks in chart coordinates. Only new
# droplets are uploaded; the GPU advances them independently of the board.
const MAX_DROPS=540
const MAX_LIFE=.86
const KNOT_TIME=.071
const TOUCH_TIME=.042
const TOUCHES=6
const SPRAY=preload("res://surf_spray.gdshader")
const Ocean=preload("res://ocean_swell.gd")
var g
var course
var mist:=MultiMesh.new()
var spray:MultiMeshInstance3D
var material:=ShaderMaterial.new()
var water:=Ocean.State.new()
var rng:=RandomNumberGenerator.new()
var launches:=PackedColorArray()
var cursor:=0
var elapsed:=.0
var last_drop:=-INF
var previous:=Vector3.INF
var cloud:=Vector3.INF
var froth:=.0
var impulse:=.0
var path:=PackedVector4Array()
var sweep:=.0
var touch:=PackedVector4Array()
var touch_left:=.0
var touch_sweep:=.0
var hand_froth:=.0
var dusk:=false
var climate:=Vector4.ZERO

func setup(host,surf):
 g=host
 course=surf
 mist.transform_format=MultiMesh.TRANSFORM_3D
 mist.use_custom_data=true
 mist.mesh=QuadMesh.new()
 mist.instance_count=MAX_DROPS
 mist.visible_instance_count=0
 spray=MultiMeshInstance3D.new()
 spray.name="BoardSpray"
 spray.multimesh=mist
 material.shader=SPRAY
 material.set_shader_parameter("speckle",g.tex("surf.png"))
 spray.material_override=material
 spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(spray)
 launches.resize(MAX_DROPS)
 path.resize(14)
 touch.resize(TOUCHES)

func reset():
 rng.seed=1517
 elapsed=.0
 cursor=0
 last_drop=-INF
 previous=Vector3.INF
 froth=.0
 impulse=.0
 sweep=.0
 touch_left=.0
 touch_sweep=.0
 hand_froth=.0
 mist.visible_instance_count=0
 var p:Vector2=course.run.point()
 path.fill(Vector4(p.x,p.y,0.,0.))
 touch.fill(Vector4.ZERO)
 g.sea_mat.set_shader_parameter("hand_wet",false)
 g.sea_mat.set_shader_parameter("hand_trail",null)

func splash(amount:float):
 # Motion events arrive before the deck transform is updated. Emit on
 # the next moving render tick, at the actual contact point.
 impulse=maxf(impulse,clampf(amount,.0,2.))

func drop(p:Vector3,velocity:Vector3,size:float,life:float,alpha:float,age:float):
 # Axis lengths store diameter, lifetime and opacity. The shader uses the
 # launch centre directly so a later turn cannot move an airborne droplet.
 var scale_data:=Vector3(size,minf(life,MAX_LIFE),alpha)
 mist.set_instance_transform(cursor,Transform3D(Basis.from_scale(scale_data),p))
 launches[cursor]=Color(velocity.x,velocity.y,velocity.z,elapsed-age)
 mist.set_instance_custom_data(cursor,launches[cursor])
 cursor=(cursor+1)%MAX_DROPS
 last_drop=elapsed

func advance_clock(dt:float):
 elapsed+=dt
 if mist.visible_instance_count>0 and elapsed-last_drop>MAX_LIFE:
  mist.visible_instance_count=0
  cursor=0
 if elapsed<128.:return
 # Move live launch times together, including sparse slots left behind
 # after a single splash. The age is independent of total voyage length.
 elapsed-=128.
 last_drop-=128.
 for i in mist.visible_instance_count:
  var d:=launches[i]
  d.a=maxf(-1.,d.a-128.)
  launches[i]=d
  mist.set_instance_custom_data(i,d)

func burst(base:Vector3,axis:Vector3,bow:Vector3,carry:Vector3):
 var run=course.run
 var spill:bool=run.phase==run.Phase.FALLEN
 var impact:=impulse
 if spill:base+=axis*run.fall_side*.42
 elif run.phase==run.Phase.RIDING:
  impact*=.88+.29*run.compression+.16*(1.-run.landing_quality)
 # A flat board slaps outward from both rails. A rider falling sideways
 # produces a rounder crown offset to the side of the fall.
 for j in int(96.*impact):
  var a:=rng.randf_range(0.,TAU)
  var radial:=axis*cos(a)+bow*sin(a)*(.93 if spill else .52)
  var root:=base+radial*.2
  if not spill:root+=bow*rng.randf_range(-.82,.67)
  var v:=carry+radial*rng.randf_range(1.2,4.8)*sqrt(impact)
  v.y+=rng.randf_range(.95,3.67)*sqrt(impact)
  var veil:=rng.randf()<.28
  var radius:=rng.randf_range(.14,.32) if veil else rng.randf_range(.025,.107)
  drop(root,v,radius*sqrt(impact),rng.randf_range(.44,.83),.32 if veil else .97,.0)
 impulse=.0

func rails(dt:float,base:Vector3,axis:Vector3,bow:Vector3,carry:Vector3,strength:float,turn:float):
 var r=course.run
 var lean:=signf(r.bank) if absf(r.bank)>.07 else signf(r.side_speed)
 var load:=clampf(turn+r.compression*.46,0.,1.)
 froth+=dt*strength*(216.+load*228.)
 var n:=floori(froth)
 froth-=n
 for j in n:
  var age:=dt*(j+rng.randf())/n
  var side:=1. if rng.randf()>.5+.37*lean*turn else -1.
  # The outside plume sweeps back as the tail comes around. The bright
  # leading edge and the softer cloud share the same launch arc.
  var outside:=maxf(.0,-side*lean)*turn
  var arc:=rng.randf()
  var power:float=.56+.32*strength+outside*(.65+.61*arc)+.35*r.compression
  var source:=base.lerp(previous,age/dt)+axis*(side*.246)-bow*(.14+.94*arc)
  var v:=carry+axis*side*(1.25+2.02*arc)*power
  v+=bow*(rng.randf_range(-1.36,1.1)-outside*(2.8*arc-.41))
  v.y+=power*(.92+1.58*sin(arc*PI)+rng.randf_range(-.49,.71))
  var veil:=rng.randf()<.12+.16*outside
  var radius:=rng.randf_range(.106,.195) if veil else rng.randf_range(.022,.075)
  drop(source,v,radius*power,.39+.27*load,.32 if veil else .9,age)

func fingertips(dt:float,drag:float,base:Vector3,axis:Vector3,carry:Vector3):
 var hand:=base
 if drag>.001:
  hand=course.rig.trail_fingertip()
  var level:float=g.surface_y(Vector2(hand.x,hand.z))
  var gap:=hand.y-level
  hand.y=level
  drag*=(1.-smoothstep(.055,.31,gap))*(1.-smoothstep(.23,.54,-gap))
 if drag<=.001 and touch_left<=0.:return
 var p:=Vector4(hand.x,hand.z,.0,drag)
 if touch_left<=0.:
  touch.fill(Vector4(hand.x,hand.z,.0,.0))
  touch_sweep=.0
  g.sea_mat.set_shader_parameter("hand_wet",true)
 touch_left=TOUCH_TIME*TOUCHES if drag>.001 else maxf(0.,touch_left-dt)
 if touch_left<=0.:
  g.sea_mat.set_shader_parameter("hand_wet",false)
  hand_froth=.0
  return
 touch_sweep+=dt
 if touch_sweep>=TOUCH_TIME:
  touch_sweep=fmod(touch_sweep,TOUCH_TIME)
  for i in range(TOUCHES-1,0,-1):touch[i]=touch[i-1]
 touch[0]=p
 for i in range(1,TOUCHES):touch[i].z+=dt
 g.sea_mat.set_shader_parameter("hand_trail",touch)
 hand_froth+=drag*dt*68.
 while hand_froth>=1.:
  hand_froth-=1.
  var v:=carry*.38+axis*rng.randf_range(-.16,1.41)
  v.y+=rng.randf_range(.45,1.36)
  drop(hand,v,rng.randf_range(.026,.067),.29,.87,.0)

func tick(dt:float):
 if dusk!=g.evening:
  dusk=g.evening
  material.set_shader_parameter("dusk",float(dusk))
 var sky=g.sea_mat.get_shader_parameter("climate")
 if sky is Vector4 and sky!=climate:
  climate=sky
  material.set_shader_parameter("climate",climate)
 var run=course.run
 var base:Vector3=course.rig.global_position
 if dt<=0. and previous.is_finite():return
 if not previous.is_finite():previous=base
 var bow:Vector3=-course.rig.global_basis.z
 var axis:Vector3=course.rig.global_basis.x
 var active:bool=run.phase==run.Phase.RIDING and run.height<=.0
 if active and path[0].w<=.0:previous=base
 if run.height>.0:impulse=.0
 var turn:=clampf(maxf(run.carve,.22*absf(run.side_speed)),.0,1.) if active else .0
 var strength:=.0
 var carry:=Vector3.ZERO
 var p:Vector2=run.point()
 if active or impulse>.0:
  g.ocean.sample(p,g.clock,water)
  var flow:=water.velocity
  var relative:float=maxf(0.,run.speed-flow.dot(bow))
  if active:strength=smoothstep(.0,15.,relative)*(.91+.26*turn+.22*run.glide)
  carry=bow*(.19*run.speed)+Vector3(flow.x,.0,flow.z)*.31+Vector3(water.wind.x,.0,water.wind.y)*.135
  carry.y=clampf(.22*flow.y,-1.25,2.65)
  if cloud.distance_squared_to(base)>225.:
   cloud=base
   spray.custom_aabb=AABB(cloud-Vector3.ONE*42.,Vector3.ONE*84.)
 sweep+=dt
 if sweep>=KNOT_TIME:
  sweep=fmod(sweep,KNOT_TIME)
  for j in range(path.size()-1,0,-1):path[j]=path[j-1]
 path[0]=Vector4(p.x,p.y,-run.bank*turn,strength)
 g.sea_mat.set_shader_parameter("board_bow",Vector2(bow.x,bow.z).normalized())
 g.sea_mat.set_shader_parameter("surf_state",Vector2(run.height,strength))
 g.sea_mat.set_shader_parameter("board_trail",path)
 if dt>0.:
  advance_clock(dt)
  var before:=cursor
  if impulse>.0:burst(base,axis,bow,carry)
  if active:rails(dt,base,axis,bow,carry,strength,turn)
  fingertips(dt,run.hand_drag if active else .0,base,axis,carry)
  if mist.visible_instance_count<MAX_DROPS:
   mist.visible_instance_count=mini(MAX_DROPS,mist.visible_instance_count+posmod(cursor-before,MAX_DROPS))
  if mist.visible_instance_count>0:material.set_shader_parameter("clock",elapsed)
 previous=base
