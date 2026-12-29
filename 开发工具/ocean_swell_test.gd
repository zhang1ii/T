extends SceneTree
# godot --headless --script 开发工具/ocean_swell_test.gd -- sandbox
# World-space CPU samples only. Use sea_benchmark.gd for rendered frame statistics.
const Ocean = preload("res://ocean_swell.gd")
const Break = preload("res://surf_break.gd")
const PORT := Vector2(5.,-54.)
const OPEN := Vector2(944.,521.)
const FAR := Vector2(12288.,-4096.)
const EXTRA := 512
var checks := 0
var failures := 0

func check(ok:bool,label:String):
 checks+=1
 if ok:return
 failures+=1
 if failures<=15:print("OCEAN FAIL ",label)

func _initialize():
 var sea:=Ocean.new()
 # A script error in a case also fails the run if it never reaches return true.
 check(replay(sea),"replay completed")
 check(phase_offsets(sea),"phase reconstruction completed")
 check(derivatives(sea),"waterline derivatives completed")
 check(propagation(sea),"propagation completed")
 check(transitions(sea),"region crossings completed")
 check(breakers(sea),"breakers completed")
 check(distance_run(sea),"far sailing completed")
 check(fields(sea),"local forces completed")
 check(stress(sea),"index and memory probes completed")
 print("OCEAN SWELL ",checks," checks, ",failures," failures")
 quit(1 if failures else 0)

func replay(sea:Ocean)->bool:
 var a:=Ocean.State.new()
 var b:=Ocean.State.new()
 var max_error:=0.
 for p in [PORT,Vector2.ZERO,OPEN,FAR,-FAR,sea.spots[0].at(116.,-2.),sea.spots[1].at(122.,6.)]:
  for t in [0.,11.268,53.81,21600.125]:
   sea.sample(p,t,a)
   check(is_finite(a.height) and a.normal.is_normalized() and a.normal.y>0. and a.velocity.is_finite(),"surface at %s, %s"%[p,t])
   check(a.direction.is_normalized() and a.wind.is_finite() and a.current.is_finite()
    and a.strength>=0. and a.roughness>=0. and a.breaking>=0. and a.breaking<=1.
    and a.depth>0. and a.foam>=0. and a.danger>=0.,"state at %s, %s"%[p,t])
   max_error=maxf(max_error,absf(a.height-sea.height(p,t)))
   # Evict the cached crests, reuse a destination from another region, rewind.
   sea.sample(p,t+1000.,b)
   sea.sample(OPEN,t+1001.,b)
   sea.sample(p,t,b)
   check(a.height==b.height and a.normal==b.normal and a.velocity==b.velocity
    and a.direction==b.direction and a.strength==b.strength and a.breaking==b.breaking
    and a.depth==b.depth and a.foam==b.foam and a.danger==b.danger
    and a.wind==b.wind and a.current==b.current and a.region==b.region and a.roughness==b.roughness,
    "deterministic replay at %s, %s"%[p,t])
 print("Height-only / full state max difference: ",max_error," m")
 check(max_error<.001,"height path agrees within 1 mm")
 return true

func phase_offsets(sea:Ocean)->bool:
 # Reconstruct spectral phase from staged shader parameters on both sides
 # of the local-origin and time-epoch boundaries. No GPU draw is involved.
 var material:=ShaderMaterial.new()
 var error:=0.
 for p in [FAR-Vector2.ONE*.01,FAR,-FAR-Vector2.ONE*.01,-FAR]:
  for t in [23039.999,23040.001]:
   sea.bind_spectrum([material],p,t)
   var motion:PackedVector2Array=material.get_shader_parameter("motion")
   var waves:PackedVector4Array=material.get_shader_parameter("waves")
   var offset:Vector2=p-material.get_shader_parameter("wave_origin")
   if waves!=sea.waves or motion.size()!=waves.size():return false
   for i in waves.size():
    var w:=waves[i]
    var global:float=w.z*(p.x*w.x+p.y*w.y)-sea.motion[i].x*t+sea.motion[i].y
    var local:float=w.z*(offset.x*w.x+offset.y*w.y)-motion[i].x*(t-sea.spectrum_epoch)+motion[i].y
    error=maxf(error,absf(angle_difference(global,local)))
 print("Staged spectral phase max error: ",error," rad")
 check(error<.0001,"world phase survives origin and epoch changes")
 return true

func derivatives(sea:Ocean)->bool:
 var reef:Break=sea.spots[1]
 var water:=Ocean.State.new()
 var worst_angle:=0.
 var worst_speed:=0.
 const N=240
 for center in [PORT,OPEN,FAR,Vector2(141.,-209.),reef.at(128.,70.),reef.at(482.,83.),reef.at(128.,4.)]:
  var angle:=0.
  var speed:=0.
  for i in N:
   var p:Vector2=center+4.6*Vector2.from_angle(i*.5913)
   var t:=i*.1713+103.
   sea.sample(p,t,water)
   # Divide by the actual separation, including float rounding at 12 km.
   var x:=Vector2(.02,0.)
   var z:=Vector2(0.,.02)
   var sx:=(sea.height(p+x,t)-sea.height(p-x,t))/((p+x).x-(p-x).x)
   var sz:=(sea.height(p+z,t)-sea.height(p-z,t))/((p+z).y-(p-z).y)
   var vy:=(sea.height(p,t+.005)-sea.height(p,t-.005))/.01
   angle+=pow(water.normal.angle_to(Vector3(-sx,1.,-sz).normalized()),2)
   speed+=pow(water.velocity.y-vy,2)
  worst_angle=maxf(worst_angle,rad_to_deg(sqrt(angle/N)))
  worst_speed=maxf(worst_speed,sqrt(speed/N))
 print("Worst regional RMS normal / vertical velocity errors: %.4f deg / %.4f m/s"%[worst_angle,worst_speed])
 # The solver differentiates the steep lip over a wider patch than this probe.
 check(worst_angle<2. and worst_speed<.25,"normal and vertical motion agree with independent height samples")
 return true

func propagation(sea:Ocean)->bool:
 var water:=Ocean.State.new()
 var port:=0.
 var offshore:=0.
 var ahead:=0.
 var behind:=0.
 const COUNT=768
 for j in COUNT:
  var t:=j*.173
  sea.sample(OPEN,t,water)
  port+=pow(sea.height(PORT,t),2)
  offshore+=water.height*water.height
  # A travelling swell should resemble a point down-wave in the future
  # more closely than an equidistant point behind it.
  var step:=water.direction*6.
  ahead+=pow(sea.height(OPEN+step,t+.6)-water.height,2)
  behind+=pow(sea.height(OPEN-step,t+.6)-water.height,2)
 print("RMS height port/open %.3f / %.3f m, 6 m lag error downstream/upstream %.3f / %.3f m"%[sqrt(port/COUNT),sqrt(offshore/COUNT),sqrt(ahead/COUNT),sqrt(behind/COUNT)])
 check(offshore>port,"port is more sheltered than open water")
 check(ahead<behind,"swell travels in reported direction")
 return true

func transitions(sea:Ocean)->bool:
 var a:=Ocean.State.new()
 var b:=Ocean.State.new()
 var count:=0
 var jump:=0.
 var current_jump:=0.
 # Bisect each change in region ID. Physical fields must blend across it.
 var reef:Break=sea.spots[1]
 for line in [[PORT,Vector2.RIGHT],[reef.at(127.,-260.),reef.side]]:
  var start:Vector2=line[0]
  var axis:Vector2=line[1]
  for i in 540:
   var lo:=start+axis*i
   var hi:=lo+axis
   sea.sample(lo,21.4,a)
   sea.sample(hi,21.4,b)
   if a.region==b.region:continue
   count+=1
   var region:=a.region
   for k in 10:
    var mid:=(lo+hi)*.5
    sea.sample(mid,21.4,b)
    if b.region==region:lo=mid
    else:hi=mid
   sea.sample(lo,21.4,a)
   sea.sample(hi,21.4,b)
   jump=maxf(jump,absf(a.height-b.height))
   current_jump=maxf(current_jump,a.current.distance_to(b.current))
 # At the edge of the expensive fold calculation the incoming packet is
 # still running. Its undertow must not switch on/off with the fold.
 for spot:Break in sea.spots:
  var t:=spot.arrival(6,128.)+1.
  for u in [-86.,-19.,36.,157.]:
   sea.sample(spot.at(128.,u-.001),t,a)
   sea.sample(spot.at(128.,u+.001),t,b)
   jump=maxf(jump,absf(a.height-b.height))
   current_jump=maxf(current_jump,a.current.distance_to(b.current))
 print("Region crossings %d, max step over 1-2 mm: %.5f m, current %.5f m/s"%[count,jump,current_jump])
 check(count>=2 and jump<.01 and current_jump<.01,"continuous waterline and current across regions")
 return true

func breakers(sea:Ocean)->bool:
 var water:=Ocean.State.new()
 for spot:Break in sea.spots:
  var s:=128.
  # The same incoming crest passes two points before the fold.
  var lag:=0.
  var simultaneous:=0.
  for k in 256:
   var t:=k*.271
   var initial:=sea.height(spot.at(s,58.),t)
   var next:=spot.at(s,40.)
   lag+=pow(initial-sea.height(next,t+18./7.7),2)
   simultaneous+=pow(initial-sea.height(next,t),2)
  check(lag<simultaneous,"swell approaches "+spot.NAMES[spot.index])
  var height:=0.
  var foam:=0.
  var gap:=0.
  for j in 12:
   var t:=spot.arrival(j,s)
   var mid:=.5*(t+spot.arrival(j+1,s))
   var p:=spot.at(s,spot.sample(s,t).x+8.)
   height+=sea.height(p,t)-sea.height(p,mid)
   gap=maxf(gap,absf(sea.height(p,mid-.0001)-sea.height(p,mid+.0001)))
   for u in [-4.,0.,4.,8.]:
    sea.sample(spot.at(s,u),t+.8,water)
    foam=maxf(foam,water.breaking)
  print(spot.NAMES[spot.index]," mean peak-trough %.2f m, max breaking %.3f, crest handoff %.5f m"%[height/12.,foam,gap])
  check(height/12.>spot.height*.25 and foam>0.,"crest reaches reef at forecast times")
  check(gap<.01,"continuous across successive crest IDs")
 return true

func distance_run(sea:Ocean)->bool:
 # Traverse 12,288 m in 1/3 m steps at 20 m/s. No active breakers on this leg.
 var water:=Ocean.State.new()
 var previous:=sea.height(Vector2(0.,FAR.y),0.)
 var max_step:=0.
 for frame in range(1,36865):
  var p:=Vector2(frame/3.,FAR.y)
  sea.sample(p,frame/60.,water)
  if not is_finite(water.height) or not water.normal.is_normalized() or not water.velocity.is_finite():return false
  max_step=maxf(max_step,absf(water.height-previous))
  previous=water.height
 print("12.288 km open-water track, max 60 Hz height step %.4f m"%max_step)
 check(max_step<1./3. and is_equal_approx(previous,sea.height(FAR,614.4)),"no open-water step steeper than the distance travelled, endpoint matches")
 return true

func timed_pass(sea:Ocean,points:PackedVector2Array,water:Ocean.State)->float:
 var start:=Time.get_ticks_usec()
 for j in points.size():sea.sample(points[j],j/60.,water)
 return float(Time.get_ticks_usec()-start)/points.size()

func stress(sea:Ocean)->bool:
 var loaded:=Ocean.new()
 var water:=Ocean.State.new()
 var misses:=0
 for j in EXTRA:
  var spot:=Break.new(j%2)
  spot.origin=Vector2((j%32-15.5)*1536.,(9+floori(j/64.))*(1536. if j%64<32 else -1536.))
  loaded.add_spot(spot)
 for j in range(2,EXTRA+2):
  var reef:Break=loaded.spots[j]
  for s in [22.,128.,reef.length-58.]:
   if loaded.nearby(reef.at(s,-12.))!=reef:misses+=1
  if loaded.nearby(reef.at(128.,-350.))!=null:misses+=1
  if reef not in loaded.visible_spots(reef.at(128.,-600.)):misses+=1
  if reef in loaded.visible_spots(PORT):misses+=1
  var p:=reef.at(128.,8.)
  var t:=reef.arrival(2,128.)
  if loaded.height(p,t)-sea.height(p,t)<reef.height*.25:misses+=1
 check(misses==0,"translated reef lookup/height misses %d"%misses)

 # Alternate measurements on identical queries to reduce warmup and load bias.
 var points:=PackedVector2Array()
 for j in 4096:
  var p:Vector2=sea.spots[j%2].at(50.+j%233,j%53-21.)
  if j%4==0:p=FAR+Vector2(j,0.)
  elif j%4==1:p=OPEN+Vector2(0.,j)
  points.append(p)
  if j%71==0:check(loaded.height(p,j/60.)==sea.height(p,j/60.),"unrelated reefs leave local water unchanged")
 timed_pass(sea,points,water)
 timed_pass(loaded,points,water)
 var small:=PackedFloat64Array()
 var large:=PackedFloat64Array()
 for k in 5:
  if k%2==0:
   small.append(timed_pass(sea,points,water))
   large.append(timed_pass(loaded,points,water))
  else:
   large.append(timed_pass(loaded,points,water))
   small.append(timed_pass(sea,points,water))
 small.sort()
 large.sort()
 print("Median CPU us/full sample, 2 vs 514 reefs: %.3f / %.3f (%.2fx)"%[small[2],large[2],large[2]/small[2]])
 # Gross regression guard only. Absolute CPU timings vary by device.
 check(large[2]<small[2]*8.,"adding 512 unloaded reefs does not trigger a full scan")
 return soak(loaded,water)

func soak(sea:Ocean,water:Ocean.State)->bool:
 # Warm each bounded crest ring before measuring retained solver memory.
 for spot:Break in sea.spots:
  for j in 24:sea.sample(spot.at(128.,0.),j*spot.period,water)
 var heap:=OS.get_static_memory_usage()
 var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
 # One simulated hour at 30 Hz, visiting a different reef every 6 s.
 for frame in 108000:
  var spot:Break=sea.spots[floori(frame/180.)%sea.spots.size()]
  var p:=spot.at(128.,-175.-180.*cos(TAU*frame/180.))
  sea.sample(p,frame/30.,water)
  if not is_finite(water.height):return false
 var retained:=OS.get_static_memory_usage()-heap
 var extra_objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
 print("600 simulated reef visits over 1 h: object delta ",extra_objects,", static memory delta ",retained," bytes" if heap else " (counter unavailable)")
 check(extra_objects<32 and retained<65536,"bounded memory after repeated reef visits")
 return true

func fields(sea:Ocean)->bool:
 var point:=FAR+Vector2.RIGHT*15.
 var quiet:=sea.state_at(point,4.)
 sea.weather.set_field(&"front",FAR,120.,Vector2.RIGHT*15.,Vector2.UP*2.,6.,.7)
 var storm:=sea.state_at(point,4.)
 check(storm.current.y-quiet.current.y>3. and storm.wind.x-quiet.wind.x>12.,"wind and rotating current")
 check(storm.velocity.z-quiet.velocity.z>3. and storm.height==quiet.height,"current drives hull without reseting the swell")
 check(sea.state_at(FAR,4.).velocity.is_finite(),"finite vortex centre")
 check(sea.state_at(point,4.).danger>.5,"localized hazard")
 var edge:=FAR+Vector2(120.,0.)
 var before:=sea.state_at(edge,4.)
 sea.weather.set_field(&"front",PORT,87.,Vector2.DOWN,Vector2.RIGHT)
 check(sea.state_at(point,4.).velocity==quiet.velocity and sea.state_at(edge,4.).wind==before.wind,"moving storm releases previous cells")
 sea.weather.remove(&"front")
 check(sea.weather.cells.is_empty() and sea.weather.fields.is_empty(),"event removed without orphan cells")
 return true
