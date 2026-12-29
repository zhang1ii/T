extends Node3D
# The current stern is continuous. Only the older, world-space knots are
# uploaded at 5 Hz. Spray uses the boat's existing probes, with no resampling.
const Ocean=preload("res://ocean_swell.gd")
const KNOTS=12
const INTERVAL=.2
const LIFE=(KNOTS-1)*INTERVAL
const DROPS=256
const SPRAY=preload("res://boat_spray.gdshader")
var g
var track:=PackedVector4Array()
var count:=0
var next_knot:=.0
var last_wash:=-INF
var last_point:=Vector2.INF
var last_time:=-INF
var tern:=false
var load_state:=Vector4.ZERO
var spray:=MultiMeshInstance3D.new()
var cloud_at:=Vector2.INF
var pool:=MultiMesh.new()
var mist:=ShaderMaterial.new()
var cursor:=0
var last_drop:=-INF
var epoch:=.0
var launches:=PackedColorArray()
var residual:=Vector2.ZERO
var rng:=RandomNumberGenerator.new()
var dusk:=false

func setup(game):
 g=game
 g.sea_mat.set_shader_parameter("wake_life",LIFE)
 track.resize(KNOTS)
 launches.resize(DROPS)
 rng.seed=3107
 pool.transform_format=MultiMesh.TRANSFORM_3D
 pool.use_custom_data=true
 pool.mesh=QuadMesh.new()
 pool.instance_count=DROPS
 pool.visible_instance_count=0
 spray.name="BowSpray"
 spray.multimesh=pool
 mist.shader=SPRAY
 mist.set_shader_parameter("speckle",g.tex("surf.png"))
 spray.material_override=mist
 spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(spray)

func clear():
 cursor=0
 pool.visible_instance_count=0
 residual=Vector2.ZERO
 last_drop=-INF
 last_wash=-INF
 count=0
 load_state=Vector4.ZERO
 g.sea_mat.set_shader_parameter("wake_nodes",0)
 g.sea_mat.set_shader_parameter("wake_load",load_state)

# Rebase active timestamps together with the spectral clock. Negative
# birth times keep in-flight drops continuous across a boundary. Expired
# slots stay expired even if a sparse stream has not overwritten the pool.
func rebase(start:float):
 var shift:=epoch-start
 epoch=start
 if count:
  for i in count:
   var knot:=track[i]
   knot.z+=shift
   track[i]=knot
  g.sea_mat.set_shader_parameter("wake_track",track)
 for i in pool.visible_instance_count:
  var drop:=launches[i]
  drop.a=maxf(-1.,drop.a+shift)
  launches[i]=drop
  pool.set_instance_custom_data(i,drop)

func tick(dt:float):
 var n=g.nav
 var t:float=g.clock
 if dusk!=g.evening:
  dusk=g.evening
  mist.set_shader_parameter("dusk",float(dusk))
 # Never join two vessels, a teleport or a rewound simulation with one stroke.
 if tern!=n.tern or last_point.distance_squared_to(n.point)>9. or t<last_time or t-last_time>.5:
  clear()
  tern=n.tern
 var frozen:=dt<=0. or t==last_time
 last_time=t
 last_point=n.point
 if frozen:return
 if n.moored>=0 or g.camera.global_position.distance_squared_to(n.world(n.point))>3600.:
  if count or pool.visible_instance_count or load_state!=Vector4.ZERO:clear()
  return
 var start:=Ocean.epoch_at(t)
 if epoch!=start:rebase(start)
 var m=g.motion
 var bow:Vector2=n.forward()
 var right:=Vector2(-bow.y,bow.x)
 var through:float=m.relative_velocity.dot(bow)
 var speed:=smoothstep(.7,19.,absf(through))
 var prop:=smoothstep(.6,21.,absf(n.speed))
 var turn:=clampf(.46*n.turn+.17*m.relative_velocity.dot(right),-.68,.68)
 # A rolling hull may lift an entire rail clear while the opposite side
 # digs in. Apply the same immersion values used by the buoyancy solver.
 var lead:=4 if through<0. else 0
 var wet:PackedFloat32Array=m.contacts
 var port:=speed*(1.-turn)*(.66*wet[lead]+.34*wet[2])
 var starboard:=speed*(1.+turn)*(.66*wet[lead+1]+.34*wet[3])
 var slap:float=m.side_hit*wet[3 if m.side_hit>0. else 2]
 var slam:float=m.impact*m.contact
 if slam<.001:slam=.0
 if absf(slap)<.001:slap=.0
 var state:=Vector4(.5*(port+starboard)*signf(through),slam,.5*(starboard-port),slap)
 if state!=load_state:
  g.sea_mat.set_shader_parameter("wake_load",state)
  load_state=state
 var wash:float=.58*speed*m.contact+.21*prop*(wet[4]+wet[5])
 if wash>.012:last_wash=t
 if t-last_wash<LIFE:
  record(n.point-bow*(2.56 if tern else 2.42),t,wash)
 elif count:
  count=0
  g.sea_mat.set_shader_parameter("wake_nodes",0)
 if m.contact>.0 and speed+prop+m.impact+absf(slap)>.035:
  for i in 2:
   var side:=float(2*i-1)
   emit_rail(i,dt,bow,right,speed*(1.+side*turn),prop,lead,maxf(0.,side*slap))
 if pool.visible_instance_count:
  if t-last_drop>.82:
   pool.visible_instance_count=0
   cursor=0
  else:
   mist.set_shader_parameter("clock",t-epoch)

func record(p:Vector2,t:float,energy:float):
 var tip:=Vector4(p.x,p.y,t-epoch,energy)
 g.sea_mat.set_shader_parameter("wake_tip",tip)
 if count and t+.00001<next_knot:return
 next_knot=(next_knot if count else t)+INTERVAL
 count=mini(count+1,KNOTS)
 var lo:=p
 var hi:=p
 for i in range(count-1,0,-1):
  track[i]=track[i-1]
  var q:=Vector2(track[i].x,track[i].y)
  lo=lo.min(q)
  hi=hi.max(q)
 track[0]=tip
 # Includes the spreading shoulders and the distance to the next sample.
 var center:=(lo+hi)*.5
 var half:=(hi-lo)*.5+Vector2(15.,15.)
 g.sea_mat.set_shader_parameter("wake_extent",Vector4(center.x,center.y,half.x,half.y))
 g.sea_mat.set_shader_parameter("wake_track",track)
 g.sea_mat.set_shader_parameter("wake_nodes",count)

func emit_rail(i:int,dt:float,bow:Vector2,right:Vector2,speed:float,prop:float,lead:int,slap:float):
 var m=g.motion
 var side:=float(2*i-1)
 var wet:PackedFloat32Array=m.contacts
 var hit:float=m.impact
 var jet:=(42.*prop*prop+41.*hit)*wet[i+4]
 var beam:=167.*slap+(86.*hit+29.*speed)*wet[i+2]
 var rate:=(116.*speed+156.*hit)*wet[i+lead]+jet+beam
 residual[i]+=rate*dt
 var amount:=floori(residual[i])
 if not amount:return
 residual[i]-=amount
 var carry:Vector2=m.velocity-m.relative_velocity*.55+m.water.wind*.074
 var power:=.28+.67*speed+.92*hit+.87*slap
 # A single batch covers both rails. Only newborn drops need a CPU write.
 if cloud_at.distance_squared_to(last_point)>225.:
  cloud_at=last_point
  spray.custom_aabb=AABB(g.nav.world(cloud_at)-Vector3(54.,25.,54.),Vector3(108.,60.,108.))
 for j in amount:
  var pick:=rng.randf()*rate
  # Bow, beam and stern correspond to the first three pairs of hull probes.
  var k:=i+4 if pick<jet else (i+2 if pick<jet+beam else i+lead)
  var site:Vector2=m.probes[k]
  var strength:=.66*prop+.72*hit if pick<jet else power
  var age:=dt*rng.randf()
  var p:=last_point+bow*(site.y+rng.randf_range(-.45,.45))+right*(site.x+side*(.17 if tern else .43))
  p-=m.velocity*age
  var start:Vector3=g.nav.world(p,m.heights[k]+.025)
  var v:=carry+right*side*rng.randf_range(1.6,4.45)*strength
  v+=bow*(rng.randf_range(-4.,-1.) if pick<jet else rng.randf_range(-1.7,1.2))
  var lift:=minf(6.6,rng.randf_range(.95,3.7)*strength)
  var radius:=rng.randf_range(.025,.15)*(.66+.58*strength)
  if rng.randf()<.16:radius*=2.5
  pool.set_instance_transform(cursor,Transform3D(Basis.from_scale(Vector3.ONE*radius),start))
  launches[cursor]=Color(v.x,lift,v.y,g.clock-epoch-age)
  pool.set_instance_custom_data(cursor,launches[cursor])
  cursor=(cursor+1)%DROPS
 if pool.visible_instance_count<DROPS:pool.visible_instance_count=mini(pool.visible_instance_count+amount,DROPS)
 last_drop=g.clock
