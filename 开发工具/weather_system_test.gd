extends SceneTree
# godot --headless --script 开发工具/weather_system_test.gd -- sandbox
# Exercise the live scene's controls and material bindings. For the two
# long passages advance only simulation time, without waiting for draws.
const Weather=preload("res://weather_system.gd")
const Ocean=preload("res://ocean_swell.gd")
const Pilot=preload("res://pilot.gd")
const Motion=preload("res://boat_motion.gd")
var g
var w:Weather
var checks:=0
var errors:Array[String]=[]

func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 call_deferred("run")

func check(ok:bool,label:String):
 checks+=1
 if not ok:errors.append(label)

func tap(key:Key):
 var e:=InputEventKey.new()
 e.physical_keycode=key
 e.pressed=true
 g._unhandled_input(e)
 e.echo=true
 g._unhandled_input(e)
 e.echo=false
 e.pressed=false
 g._unhandled_input(e)

func weather_keys()->bool:
 check(w.mode==Weather.Mode.AUTO and w.label().contains("晴朗"),"starts clear in auto")
 check(not g.env.fog_enabled and w.wind==Ocean.TRADE_WIND,"fair sky and trade wind")
 tap(KEY_Y)
 check(w.mode==Weather.Mode.CLEAR,"physical key, echo and release cycle once")
 tap(KEY_F1)
 tap(KEY_Y)
 check(g.voyage.panel==g.voyage.HELP and w.mode==Weather.Mode.CLEAR,"help keeps preset")
 tap(KEY_ESCAPE)
 tap(KEY_Y)
 check(w.mode==Weather.Mode.CLOUD and w.cloud==0.,"no instantaneous cloud jump")
 w.tick(Weather.CHANGE*.5)
 check(w.cloud>.1 and w.cloud<.7 and w.rain==0.,"partial cloud without rain")
 var partial:=w.cloud
 tap(KEY_Y)
 check(w.mode==Weather.Mode.RAIN and is_equal_approx(w.cloud,partial),"interrupted blend starts at current colour")
 w.tick(Weather.CHANGE)
 g._process(0.)
 check(w.rain>.5 and w.storm==0. and g.weather_fx.drops.visible,"rain without lightning")
 w.strike()
 check(w.flash==0. and w.thunder_due<0.,"no lightning in a small shower")
 tap(KEY_Y)
 check(w.mode==Weather.Mode.STORM,"storm follows rain")
 # Returning to auto must not cut off the gust in a single frame.
 w.select(Weather.Mode.STORM,true)
 var wind:=w.wind
 tap(KEY_Y)
 check(w.mode==Weather.Mode.AUTO and w.rain>.99,"cycle back to auto")
 check(wind.distance_to(w.wind)<.05,"gust survives the start of the fade to automatic weather")
 w.tick(Weather.CHANGE)
 check(w.cloud==0. and g.ocean.squall==Vector4.ZERO and g.ocean.gust==Vector2.ZERO,"front and wind clear")
 return true

func daylight()->bool:
 w.select(Weather.Mode.CLEAR,true)
 for dusk in [false,true]:
  g.set_sun(dusk)
  var energy:float=g.light.light_energy
  var ambient:float=g.env.ambient_light_energy
  var exposure:float=g.env.tonemap_exposure
  w.select(Weather.Mode.STORM,true)
  var muted:float=g.light.light_energy
  check(muted<energy and g.env.ambient_light_energy<ambient and g.env.fog_enabled,"storm darkens sun and sky")
  g.set_sun(dusk)
  g._process(0.)
  check(is_equal_approx(muted,g.light.light_energy),"repeated sun setting preserves storm")
  check(g.sea_mat.get_shader_parameter("climate")==Vector4(1.,1.,1.,0.),"sea sees same storm")
  for mat:ShaderMaterial in g.rock_mats.values():
   check(mat.get_shader_parameter("climate")==Vector4(1.,1.,1.,0.),"distant islands see storm")
  for mat:ShaderMaterial in g.surf.sea.materials:
   check(mat.get_shader_parameter("squall")==g.ocean.squall,"water and breaker share front")
  check(g.surf.sea.spray.get_shader_parameter("storm_wind")==g.ocean.gust,"spray sees gust")
  w.select(Weather.Mode.CLEAR,true)
  check(g.light.light_energy==energy and g.env.ambient_light_energy==ambient and
   g.env.tonemap_exposure==exposure and not g.env.fog_enabled,"fair settings fully restored")
 g.set_sun(false)
 return true

func lightning()->bool:
 w.select(Weather.Mode.STORM,true)
 var dark:float=g.light.light_energy
 var bolt:=w.bolt_id
 var heard:=w.thunder_id
 w.strike()
 w.strike()
 g._process(0.)
 var delay:=w.thunder_due
 var distance:float=g.camera.global_position.distance_to(w.bolt_position)
 check(w.bolt_id==bolt+1 and w.flash==1. and g.weather_fx.bolt.visible,"one visible return stroke")
 check(g.light.light_energy>dark and w.thunder_id==heard,"flash before thunder")
 check(distance>249. and distance<676. and absf(delay-distance/343.)<.001,"distance sets thunder delay")
 var seconds:=w.seconds
 var clock:float=g.clock
 var drift:Vector2=g.weather_fx.advection
 for key in [KEY_P,KEY_ESCAPE]:
  tap(key)
  for i in 44:g._process(.05)
  check(w.seconds==seconds and g.clock==clock and g.weather_fx.advection==drift,"paused time, cloud and rain")
  check(w.flash==1. and w.thunder_due==delay and w.thunder_id==heard,"no thunder while paused")
  tap(key)
 g._process(.02)
 check(w.seconds>seconds and w.flash<1. and w.thunder_due<delay,"resume weather")
 w.tick(w.thunder_due-.01)
 check(w.flash==0. and w.thunder_id==heard,"flash has faded before thunder")
 w.tick(.02)
 w.tick(.5)
 check(w.thunder_id==heard+1 and w.thunder_due<0.,"exactly one delayed thunder cue")
 return true

func passage()->bool:
 w.select(Weather.Mode.AUTO,true)
 var calm:=Ocean.new()
 var home:Vector2=g.nav.point
 var origin:=Vector2(12288.,-4096.)
 g.nav.point=origin
 var before:=w.bolt_id
 # First front crosses the vessel, second one is only a shower.
 for i in 141:
  w.tick(1.)
  if i==46:check(w.cloud==0. and w.rain==0.,"opening fair spell")
  if i==80:check(w.cloud>0. and w.rain==0.,"cloud precedes rain")
  if i==99:check(w.rain>0. and w.storm==0.,"rain precedes thunder")
 check(w.storm>.65 and w.rain>.8 and w.bolt_id>before,"automatic thunderstorm")
 check(w.centre.distance_to(origin)<1. and w.wind.length()>9.,"moving cell crosses distant chart origin")
 var center:=w.centre
 var force:Vector4=g.ocean.squall
 var deep:=calm.state_at(center,6.)
 var rough:Ocean.State=g.ocean.state_at(center,6.)
 check(rough.strength>deep.strength and rough.foam>deep.foam and rough.danger>deep.danger,"more energetic water in core")
 check(rough.wind.distance_to(deep.wind)>5. and rough.current.distance_to(deep.current)>.1,"wind and current coupled")
 var fair:=0.
 var stormy:=0.
 var remote:=center+Vector2.RIGHT*(Weather.RADIUS*1.1)
 for i in 128:
  var t:=i*.36
  fair+=pow(calm.height(center,t),2.)
  stormy+=pow(g.ocean.height(center,t),2.)
  check(g.ocean.height(remote,t)==calm.height(remote,t),"unaffected water beyond radius")
 check(stormy>fair*1.4,"rougher waves in storm core")
 g.nav.point=center+Vector2.RIGHT*(Weather.RADIUS*.55)
 w.tick(0.)
 check(w.rain>.2 and w.rain<.75,"soft cell edge")
 g.nav.point=remote
 w.tick(0.)
 check(w.rain==0. and w.wind==Ocean.TRADE_WIND and not g.env.fog_enabled,"sail out of rain")
 check(w.centre==center and g.ocean.squall==force,"front stays on chart as player moves")
 g.nav.point=origin
 w.tick(0.)
 check(w.storm>.65,"sail back into rain")
 for i in 110:w.tick(1.)
 check(w.cloud==0. and g.ocean.squall==Vector4.ZERO and g.ocean.height(center,6.)==deep.height,"same wave phases after storm")
 before=w.bolt_id
 for i in int(Weather.PERIOD)-110:w.tick(1.)
 check(w.rain>.5 and w.storm==0. and w.bolt_id==before,"next pass is a lighter shower")
 g.nav.point=home
 return true

# Same chart position, wave phases and engine command in each run. Feed
# the actual water field to all seven hull probes and let the course drift.
func underway(tern:bool,mode:int)->Vector3:
 const STEP:=1./60.
 const STEPS:=720
 w.select(mode,true)
 var nav:=Pilot.new()
 var hull:=Motion.new()
 nav.point=Vector2(944.,521.)
 nav.anchored=false
 nav.tern=tern
 nav.steering=true
 var engine:=Pilot.TERN_BOOST if tern else Pilot.BOOST_SPEED
 nav.speed=engine
 hull.sync(nav,g.ocean,0.)
 var lift:=0.
 var tilt:=0.
 var stable:=true
 for i in STEPS:
  w.tick(STEP)
  nav.tick(STEP,1.,0.,true)
  hull.step(nav,g.ocean,(i+1)*STEP,STEP,false)
  lift+=hull.heave*hull.heave
  tilt+=hull.pitch*hull.pitch+hull.roll*hull.roll
  stable=stable and absf(nav.speed-engine)<.001 and not nav.boundary and nav.point.is_finite() and \
   absf(hull.pitch)<.63 and absf(hull.roll)<.55 and hull.drift.length()<15.
 check(stable and hull.probes.size()==7,"stable helm with all seven probes")
 return Vector3(sqrt(lift/STEPS),sqrt(tilt/STEPS),nav.point.x)

func sailing()->bool:
 for tern in [false,true]:
  var fair:=underway(tern,Weather.Mode.CLEAR)
  var storm:=underway(tern,Weather.Mode.STORM)
  var name:="tern" if tern else "raft"
  print("Hull ",name," clear/storm RMS heave %.3f/%.3f m, tilt %.2f/%.2f deg"%[
   fair.x,storm.x,rad_to_deg(fair.y),rad_to_deg(storm.y)])
  check(storm.x>fair.x*1.15 and storm.y>fair.y*1.1,name+" stronger motion in heavy weather")
  check(absf(storm.z-fair.z)>.2,name+" storm changes lateral displacement")
  check(underway(tern,Weather.Mode.CLEAR).is_equal_approx(fair),name+" clears without changing baseline")
 return true

func run():
 g=load("res://sea.tscn").instantiate()
 root.add_child(g)
 g.set_process(false)
 g.set_process_unhandled_input(false)
 w=g.weather
 check(g.diary.read_only,"isolated voyage")
 for name in ["weather_keys","daylight","lightning","passage","sailing"]:
  check(call(name)==true,name+" completed")
 w.detach()
 w.detach()
 check(w.g==null and g.sky_mat.get_shader_parameter("sky_state")==null and
  g.sky_mat.get_shader_parameter("sky_noise")==null,"release sky resources on detach")
 print("WEATHER SYSTEM ",checks," checks, ",errors.size()," failures ",errors)
 await g.leave_scene(0 if errors.is_empty() else 1)
