extends RefCounted
# Automatic showers cross a fixed patch of chart space. The camera can sail
# out of a front. Manual presets cover the chart for photos and practice.
enum Mode { AUTO, CLEAR, CLOUD, RAIN, STORM }
const NAMES := ["自动","晴朗","多云","阵雨","雷暴"]
const PROFILES := [Vector3.ZERO,Vector3.ZERO,Vector3(.71,0.,0.),Vector3(.94,.71,0.),Vector3.ONE]
const PERIOD := 288.
const RADIUS := 1450.
const CHANGE := 5.2
const AIR_SPEED := 343.
var g
var mode := Mode.AUTO
var cloud := 0.
var rain := 0.
var storm := 0.
var wind := Vector2(3.42,1.48)
var flash := 0.
var bolt_id := 0
var thunder_id := 0
var bolt_position := Vector3.ZERO
var thunder_due := -1.
var seconds := 0.
var centre := Vector2.ZERO
var travel := Vector2.ZERO
var _next_flash := 4.
var _rng := RandomNumberGenerator.new()
var _origin := Vector2.ZERO
var _period := -1
var _auto_start := 0.
var _storm_peak := 1.
var _blend := 1.
var _start := Vector3.ZERO
var _last_profile := Vector4.INF
var _last_dusk := false
var _image:Image
var _state:ImageTexture
var _drift := Vector2.ZERO
var _last_label := 1
var _last_force := Vector4.INF
var _last_drift := Vector2.INF
var _start_breeze := Vector2(.94,.341)
var _heading := Vector2(.94,.341)

func setup(game)->void:
 g=game
 _rng.seed=885753
 _image=Image.create(3,1,false,Image.FORMAT_RGBAF)
 _image.fill(Color(0.,0.,0.,0.))
 _state=ImageTexture.create_from_image(_image)
 g.sky_mat.set_shader_parameter("sky_state",_state)
 g.sky_mat.set_shader_parameter("sky_noise",g.tex("surf.png"))
 tick(0.)

func label()->String:
 if mode!=Mode.AUTO:return NAMES[mode]
 return "自动 · "+NAMES[_category()]

func _category()->int:
 if storm>.42:return Mode.STORM
 if rain>.09:return Mode.RAIN
 return Mode.CLOUD if cloud>.22 else Mode.CLEAR

func select(choice:int,instant:=false)->void:
 if choice<Mode.AUTO or choice>Mode.STORM:return
 _start=Vector3(cloud,rain,storm)
 _start_breeze=_heading
 _blend=1. if instant else 0.
 mode=choice
 if mode==Mode.AUTO:
  _auto_start=seconds
  _period=-1
 if instant:
  flash=0.
  thunder_due=-1.
  _next_flash=3.5
 tick(0.)

func cycle()->void:
 select((mode+1)%NAMES.size())
 g.voyage.say("天气  ·  "+label()+"     Y  切换",2.15)

func _front(t:float)->Vector3:
 var phase:=fposmod(t,PERIOD)
 var index:=floori(t/PERIOD)
 if phase<48.:return Vector3.ZERO
 if index!=_period:
  _period=index
  # Choose a trajectory just once per pass. Vary direction and severity,
  # not wave phases. Alternate a thunderhead with a shorter light shower.
  travel=Vector2(9.6,4.3).rotated(_rng.randf_range(-.65,.65))
  _origin=g.sea_center()
  _storm_peak=_rng.randf_range(.79,1.) if index%2==0 else 0.
 # Integrate from one chart origin so drift stays independent of frame rate.
 centre=_origin+travel*(phase-141.)
 var overcast:=smoothstep(48.,103.,phase)*(1.-smoothstep(182.,249.,phase))
 var shower:=smoothstep(84.,123.,phase)*(1.-smoothstep(164.,212.,phase))
 var core:=smoothstep(107.,134.,phase)*(1.-smoothstep(148.,175.,phase))
 return Vector3(overcast,shower*(.68+.32*_storm_peak),core*_storm_peak)

func strike()->void:
 if storm<.25 or flash>0. or thunder_due>=0.:return
 var eye:Vector3=g.camera.global_position
 var face:Vector3=-g.camera.global_basis.z
 var aim:=Vector2(face.x,face.z).normalized()
 if aim.length_squared()<.5:aim=Vector2.UP
 var side:=1. if _rng.randf()>.5 else -1.
 var offset:=aim.rotated(side*_rng.randf_range(.265,.48))*_rng.randf_range(250.,675.)
 bolt_position=Vector3(eye.x+offset.x,0.,eye.z+offset.y)
 g.sea_mat.set_shader_parameter("bolt_point",bolt_position)
 bolt_id+=1
 thunder_due=eye.distance_to(bolt_position)/AIR_SPEED
 flash=1.
 _next_flash=_rng.randf_range(9.,18.)
 _paint()

func tick(dt:float)->void:
 if not g:return
 seconds+=dt
 var automatic:=mode==Mode.AUTO
 var target:Vector3=PROFILES[mode]
 var inv_radius:=0.
 if automatic:
  target=_front(seconds-_auto_start)
  if target.x>0.:inv_radius=1./RADIUS
 _blend=minf(1.,_blend+dt/CHANGE)
 var total:=_start.lerp(target,smoothstep(0.,1.,_blend))
 var point:Vector2=g.sea_center()
 var weight:=1.-smoothstep(.08,1.,point.distance_to(centre)*inv_radius)
 cloud=total.x*weight
 rain=total.y*weight
 storm=total.z*weight
 # The advection and the extra short-wave energy share one smooth envelope.
 var swell:=.12*total.x+.34*total.y+.54*total.z
 var force:=Vector4(centre.x,centre.y,inv_radius,swell) if swell>0. else Vector4.ZERO
 var breeze:=travel.normalized() if inv_radius>0. else Vector2(.94,.341)
 _heading=_start_breeze.lerp(breeze,smoothstep(0.,1.,_blend))
 var gust:=.93+.13*sin(seconds*1.32)+.08*sin(seconds*.47)
 var extra:=_heading*(swell*13.*gust)
 wind=g.ocean.TRADE_WIND+extra*weight
 if force!=_last_force or extra!=g.ocean.gust:
  _last_force=force
  g.ocean.squall=force
  g.ocean.gust=extra
  for mat:ShaderMaterial in g.surf.sea.materials:
   mat.set_shader_parameter("squall",force)
  g.surf.sea.spray.set_shader_parameter("storm_wind",extra)
 if dt>0.:
  _drift+=wind*dt
  if _drift.length_squared()>1.0e8:_drift=_drift.posmod(4096.)
  flash=move_toward(flash,0.,dt*3.9)
  if thunder_due>=0.:
   thunder_due-=dt
   if thunder_due<=0.:
    thunder_due=-1.
    thunder_id+=1
  if storm>.46:
   _next_flash-=dt
   if _next_flash<=0.:strike()
  else:_next_flash=3.5
  var category:=_category()
  if category!=_last_label:
   _last_label=category
   if automatic and g.voyage.remain<=0. and not g.voyage.in_talk and not g.voyage.camera_mode and not g.surf.active:
    g.voyage.say("天气  ·  "+label(),2.)
 _paint()

func relight()->void:
 if g:
  _last_profile=Vector4.INF
  _paint()

func _paint()->void:
 var profile:=Vector4(cloud,rain,storm,flash)
 var dusk:bool=g.evening
 var changed:=profile!=_last_profile or dusk!=_last_dusk
 if not changed and (cloud==0. or _last_drift==_drift):return
 if changed:
  _last_profile=profile
  _last_dusk=dusk
  g.sea_mat.set_shader_parameter("climate",profile)
  for mat:ShaderMaterial in g.rock_mats.values():mat.set_shader_parameter("climate",profile)
  g.light.light_energy=(1.39 if dusk else 2.06)*(1.-.64*cloud-.18*rain-.085*storm)+.68*flash
  g.light.light_color=Color("ffbe80" if dusk else "fff3dc").lerp(Color("c2d6ee"),.66*cloud)
  g.env.ambient_light_energy=(.64 if dusk else .73)*(1.-.18*cloud-.23*rain-.19*storm)+.39*flash
  g.env.tonemap_exposure=(.78 if dusk else .93)*(1.-.07*storm)
  var haze:=Color(.53,.37,.29) if dusk else Color(.42,.55,.69)
  haze=haze.lerp(Color(.297,.225,.211) if dusk else Color(.24,.322,.405),rain)
  haze=haze.lerp(Color(.148,.139,.172) if dusk else Color(.122,.175,.237),storm)
  g.env.fog_light_color=haze.linear_to_srgb()
  g.env.fog_sky_affect=0.
  g.env.fog_light_energy=1.+.4*flash
  g.env.fog_density=.00072*cloud+.0033*rain+.0042*storm
  g.env.fog_enabled=cloud>.001
  if g.reflection:g.reflection.invalidate()
 if changed or cloud>0.:
  var dir:Vector3=(bolt_position-g.camera.global_position).normalized()
  _image.set_pixel(0,0,Color(cloud,rain,storm,flash))
  _image.set_pixel(1,0,Color(dir.x,dir.y,dir.z,0.))
  _image.set_pixel(2,0,Color(_drift.x,_drift.y,0.,0.))
  _last_drift=_drift
  _state.update(_image)

func detach()->void:
 if not g:return
 g.sky_mat.set_shader_parameter("sky_state",null)
 g.sky_mat.set_shader_parameter("sky_noise",null)
 g=null
