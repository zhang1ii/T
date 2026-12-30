extends Node3D
# The columns of each breaker are sampled once and shared by the water and
# spray shaders. The same function supports the board while it is inside a tube.
const Break=preload("res://surf_break.gd")
const INNER_RADIUS=64.
const NEAR_PITCH=.48
const WIND_SAMPLES=65
var spots=[]
var sheets=[]
var columns:Image
# Same four floats as FORMAT_RGBAF. Fill the two rows in one buffer,
# then publish the full texture after the last active channel is ready.
var pixels:=PackedColorArray()
class Layout:
 var length:=0.
 var speed:=0.
 var travel:=PackedFloat64Array()
 func prepare(spot:Break,step:float):
  if length==spot.length and speed==spot.speed:return
  length=spot.length
  speed=spot.speed
  travel.resize(Break.SAMPLES)
  for j in Break.SAMPLES:travel[j]=spot.travel(j*step)
var layouts:Array[Layout]=[]
var profile:ImageTexture
var spray=ShaderMaterial.new()
var mist=[]
var game
var lod=[]
var materials=[]
var assigned=[]
var closest=[]
var spray_batches:=[]
var spot_revision:=-1
var wind_revision:=-1
var wind_strip:Image
var wind_map:ImageTexture
var morphs:=PackedVector3Array()
var spans:=PackedVector4Array()
var last_light:=-1
var last_draw:=PackedFloat64Array()
var previous_time=-1.
var previous_center=Vector2.INF
var reef_epoch:=-INF

func _init():
 var size:=Break.NAMES.size()
 pixels.resize(Break.SAMPLES*size)
 pixels.fill(Color(0.,0.,0.,0.))
 for i in size:layouts.append(Layout.new())
 assigned.resize(size)
 closest.resize(size)
 morphs.resize(size)
 spans.resize(size)
 last_draw.resize(size)
 last_draw.fill(-INF)

# The inverse of the shader's sinh map. Use only positive arguments.
static func arc(s:float)->float:
 var u:=s/INNER_RADIUS
 return log(u+sqrt(1.+u*u))

static func near_rows(length:float)->int:
 return ceili(2.*INNER_RADIUS*arc(length*.5)/NEAR_PITCH)

static func span(p:float,length:float,distance:float)->Vector4:
 var weight:=1.-smoothstep(56.,148.,distance)
 if weight<=0.:return Vector4.ZERO
 var focus:=clampf(p,0.,length)
 return Vector4(focus,-arc(focus),arc(length-focus),weight)

func setup(g):
 game=g
 columns=Image.create(Break.SAMPLES,Break.NAMES.size(),false,Image.FORMAT_RGBAF)
 profile=ImageTexture.create_from_image(columns)
 g.sea_mat.set_shader_parameter("wave_profile",profile)
 g.sea_mat.set_shader_parameter("reef_radius",INNER_RADIUS)
 spray.shader=preload("res://surf_spindrift.gdshader")
 spray.set_shader_parameter("wave_profile",profile)
 spray.set_shader_parameter("lather",g.tex("surf.png"))
 spots=g.ocean.spots
 var reef_water:ShaderMaterial
 if g.sea_mat is ShaderMaterial:
  reef_water=g.sea_mat
  materials=[reef_water,spray]
 else:
  reef_water=g.sea_mat.reef
  materials=[g.sea_mat.pacific,reef_water,spray]
 # Pool two sheets with one independent profile row per visible reef.
 # Nearby copies of a template share LOD meshes and spray geometry.
 for i in Break.NAMES.size():
  var reef=spots[i]
  var sheet=MeshInstance3D.new()
  sheet.name="PointBreak%d"%i
  sheet.transform=Transform3D(reef.axes,g.nav.world(reef.at(reef.length*.5,0.)))
  sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  sheet.material_override=reef_water
  sheet.custom_aabb=AABB(Vector3(-23.,-5.,-reef.length*.5),Vector3(62.,32.,reef.length))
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
   var rows:=ceili(reef.length/detail.y)
   if levels.is_empty():rows=near_rows(reef.length)
   plane.subdivide_depth=rows-1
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
 spray_batches.append(batch)
 foam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 foam.custom_aabb=sheet.custom_aabb
 foam.material_override=spray
 sheet.add_child(foam)
 foam.set_instance_shader_parameter("break_index",reef.index)
 foam.set_instance_shader_parameter("reef_length",reef.length)
 mist.append(foam)

func nearby(p:Vector2):
 return game.ocean.nearby(p)

func bind_neighbourhood(center:Vector2):
 # The nearest two lines can share a shape. A lone line always uses its
 # template slot, including after streaming in and out of distant cells.
 var first:Break
 var second:Break
 var near:=690.
 var far:=690.
 for spot:Break in game.ocean.visible_spots(center):
  var local:=spot.local(center)
  var distance:=Vector2(local.x-clampf(local.x,0.,spot.length),local.y).length()
  if distance<near:
   second=first
   far=near
   first=spot
   near=distance
  elif distance<far:
   second=spot
   far=distance
 closest.fill(null)
 if first:
  var slot:=first.index
  # Keep row identities stable across a same-shape bisector.
  if second and first==assigned[1-slot] and second==assigned[slot]:slot=1-slot
  closest[slot]=first
  closest[1-slot]=second
 if closest==assigned and previous_center.is_finite() and reef_epoch==game.ocean.spectrum_epoch:
  if spot_revision==game.ocean.spot_revision:return
 spot_revision=game.ocean.spot_revision
 wind_revision=-1
 reef_epoch=game.ocean.spectrum_epoch
 var old=assigned
 assigned=closest
 closest=old
 closest.fill(null) # Release unloaded reefs even if the observer stays still.
 var axes:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO])
 var data:=PackedVector4Array([Vector4.ZERO,Vector4.ZERO])
 var phase:=Vector4.ZERO
 var count:=0
 for i in assigned.size():
  var spot:Break=assigned[i]
  last_draw[i]=-INF
  if not spot:
   sheets[i].visible=false
   continue
  sheets[i].transform=Transform3D(spot.axes,game.nav.world(spot.at(spot.length*.5,0.)))
  axes[count]=Vector4(spot.origin.x,spot.origin.y,spot.line.x,spot.line.y)
  data[count]=Vector4(spot.length,spot.height,spot.speed,spot.period)
  # Advance both the main wave and its slower envelope before the
  # absolute time is converted to a shader float.
  var turns:=reef_epoch/spot.period
  phase[count]=turns-floorf(turns)
  phase[count+2]=fposmod(floorf(turns)*TAU*.258+spot.index*2.37,TAU)
  count+=1
 for mat:ShaderMaterial in materials:
  mat.set_shader_parameter("set_count",count)
  mat.set_shader_parameter("reef_axis",axes)
  mat.set_shader_parameter("reef_data",data)
  mat.set_shader_parameter("reef_phase",phase)

# Sample extra wind on the two reef lines only when a field changes
# or the pool binds a new line. Normal sailing needs no wind texture.
func update_wind():
 var weather=game.ocean.weather
 if wind_revision==weather.revision:return
 wind_revision=weather.revision
 if weather.fields.is_empty():
  if wind_map:spray.set_shader_parameter("gusting",false)
  return
 if not wind_strip:
  wind_strip=Image.create(WIND_SAMPLES,assigned.size(),false,Image.FORMAT_RGF)
 var active:=false
 for i in assigned.size():
  var spot:Break=assigned[i]
  if not spot:continue
  for j in WIND_SAMPLES:
   var p:=spot.at(spot.length*j/(WIND_SAMPLES-1.),0.)
   var wind:Vector2=weather.wind_at(p)
   wind_strip.set_pixel(j,i,Color(wind.x,wind.y,0.))
   active=active or wind!=Vector2.ZERO
 spray.set_shader_parameter("gusting",active)
 if not active:return
 if not wind_map:
  wind_map=ImageTexture.create_from_image(wind_strip)
  spray.set_shader_parameter("gust_map",wind_map)
 else:wind_map.update(wind_strip)

func update(center:Vector2):
 var t:float=game.clock
 if last_light!=int(game.evening):
  last_light=int(game.evening)
  spray.set_shader_parameter("dusk",float(game.evening))
  spray.set_shader_parameter("sun",game.sea_mat.get_shader_parameter("sun"))
 var changed:=spot_revision!=int(game.ocean.spot_revision)
 if not changed and t==previous_time and center==previous_center:
  if wind_revision!=game.ocean.weather.revision:update_wind()
  return
 var refresh=false
 game.ocean.bind_spectrum(materials,center,t,not previous_center.is_finite())
 for mat:ShaderMaterial in materials:
  mat.set_shader_parameter("wave_time",t-game.ocean.spectrum_epoch)
 game.sea_mat.set_shader_parameter("clock",t)
 if changed or center!=previous_center or reef_epoch!=game.ocean.spectrum_epoch:bind_neighbourhood(center)
 if wind_revision!=game.ocean.weather.revision:update_wind()
 for i in assigned.size():
  var spot:Break=assigned[i]
  if not spot:continue
  var p:=spot.local(center)
  var distance:=Vector2(p.x-clampf(p.x,0.,spot.length),p.y).length()
  var sheet=sheets[i]
  if mist[i].multimesh!=spray_batches[spot.index]:
   mist[i].multimesh=spray_batches[spot.index]
   sheet.custom_aabb=AABB(Vector3(-23.,-5.,-spot.length*.5),Vector3(62.,32.,spot.length))
   mist[i].custom_aabb=sheet.custom_aabb
   sheet.set_instance_shader_parameter("reef_length",spot.length)
   mist[i].set_instance_shader_parameter("reef_length",spot.length)
  mist[i].visible=distance<202.
  var level=0 if distance<56. else (1 if distance<160. else 2)
  if sheet.mesh!=lod[spot.index][level]:sheet.mesh=lod[spot.index][level]
  # Move each fine vertex onto its nearest coarser knot before changing
  # mesh. Both planes cover the same rectangle with the same diagonals.
  var morph:=Vector3.ZERO
  if (level==0 and distance>42.) or (level==1 and distance>126.):
   var coarse:PlaneMesh=lod[spot.index][level+1]
   var blend:=smoothstep(42.,56.,distance) if level==0 else smoothstep(126.,160.,distance)
   morph=Vector3(coarse.subdivide_width+1,coarse.subdivide_depth+1,blend)
  if morph!=morphs[i]:
   morphs[i]=morph
   sheet.set_instance_shader_parameter("reef_morph",morph)
  var layout:=span(p.x,spot.length,distance)
  if layout!=spans[i]:
   spans[i]=layout
   sheet.set_instance_shader_parameter("reef_span",layout)
  sheet.visible=true
  if distance>200. and absf(t-last_draw[i])<.066 and center.distance_squared_to(previous_center)<4.:continue
  refresh=true
  last_draw[i]=t
  write_row(spot,p,t,i,false)
 if refresh:
  _publish()
  profile.update(columns)
 previous_time=t
 previous_center=center

func _publish():
 columns.set_data(Break.SAMPLES,Break.NAMES.size(),false,Image.FORMAT_RGBAF,pixels.to_byte_array())

func write_row(spot:Break,p:Vector2,t:float,row:=-1,publish:=true):
 if row<0:row=spot.index
 var dst:=row*Break.SAMPLES
 # Transition each odd column into its coarser neighbours before skipping
 # it. Delay that one write until its right neighbour is available, so the
 # blend never costs another evaluation of the moving crest.
 var step:=spot.length/(Break.SAMPLES-1.)
 var layout:=layouts[row]
 layout.prepare(spot,step)
 var travel:=layout.travel
 var first:Break.Crest
 var second:Break.Crest
 var period:=spot.period
 var previous:=Color()
 var last:=0
 var pending:=-1
 var weight:=0.
 var exact:=Color()
 # A column outside either axis of a band cannot lie inside its
 # radius. Skip impossibilities before computing the exact distance.
 var side:=absf(p.y)
 var base:=1 if side<29. else (2 if side<68. else (4 if side<156. else 8))
 for j in range(0,Break.SAMPLES,base):
  var s:=j*step
  var along:=absf(s-p.x)
  if j%8 and (along>=156. or (j%4 and (along>=68. or (j%2 and along>=29.)))):continue
  var distance:=Vector2(s-p.x,p.y).length()
  var stride:=1 if distance<29. else (2 if distance<68. else (4 if distance<156. else 8))
  if j%stride:continue
  # A render row does not use the crest velocity or identity. Contiguous
  # samples usually share the same two crests. Resolve each pair once.
  var local_time:=t-travel[j]
  var id:=floori(local_time/period)
  if not first or id!=first.id:
   first=spot.crest(id)
   second=spot.crest(id+1)
  var left:=first.start+.21*sin(.038*s+first.bend)
  var right:=second.start+.21*sin(.038*s+second.bend)
  var a:=first
  var b:=second
  if local_time<left:
   b=a
   right=left
   a=spot.crest(id-1)
   left=a.offset(s)
  elif local_time>right:
   a=b
   left=right
   b=spot.crest(id+2)
   right=b.offset(s)
  var f:=inverse_lerp(left,right,local_time)
  var wave:=Vector4(-f*64.,a.size,0.,0.) if f<.5 else Vector4((1.-f)*64.,b.size,0.,0.)
  var w:=spot.section(s,t,wave)
  var far:=smoothstep(102.,263.,distance)
  var fade:=1.-smoothstep(475.,690.,distance)
  var column:=Color(w.x,w.y*fade*(1.-.73*far),w.z*(1.-far),w.w*(1.-far))
  if pending>=0:
   var blended:=exact.lerp(previous.lerp(column,.5),weight)
   for k in range(last+1,pending):
    pixels[dst+k]=previous.lerp(blended,float(k-last)/(pending-last))
   pixels[dst+pending]=blended
   previous=blended
   last=pending
   pending=-1
  if stride<8 and j%(2*stride)!=0:
   if stride==1:weight=smoothstep(23.,29.,distance)
   elif stride==2:weight=smoothstep(56.,68.,distance)
   else:weight=smoothstep(132.,156.,distance)
   if weight>0.:
    pending=j
    exact=column
    continue
  for k in range(last+1,j):
   pixels[dst+k]=previous.lerp(column,float(k-last)/(j-last))
  pixels[dst+j]=column
  previous=column
  last=j
 if publish:_publish()
