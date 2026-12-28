extends Node3D
# The columns of each breaker are sampled once and shared by the water and
# spray shaders. The same function supports the board while it is inside a tube.
const Break=preload("res://surf_break.gd")
var spots=[]
var sheets=[]
var columns:Image
var profile:ImageTexture
var spray=ShaderMaterial.new()
var mist=[]
var game
var lod=[]
var previous_time=-1.

func setup(g):
 game=g
 columns=Image.create(Break.SAMPLES,Break.NAMES.size(),false,Image.FORMAT_RGBAF)
 profile=ImageTexture.create_from_image(columns)
 g.sea_mat.set_shader_parameter("wave_profile",profile)
 spray.shader=preload("res://surf_spindrift.gdshader")
 spray.set_shader_parameter("wave_profile",profile)
 spray.set_shader_parameter("lather",g.tex("surf.png"))
 for i in Break.NAMES.size():
  var reef=Break.new(i)
  spots.append(reef)
  var sheet=MeshInstance3D.new()
  sheet.name="PointBreak%d"%i
  sheet.transform=Transform3D(reef.axes,g.nav.world(reef.at(reef.length*.5,0.)))
  sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  sheet.material_override=g.sea_mat
  sheet.custom_aabb=AABB(Vector3(-23.,-2.,-reef.length*.5),Vector3(62.,26.,reef.length))
  add_child(sheet)
  sheet.set_instance_shader_parameter("break_index",i)
  sheet.set_instance_shader_parameter("reef_length",reef.length)
  sheets.append(sheet)
  add_spray(sheet,reef)
  var levels=[]
  for detail in [Vector2(95,.52),Vector2(55,1.2),Vector2(35,2.6)]:
   var plane=PlaneMesh.new()
   plane.size=Vector2(2.,reef.length)
   plane.subdivide_width=int(detail.x)
   plane.subdivide_depth=ceili(reef.length/detail.y)-1
   levels.append(plane)
  lod.append(levels)
 update(g.nav.point)

func add_spray(sheet,reef):
 var batch=MultiMesh.new()
 batch.transform_format=MultiMesh.TRANSFORM_3D
 batch.use_custom_data=true
 batch.mesh=QuadMesh.new()
 batch.instance_count=ceili(reef.length*23.)
 var rng=RandomNumberGenerator.new()
 rng.seed=2173+reef.index
 for j in batch.instance_count:
  batch.set_instance_transform(j,Transform3D.IDENTITY)
  batch.set_instance_custom_data(j,Color((j+rng.randf())/batch.instance_count,rng.randf(),rng.randf(),rng.randf()))
 var foam=MultiMeshInstance3D.new()
 foam.name="Spindrift"
 foam.multimesh=batch
 foam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 foam.custom_aabb=sheet.custom_aabb
 foam.material_override=spray
 sheet.add_child(foam)
 foam.set_instance_shader_parameter("break_index",reef.index)
 foam.set_instance_shader_parameter("reef_length",reef.length)
 mist.append(foam)

func nearby(p:Vector2):
 for spot in spots:
  if spot.near(p):return spot
 return null

func swell(p:Vector2,t:float)->float:
 for spot in spots:
  var h=spot.swell(p,t)
  if h>0.:return h*smoothstep(3.3,8.6,p.distance_to(game.nav.point))
 return 0.

func update(center:Vector2):
 var refresh=false
 var t=game.clock
 spray.set_shader_parameter("clock",t)
 spray.set_shader_parameter("dusk",float(game.evening))
 spray.set_shader_parameter("hull",game.nav.point)
 for spot in spots:
  var i=spot.index
  var p=spot.local(center)
  var distance=Vector2(p.x-clampf(p.x,0.,spot.length),p.y).length()
  var sheet=sheets[i]
  if distance>690.:
   sheet.visible=false
   continue
  mist[i].visible=distance<202.
  var level=0 if distance<56. else (1 if distance<160. else 2)
  if sheet.mesh!=lod[i][level]:sheet.mesh=lod[i][level]
  if sheet.visible and t==previous_time:continue
  sheet.visible=true
  refresh=true
  var step=spot.length/(Break.SAMPLES-1.)
  var fade=1.-smoothstep(475.,690.,distance)
  for j in Break.SAMPLES:
   var s=j*step
   var w=spot.sample(s,t)
   # Distant waves merge into rolling swell beyond the spray draw distance.
   var far=smoothstep(64.,135.,absf(s-p.x))
   columns.set_pixel(j,i,Color(w.x,w.y*fade*(1.-.81*far),w.z*(1.-far),w.w*(1.-far)))
 if refresh:profile.update(columns)
 previous_time=t
