extends SceneTree
# godot --headless --script 开发工具/ocean_fields_test.gd -- sandbox
# Exercise real sheet, spray and texture bindings without loading a save.
const Ocean=preload("res://ocean_swell.gd")
const Break=preload("res://surf_break.gd")
const Pilot=preload("res://pilot.gd")
const Sea=preload("res://surf_sea.gd")
const REMOTE=Vector2(-16384.,-8192.)
var errors:=[]
var checks:=0

class Host:
 var ocean:=Ocean.new()
 var nav:=Pilot.new()
 var sea_mat:=ShaderMaterial.new()
 var clock:=8.
 var evening:=false
 func tex(_name):return null

func check(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(label)

func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 call_deferred("run")

func pair(g:Host,sea:Sea,index:int,origin:Vector2):
 var first:=Break.new(index)
 first.origin=origin
 var second:=Break.new(index)
 second.origin=first.at(0.,62.)
 second.period+=.52
 var center:=first.at(120.,31.)
 g.clock=first.arrival(4,120.)
 sea.update(center)
 check(sea.assigned==[null,null],"empty remote cell")
 g.ocean.add_spot(first)
 sea.update(center)
 check(first in sea.assigned,"new reef bound at fixed time and position")
 g.clock+=.05
 sea.update(center)
 check(first in sea.assigned,"new reef bound while stationary")
 g.ocean.add_spot(second)
 # The two lines are 62 m apart. Crossing the bisector by 2 cm must not
 # drop either wave packet, or sample the other wave's row.
 var prior:Break
 var missing:=0.
 for p in [first.at(120.,30.99),first.at(120.,31.01)]:
  sea.update(p)
  check(first in sea.assigned and second in sea.assigned,"co-visible repeated template")
  check(g.sea_mat.get_shader_parameter("set_count")==2 and sea.spray.get_shader_parameter("set_count")==2,"both incoming packets")
  if prior:check(sea.assigned[0]==prior,"stable row across bisector")
  prior=sea.assigned[0]
  for i in 2:
   var spot:Break=sea.assigned[i]
   if not spot:continue
   var sheet:MeshInstance3D=sea.sheets[i]
   var spray:MultiMeshInstance3D=sea.mist[i]
   check(sheet.mesh==sea.lod[spot.index][0] and sheet.custom_aabb.size.z==spot.length,"slot uses template shape")
   check(spray.multimesh.instance_count==ceili(23.*spot.length) and spray.custom_aabb==sheet.custom_aabb,"slot uses template spray")
   check(sheet.get_instance_shader_parameter("break_index")==i and spray.get_instance_shader_parameter("break_index")==i,"sheet and spray use their own profile row")
   check(sheet.get_instance_shader_parameter("reef_length")==spot.length and spray.get_instance_shader_parameter("reef_length")==spot.length,"template length")
   check(sheet.position.distance_to(g.nav.world(spot.at(spot.length*.5,0.)))<.01,"local transform")
   var j:=roundi(120.*(Break.SAMPLES-1.)/(spot.length*8.))*8
   var w:=spot.sample(spot.length*j/(Break.SAMPLES-1.),g.clock)
   var sample:=sea.columns.get_pixel(j,i)
   check(absf(sample.g-w.y)<.001 and absf(sample.b-w.z)<.001,"profile published into correct row")
  for reef:Break in [first,second]:
   if reef not in sea.assigned:missing=maxf(missing,absf(reef.incoming(reef.local(p),g.clock).x))
 var crest:=first.at(120.,7.)
 var before:=g.ocean.height(crest,g.clock)
 g.ocean.add_spot(first)
 var after:=g.ocean.height(crest,g.clock)
 print("Template ",index,", missing approach ",missing," m, repeat registration height delta ",absf(before-after)," m")
 check(before==after and g.ocean.spots.size()==4,"duplicate load rejected")
 var moved:=first.origin+Vector2(1800.,2200.)
 var previous:=first.at(128.,-12.)
 first.origin=moved
 g.ocean.add_spot(first)
 sea.update(center)
 check(first not in sea.assigned and first not in g.ocean.visible_spots(previous),"old location released")
 check(g.ocean.nearby(previous)==null and g.ocean.nearby(first.at(128.,-12.))==first,"moved reef reindexed")
 sea.update(first.at(128.,-12.))
 check(sea.assigned[index]==first and g.sea_mat.get_shader_parameter("set_count")==1,"single template slot restored")
 check(g.ocean.remove_spot(first) and g.ocean.remove_spot(second),"unload both")
 sea.update(first.at(128.,-12.))
 check(sea.assigned==[null,null] and g.sea_mat.get_shader_parameter("set_count")==0,"stationary unload")
 check(not g.ocean.remove_spot(first) and not g.ocean.remove_spot(g.ocean.spots[index]),"ignore duplicate unload and protect chart destinations")

func retire(g:Host,sea:Sea)->WeakRef:
 var copy:=Break.new(0)
 copy.origin=REMOTE
 g.ocean.add_spot(copy)
 sea.update(REMOTE)
 var tag:WeakRef=weakref(copy)
 g.ocean.remove_spot(copy)
 sea.update(REMOTE)
 return tag

func cache(sea:Ocean):
 var copy:=Break.new(0)
 copy.origin=REMOTE
 sea.add_spot(copy)
 sea.spots[0].arrival(13,102.)
 sea.remove_spot(copy)
 copy.period+=.52
 sea.add_spot(copy)
 var expected:=Break.new(0)
 expected.period=copy.period
 check(copy.arrival(13,102.)==expected.arrival(13,102.),"unloaded copy can change its period")
 copy.arrival(14,102.)
 check(sea.spots[0].arrival(14,102.)==Break.new(0).arrival(14,102.),"period change leaves chart template intact")
 sea.remove_spot(copy)

func fields(sea:Ocean):
 var base:=sea.state_at(REMOTE,3.)
 var missed:=0
 var worst:=.0
 for i in 256:
  # A translating vortex crosses positive and negative cell boundaries.
  var center:=Vector2(128.*(i-127),-16384.)
  var point:=center+Vector2(24.,0.)
  var quiet:=sea.state_at(point,3.)
  sea.weather.set_field(&"eye",center,48.,Vector2(4.,.0),Vector2(.0,2.),6.,.8)
  var sample:=sea.state_at(point,3.)
  var error:=(sample.current-quiet.current).distance_to(Vector2(0.,4.))
  worst=maxf(worst,error)
  if error>.00001 or sample.height!=quiet.height or absf(sample.danger-.4)>.00001:missed+=1
  if (sample.wind-quiet.wind).distance_to(Vector2(2.,0.))>.00001:missed+=1
  if sea.weather.cells.size()!=4:missed+=1
  if sea.state_at(REMOTE,3.).velocity!=base.velocity:missed+=1
 print("256 moving fields, ",missed," issues, max current error ",worst," m/s")
 check(missed==0,"wind, current, height and danger follow field")
 sea.weather.set_field(&"eye",REMOTE,0.,Vector2.ZERO,Vector2.ZERO)
 check(sea.weather.cells.is_empty() and sea.weather.fields.is_empty(),"no event retained")

func spray_wind(g:Host,sea:Sea):
 var reef:=g.ocean.spots[1]
 var p:=reef.at(reef.length*.5,0.)
 var wind:=Vector2(10.,-4.)
 sea.update(p)
 check(not sea.wind_map,"calm seas need no extra upload")
 var quiet:=g.ocean.state_at(p,g.clock)
 g.ocean.weather.set_field(&"squall",p,36.,wind,Vector2.ZERO)
 sea.update(p)
 var at:=sea.wind_strip.get_pixel(Sea.WIND_SAMPLES/2,1)
 var extra:=g.ocean.state_at(p,g.clock).wind-quiet.wind
 check(extra.is_equal_approx(wind) and Vector2(at.r,at.g).is_equal_approx(extra),"spray and probes agree on crest wind")
 check(sea.spray.get_shader_parameter("gusting") and sea.spray.get_shader_parameter("gust_map")==sea.wind_map,"wind map bound")
 var map:=sea.wind_map
 g.ocean.weather.set_field(&"squall",p,36.,-wind,Vector2.ZERO)
 sea.update(p)
 at=sea.wind_strip.get_pixel(Sea.WIND_SAMPLES/2,1)
 check(Vector2(at.r,at.g).is_equal_approx(-wind) and map==sea.wind_map,"update in place during still frame")
 g.ocean.weather.remove(&"squall")
 sea.update(p)
 check(not sea.spray.get_shader_parameter("gusting"),"removed forcing also releases spray")

func run():
 var g:=Host.new()
 var sea:=Sea.new()
 g.nav.point=REMOTE
 root.add_child(sea)
 sea.setup(g)
 var slots:=sea.sheets.duplicate()
 var profile:=sea.profile
 var cells:=g.ocean.cells.size()
 var views:=g.ocean.views.size()
 for i in 2:pair(g,sea,i,REMOTE+Vector2(i*2100.,0.))
 for j in 256:
  var extra:=Break.new(j%2)
  extra.origin=REMOTE+Vector2(43.*j,61.*j)
  g.ocean.add_spot(extra)
  g.ocean.remove_spot(extra)
 check(g.ocean.cells.size()==cells and g.ocean.views.size()==views and g.ocean.spots.size()==2,"no retained chart cells")
 sea.update(Vector2.ZERO)
 for i in 2:
  check(sea.assigned[i]==g.ocean.spots[i] and sea.sheets[i].mesh.size.y==g.ocean.spots[i].length,"default slots restored")
 check(sea.profile==profile and sea.sheets==slots and sea.columns.get_height()==2,"pool and two-row texture reused")
 var retired:=retire(g,sea)
 check(not retired.get_ref(),"unloaded reef released at fixed position")
 cache(g.ocean)
 fields(g.ocean)
 spray_wind(g,sea)
 sea.free()
 g.nav.point=Vector2.ZERO
 g.sea_mat=ShaderMaterial.new()
 sea=Sea.new()
 root.add_child(sea)
 sea.setup(g)
 check(g.sea_mat.get_shader_parameter("wave_origin")==Vector2.ZERO and sea.spray.get_shader_parameter("waves")==g.ocean.waves,"fresh materials receive cached spectrum")
 print("OCEAN FIELDS ",checks," checks, ",errors.size()," issues ",errors)
 sea.free()
 quit(1 if errors else 0)
