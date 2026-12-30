extends RefCounted
# East/south chart metres and absolute simulation seconds. No camera, hull or
# player input enters a query. The first three spectral lines carry the swell.
const Break=preload("res://surf_break.gd")
const Pilot=preload("res://pilot.gd")
const LENGTHS=[113.,76.,43.,36.,23.4,16.9,12.6,9.73,7.63,6.17,4.87,3.8,2.77,2.14,1.67]
const AMPLITUDES=[.51,.285,.175,.101,.079,.049,.048,.042,.034,.029,.026,.023,.017,.013,.012]
const HEADINGS=[38.,63.,-23.,47.,-13.,76.,12.,32.,98.,-28.,72.,11.,140.,34.,87.]
# Radius in metres for harbour shelter, offshore exposure and coral shallows.
const SHELF=Vector4(15.,77.,66.,258.)
const CORAL=Vector2(34.,87.)
const TRADE_WIND=Vector2(3.42,1.48)
const DRIFT=Vector2(.19,-.085)
const CELL=128.
const REACH=157.
const EMPTY=[]
const VIEW_CELL=512.
const VIEW_RADIUS=700.
enum Region { PORT, SHALLOWS, REEF, COAST, OPEN, SOUTH, OUTER }

class State:
 var height:=0.
 var normal:=Vector3.UP
 var velocity:=Vector3.ZERO
 var direction:=Vector2.RIGHT
 var strength:=0.
 var breaking:=0.
 var region:=Region.COAST
 var roughness:=0.
 var wind:=Vector2.ZERO
 var current:=Vector2.ZERO
 var depth:=0.
 var foam:=0.
 var danger:=0.

var weather=preload("res://ocean_weather.gd").new()
# Chart XZ, inverse weather-front radius, peak energy. A zero inverse
# radius is a uniform preset. Keep the spectral gain identical on the GPU.
var squall:=Vector4.ZERO
var gust:=Vector2.ZERO
var waves:=PackedVector4Array()
var motion:=PackedVector2Array()
var spots:Array[Break]=[]
var cells:={}
var views:={}
var locations:={}
var spot_revision:=0
var spectrum_origin:=Vector2.INF
var spectrum_epoch:=-INF

func _init():
 for i in LENGTHS.size():
  var k:float=TAU/LENGTHS[i]
  var a:=deg_to_rad(HEADINGS[i])
  waves.append(Vector4(cos(a),sin(a),k,AMPLITUDES[i]))
  var j:=i-3
  motion.append(Vector2(sqrt(9.81*k),fmod(13.45*j*j+1.6*j,TAU)))
 for i in Break.NAMES.size():add_spot(Break.new(i))

# Index expanded chart bounds once. Hot queries do a single hash lookup,
# even with hundreds of reefs. Rendering uses separate larger neighbourhoods.
func add_spot(spot:Break):
 # Shape and period stay fixed after creation. Re-register an instance
 # after changing its origin, removing its old cell references in the
 # same call. Replaying a load event must not double its wave forces.
 if locations.has(spot):
  if locations[spot]==spot.origin:return
  _place(spot,locations[spot],true)
 else:
  # Translations with the same period can share one crest ring.
  if spot.index<spots.size() and spots[spot.index].period==spot.period:
   spot.crests=spots[spot.index].crests
  spots.append(spot)
 locations[spot]=spot.origin
 _place(spot,spot.origin,false)
 spot_revision+=1

func remove_spot(spot:Break)->bool:
 # The two chart destinations are permanent. Only unload their copies.
 if not locations.has(spot) or spot==spots[spot.index]:return false
 _place(spot,locations[spot],true)
 locations.erase(spot)
 spots.erase(spot)
 # Detach before an unloaded instance can be reused with a new period.
 spot.crests=[]
 spot.crests.resize(spots[spot.index].crests.size())
 spot_revision+=1
 return true

func _place(spot:Break,origin:Vector2,erase:bool):
 var end:=origin+spot.line*spot.length
 var lo:=origin.min(end)
 var hi:=origin.max(end)
 # The incoming envelope also extends 41 m beyond each end of the line.
 _index(cells,spot,lo,hi,CELL,ceilf(sqrt(REACH*REACH+41.*41.)),erase)
 _index(views,spot,lo,hi,VIEW_CELL,VIEW_RADIUS,erase)

func _index(grid:Dictionary,spot:Break,lo:Vector2,hi:Vector2,size:float,pad:float,erase:bool):
 var start:=Vector2i(((lo-Vector2.ONE*pad)/size).floor())
 var stop:=Vector2i(((hi+Vector2.ONE*pad)/size).floor())
 for x in range(start.x,stop.x+1):
  for y in range(start.y,stop.y+1):
   var key:=Vector2i(x,y)
   if erase:
    grid[key].erase(spot)
    if grid[key].is_empty():grid.erase(key)
   else:
    if not grid.has(key):grid[key]=[]
    grid[key].append(spot)

func visible_spots(p:Vector2)->Array:
 return views.get(Vector2i((p/VIEW_CELL).floor()),EMPTY)

func nearby(p:Vector2)->Break:
 for spot:Break in cells.get(Vector2i((p/CELL).floor()),EMPTY):
  if spot.near(p):return spot
 return null

# Reduce phase around a local origin *before* converting to GPU floats.
# Crossing a grid or time boundary never starts a fresh wave.
static func epoch_at(t:float)->float:
 return floorf(t/128.)*128.

func bind_spectrum(materials:Array,p:Vector2,t:float,fresh:=false):
 var origin:=(p/256.).floor()*256.
 var epoch:=epoch_at(t)
 if not fresh and origin==spectrum_origin and epoch==spectrum_epoch:return
 spectrum_origin=origin
 spectrum_epoch=epoch
 var phases:=motion.duplicate()
 for i in waves.size():
  var w:=waves[i]
  var m:=motion[i]
  phases[i]=Vector2(m.x,fposmod(w.z*(origin.x*w.x+origin.y*w.y)-m.x*epoch+m.y,TAU))
 for mat:ShaderMaterial in materials:
  mat.set_shader_parameter("shelf",SHELF)
  mat.set_shader_parameter("bay",Pilot.CENTER)
  mat.set_shader_parameter("coral",Vector4(Pilot.ROCK.x,Pilot.ROCK.y,CORAL.x,CORAL.y))
  mat.set_shader_parameter("waves",waves)
  mat.set_shader_parameter("squall",squall)
  mat.set_shader_parameter("motion",phases)
  mat.set_shader_parameter("wave_origin",origin)
  mat.set_shader_parameter("pier",PackedVector2Array(Pilot.BERTH))

# Bathymetry proxy outside the surveyed beach. z is proximity to the
# skerries. Keep this and the spectral loop in ocean_swell.gdshaderinc paired.
static func coast(p:Vector2)->Vector3:
 var port:=minf(p.distance_squared_to(Pilot.BERTH[0]),minf(p.distance_squared_to(Pilot.BERTH[1]),p.distance_squared_to(Pilot.BERTH[2])))
 var shelter:=smoothstep(SHELF.x,SHELF.y,sqrt(port))
 var offshore:=smoothstep(SHELF.z,SHELF.w,p.distance_to(Pilot.CENTER))
 var coral:=1.-smoothstep(CORAL.x,CORAL.y,p.distance_to(Pilot.ROCK))
 return Vector3(shelter,offshore,coral)

static func _edge(a:float,b:float,x:float)->float:
 var u:=clampf((x-a)/(b-a),0.,1.)
 return 6.*u*(1.-u)/(b-a)

# Convenience for an occasional inspection. Physics and other hot callers
# pass their own State to sample() and reuse it across probes and frames.
func state_at(p:Vector2,t:float)->State:
 var state:=State.new()
 sample(p,t,state)
 return state

func height(p:Vector2,t:float)->float:
 return sample(p,t,null)

func sample(p:Vector2,t:float,out:State)->float:
 var zone:=coast(p)
 var energy:=zone.x*(.078+.922*zone.y)*(1.-.62*zone.z)
 var chop:=.68+.32*zone.x
 var front:=0.
 if squall.w>0.:
  front=1.-smoothstep(.08,1.,p.distance_to(Vector2(squall.x,squall.y))*squall.z)
  energy*=1.+.52*front*squall.w
  chop*=1.+.29*front*squall.w*(.36+.64*zone.x)
 var slope:=Vector2.ZERO
 var flow:=Vector2.ZERO
 var vertical:=0.
 var y:=0.
 for i in waves.size():
  var w:=waves[i]
  var m:=motion[i]
  var phase:=w.z*(p.x*w.x+p.y*w.y)-m.x*t+m.y
  var amp:=w.w*(energy if i<3 else chop)
  var h:=amp*sin(phase)
  # A second harmonic narrows crests without displacing the contact point.
  y+=h+w.z*(h*h-.5*amp*amp)
  if out:
   var deriv:=amp*cos(phase)*(1.+2.*w.z*h)
   slope.x+=deriv*w.z*w.x
   slope.y+=deriv*w.z*w.y
   vertical-=deriv*m.x
   flow.x+=w.x*m.x*h
   flow.y+=w.y*m.x*h
 if out:
  out.region=Region.OPEN if zone.y>.5 else Region.COAST
  if zone.z>.43:out.region=Region.REEF
  if zone.x<.36:out.region=Region.SHALLOWS
  if zone.x<.025 and p.distance_to(Pilot.BERTH[2])>22.:out.region=Region.PORT
  out.current=DRIFT*(.09*zone.x+.91*energy)
  out.wind=TRADE_WIND*(.55+.45*zone.x+energy)
  out.depth=lerpf(2.2,6.4+49.*zone.y,zone.x)*(1.-.86*zone.z)
  out.direction=Vector2(waves[0].x,waves[0].y)
  out.strength=.33*chop+1.53*energy
  out.roughness=.19*chop+.32*energy
  out.breaking=0.
  out.danger=0.
  out.foam=.045*chop
 for reef:Break in cells.get(Vector2i((p/CELL).floor()),EMPTY):
  var q:=reef.local(p)
  if q.y<=-86. or q.y>=REACH or q.x<=-41. or q.x>=reef.length+41.:continue
  var approach:=reef.incoming(q,t)
  var wall:=Vector4.ZERO
  var lift:=0.
  if q.x>0. and q.x<reef.length and q.y> -19. and q.y<36.:
   wall=reef.sample(q.x,t)
   lift=Break.waterline(q.y-wall.x,wall)
  y+=approach.x+lift
  if not out:continue
  # Incoming fronts refract towards the shallow shelf; the bore carries
  # momentum past the lip, then the undertow returns along the trough.
  var dir:=(reef.line*.46-reef.side).normalized()
  var u:=q.y-wall.x
  var breaking:=wall.z*smoothstep(-15.,-5.,u)*(1.-smoothstep(3.,14.,u))
  var power:=smoothstep(.15,9.,wall.y)*smoothstep(-16.,-3.,u)*(1.-smoothstep(7.,23.,u))
  var local:=maxf(approach.w,power)
  var bore:=power*(1.3+4.1*wall.z+2.6*wall.w)
  flow+=dir*(approach.x*TAU/reef.period+bore)
  var slow:=1.+Break.SLOWDOWN*maxf(0.,q.x-reef.length+Break.SHOAL)/Break.SHOAL
  var du:=_edge(-86.,-8.,q.y)-_edge(58.,157.,q.y)
  var ds:=_edge(-41.,29.,q.x)-_edge(-41.,29.,reef.length-q.x)
  var bank:=smoothstep(-41.,29.,minf(q.x,reef.length-q.x))
  var cross_fade:=smoothstep(-86.,-8.,q.y)*(1.-smoothstep(58.,157.,q.y))
  slope+=reef.side*(approach.z/7.7+du*bank*approach.y)
  slope+=reef.line*(ds*cross_fade*approach.y-approach.z*slow/reef.speed)
  vertical+=approach.z
  if wall.y>.001:
   # Only differentiate the rapidly changing fold inside its footprint.
   # Reuse the column across the reef rather than resampling the spectrum.
   var across:=Break.waterline(u+.032,wall)-Break.waterline(u-.032,wall)
   var along:=reef.water_at(q.x+.032,q.y,t)-reef.water_at(q.x-.032,q.y,t)
   slope+=(reef.side*across+reef.line*along)/.064
   vertical+=(reef.water_at(q.x,q.y,t+.006)-reef.water_at(q.x,q.y,t-.006))/.012
  out.current+=reef.side*approach.w*(.16+.39*wall.w*power)
  out.wind=out.wind.lerp(-dir*7.2,local)
  out.direction=out.direction.lerp(dir,local).normalized()
  out.strength+=2.*approach.w+wall.y*power
  out.breaking=maxf(out.breaking,breaking)
  out.foam+=.85*breaking+.12*local
  out.danger=maxf(out.danger,local*.32+breaking*.65)
  out.roughness=minf(1.,out.roughness+.25*local+.3*breaking)
  out.depth=lerpf(out.depth,4.,local)
  if local>.18:out.region=Region.SOUTH if reef.index==0 else Region.OUTER
 if out:
  out.height=y
  out.normal=Vector3(-slope.x,1.,-slope.y).normalized()
  if front>0.:
   out.wind+=gust*front
   out.current+=gust*(.055*zone.x*front)
   out.danger=maxf(out.danger,.69*front*squall.w*zone.x)
   out.foam+=.16*front*squall.w*zone.x
  if not weather.cells.is_empty():weather.apply(p,out)
  flow+=out.current
  out.velocity=Vector3(flow.x,vertical,flow.y)
 return y
