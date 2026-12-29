extends RefCounted
# A passing shoal in world coordinates. The sea is opaque, so its members
# are projected through the water material independently of dolphin wakes.
const MEMBERS=7
const RADIUS=3.35
var rng=RandomNumberGenerator.new()
var data=PackedVector4Array()
var home=Vector2.ZERO
var center=Vector2.ZERO
var drift=Vector2.ZERO
var water=preload("res://ocean_swell.gd").State.new()
var along=Vector2.RIGHT
var across=Vector2.UP
var strength=.0
var age=.0
var life=.0
var retry=.0
var active=false

func _init():
 data.resize(MEMBERS)

func near(p:Vector2):
 return active and strength>.27 and center.distance_squared_to(p)<RADIUS*RADIUS

func vanish(g):
 if active:g.sea_mat.set_shader_parameter("shoal",Vector4.ZERO)
 active=false
 strength=.0
 life=.0

func pass_by(g):
 var n=g.nav
 var view=Vector2.UP.rotated(-g.yaw-n.course)
 for j in 5:
  var dir=view.rotated(rng.randf_range(-.76,.76))
  var candidate=n.point+dir*rng.randf_range(10.6,17.8)
  if not n.valid(candidate,5.2):continue
  along=dir.orthogonal()*(1. if rng.randf()>.5 else -1.)
  across=dir
  home=candidate
  drift=Vector2.ZERO
  center=home
  age=.0
  life=rng.randf_range(19.,27.)
  active=true
  return
 retry=3.

func tick(g,dt):
 if g.surf.active or absf(g.nav.speed)>3.2 or g.pos.y< -2.154:
  vanish(g)
  retry=.6
  return
 if dt<=0.:return
 if not active:
  retry-=dt
  if retry>.0:return
  pass_by(g)
  if not active:return
 age+=dt
 if age>life or g.nav.point.distance_to(home)>34.:
  vanish(g)
  retry=rng.randf_range(1.45,4.1)
  return
 strength=smoothstep(.0,1.4,age)*(1.-smoothstep(life-2.,life,age))
 var t=.43*age
 # Advect one centre for the whole school. The shader projects all seven
 # shadows on the same surface; the bite bonus follows that moving centre.
 g.ocean.sample(center,g.clock,water)
 drift=(drift+water.current*dt).limit_length(4.)
 center=home+drift+along*(3.03*sin(t))+across*(1.47*cos(t))
 var heading=(along*(3.03*cos(t))-across*(1.47*sin(t))).normalized()
 for j in MEMBERS:
  var a=j*2.39996
  var lateral=sin(a)*(.48+.11*j)+.13*cos(age*2.48+a)
  var forward=cos(a)*(.87+.15*j)+.17*sin(age*1.41+j)
  var pos=center+heading*forward+heading.orthogonal()*lateral
  var angle=atan2(heading.y,-heading.x)+.19*sin(age*4.2+a)
  data[j]=Vector4(pos.x,pos.y,angle,.39+.041*j)
 g.sea_mat.set_shader_parameter("shoal",Vector4(center.x,center.y,strength,fposmod(age,4.7)))
 g.sea_mat.set_shader_parameter("shoal_members",data)
