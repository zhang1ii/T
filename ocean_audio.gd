extends Node
# All gains below are linear. The original stereo shore recording is quiet
# (-34 dB RMS), the mono water, rain and wind stems are about -18 dB RMS.
# Never change the player's Master volume or add effects to the global bus.
const Ocean=preload("res://ocean_swell.gd")
const Ride=preload("res://surf_run.gd")
const FLOOR=.0001
const UPDATE=1./15. # source tracking at 15 Hz; gain smoothing at the display rate
var g
var swell:AudioStreamPlayer
var tube:AudioStreamPlayer
var rain:AudioStreamPlayer
var wind:AudioStreamPlayer3D
var breaker:AudioStreamPlayer3D
var spray:AudioStreamPlayer3D
var slap:AudioStreamPlayer3D
var strain:AudioStreamPlayer3D
var thunder:AudioStreamPlayer3D
var line:AudioStreamPlayer
var voices:=[]
var water:=Ocean.State.new()
var suspended:=true
var enabled:=false
var local_age:=0.
var surf_power:=0.
var surf_source:=Vector3.ZERO
var next_hit:=0.
var next_strain:=0.
var previous_hit:=0.
var previous_stress:=0.
var previous_tension:=0.
var last_thunder:=0

func setup(game):
 g=game
 sync()

func _voice(label:String,sample:String,spatial:=false):
 var source:AudioStreamWAV=load("res://assets/"+sample+".wav")
 var player=AudioStreamPlayer3D.new() if spatial else AudioStreamPlayer.new()
 if spatial:
  # Attenuate extended sources by distance to the wave front or the hull,
  # letting Godot handle panning relative to the active camera.
  player.attenuation_model=AudioStreamPlayer3D.ATTENUATION_DISABLED
  player.attenuation_filter_db=.0
  player.panning_strength=.64
 player.name=label
 player.stream=source
 player.volume_linear=FLOOR
 player.bus=&"Master"
 add_child(player)
 voices.append(player)
 return player

func _prepare():
 # Loop bounds are in the WAV import settings. The two pairs of players
 # share immutable sample data but have independent playheads and pitches.
 swell=_voice("DistantSwell","swell")
 wind=_voice("TradeWind","wind",true)
 rain=_voice("Rain","rain")
 breaker=_voice("ReefBreak","foam",true)
 tube=_voice("InsideBarrel","swell")
 spray=_voice("HullOrRail","foam",true)
 slap=_voice("HullImpact","breach",true)
 strain=_voice("Timber","strain",true)
 thunder=_voice("Thunder","thunder",true)
 line=_voice("LineTension","line_strain")
 g.surf.wind.stream=wind.stream
 enabled=true

# Called immediately for M and menu changes. Only world sounds are suspended:
# the UI's paper and photo shutter are still available while time is frozen.
func sync():
 if not g:return
 var blocked:bool=g.muted or g.quiet or g.paused_motion or g.voyage.frozen() or g.leaving
 if not enabled and not blocked:_prepare()
 suspended=blocked
 last_thunder=g.weather.thunder_id
 for p in [g.game_audio,g.voyage.motor,g.voyage.cafe]:
  # Godot reports playing=false while paused. Resume first so the original
  # playhead survives reopening a panel and no new 3D playback is queued.
  p.stream_paused=suspended
  if not suspended and not p.playing:p.play()
 for p in [g.birds.sound,g.planks,g.site.chime,g.voyage.bark]:
  p.stream_paused=suspended
 for p in g.pod.pool:p.stream_paused=suspended
 if not enabled:return
 for p in voices:
  if g.muted or g.quiet:p.stop()
  else:p.stream_paused=suspended
 for p in [g.surf.wind,g.surf.surf_sound,g.surf.spray_sound]:
  p.stream_paused=suspended
 # Re-enter without replaying strikes, landings or line snaps missed on pause.
 previous_hit=maxf(g.motion.impact,absf(g.motion.side_hit))
 previous_stress=_stress()
 previous_tension=_tension()
 local_age=0.

func detach():
 if not g:return
 for p in voices:
  p.stop()
  p.stream=null
 voices.clear()
 enabled=false
 suspended=true
 g=null

# Offset related recordings so a slow, muffled tube never comb-filters the
# open sea. Park inaudible loops, then ease back up from the noise floor.
func _layer(p,gain:float,pitch:float,dt:float,offset:=0.):
 if gain<=FLOOR and (not p.playing or p.volume_linear<.00065):
  if p.playing:p.stop()
  return
 if not p.playing:
  p.volume_linear=FLOOR
  p.play(offset)
 var alpha:=1.-exp(-dt*(8. if gain>p.volume_linear else 4.6))
 p.volume_linear=lerpf(p.volume_linear,maxf(FLOOR,gain),alpha)
 p.pitch_scale=lerpf(p.pitch_scale,pitch,1.-exp(-dt*5.))

func _stress()->float:
 var m=g.motion
 return maxf(m.impact,absf(m.roll_rate)*.38+absf(m.pitch_rate)*.23)

func _tension()->float:
 var f=g.voyage.fishing
 return f.fight.tension if f.phase==f.FIGHT and f.fight else .0

func _events(dt:float,distance_gain:float,duck:float):
 var m=g.motion
 var hit:=maxf(m.impact,absf(m.side_hit))
 var stress:=_stress()
 var tension:=_tension()
 next_hit-=dt
 next_strain-=dt
 if hit>.17 and previous_hit<=.17 and next_hit<=0. and distance_gain>.05:
  var bow:Vector2=g.nav.forward()
  var offset:=Vector2(-bow.y,bow.x)*float(m.side_hit)*1.4+bow*1.35
  slap.global_position=g.nav.world(g.nav.point+offset,m.heave)
  slap.volume_linear=(.105+.31*hit)*distance_gain*duck
  slap.pitch_scale=1.34-.42*hit-(.11 if g.nav.tern else .0)
  slap.play()
  next_hit=.56
 if stress>.235 and previous_stress<=.235 and next_strain<=0. and distance_gain>.05:
  strain.global_position=g.nav.world(g.nav.point,m.heave+.4)
  strain.volume_linear=(.047+.11*minf(1.,stress))*distance_gain*duck
  strain.pitch_scale=(.82 if g.nav.tern else 1.)+.12*sin(g.clock*1.78)
  strain.play()
  next_strain=1.37
 if tension>.64 and previous_tension<=.64 and not line.playing:
  line.volume_linear=.13*duck
  line.pitch_scale=1.04+.21*tension
  line.play()
 previous_hit=hit
 previous_stress=stress
 previous_tension=tension
 # The weather controller already applies the acoustic propagation delay.
 if last_thunder!=g.weather.thunder_id:
  last_thunder=g.weather.thunder_id
  thunder.global_position=g.weather.bolt_position
  var distance:=thunder.global_position.distance_to(g.camera.global_position)
  thunder.volume_linear=lerpf(.43,.13,smoothstep(60.,760.,distance))*duck
  thunder.pitch_scale=lerpf(1.05,.76,smoothstep(140.,700.,distance))
  thunder.play()

func _source(eye:Vector3):
 var p:=Vector2(eye.x,eye.z)
 g.ocean.sample(p,g.clock,water)
 surf_power=0.
 # The two already-bound reefs are the only nearby sources. Follow a few
 # adjacent sections, so a breaker can approach audibly from either side.
 for spot in g.surf.sea.assigned:
  if not spot:continue
  var s:float=clampf(spot.local(p).x,0.,spot.length)
  for shift in [-17.,0.,17.]:
   var along:float=clampf(s+shift,0.,spot.length)
   var crest:Vector4=spot.sample(along,g.clock)
   var at:Vector2=spot.at(along,crest.x)
   var proximity:=1.-smoothstep(4.,106.,at.distance_to(p))
   var power:=proximity*proximity*smoothstep(.4,10.,crest.y)*(.23+.55*crest.z+.22*crest.w)
   if power>surf_power:
    surf_power=power
    surf_source=Vector3(at.x,.5*crest.y,at.y)
 if surf_power>0.:
  # The loudest patch can move between two crests. Smooth the pan unless
  # the listener has teleported to another reef or just came within range.
  var old:=breaker.global_position
  if breaker.playing and old.distance_squared_to(surf_source)<3600.:
   breaker.global_position=old.lerp(surf_source,.37)
  else:breaker.global_position=surf_source

func tick(dt:float):
 if not g:return
 var block:bool=g.muted or g.quiet or g.paused_motion or g.voyage.frozen() or g.leaving
 if block!=suspended:sync()
 if suspended or dt<=0.:return
 var eye:Vector3=g.camera.global_position
 local_age-=dt
 if local_age<=0.:
  _source(eye)
  local_age=maxf(.0,local_age+UPDATE)
 var m=g.motion
 var v=g.voyage
 var riding:bool=g.surf.active
 var duck:=.39 if v.in_talk or v.bark.playing else ( .67 if v.fishing.phase else 1.)
 var speed:float=m.relative_velocity.length()
 var distance_gain:=1.-smoothstep(7.,37.,Vector2(eye.x,eye.z).distance_to(g.nav.point))
 var barrel:float=g.surf.run.tube if riding else .0
 var contact:float=smoothstep(.03,.51,m.contact)
 var travel:=smoothstep(.5,20.,speed)
 var foam:float=contact*(.19*travel+.084*m.impact+.049*absf(m.side_hit))*distance_gain
 var pitch:=.74+.44*travel
 var bow:Vector2=g.nav.forward()
 spray.global_position=g.nav.world(g.nav.point+bow*2.,m.heave+.18)
 if riding:
  var run=g.surf.run
  var rush:=smoothstep(1.,16.,run.speed)
  var wet:=1.-smoothstep(.01,.28,run.height)
  var cut:float=.065*rush+.11*run.carve+.086*run.hand_drag+.094*run.compression
  foam=wet*cut if run.phase==Ride.Phase.RIDING else .033*absf(run.stroke)
  pitch=.96+.47*rush
  var board:Transform3D=g.surf.rig.global_transform
  spray.global_position=board.origin+board.basis.x*(run.bank*.24+run.hand_drag*.51)
 var air:Vector2=water.wind
 if not riding:air-=m.velocity*.41*distance_gain
 var gust:=smoothstep(.7,14.,air.length())
 wind.global_position=eye+Vector3(-air.x,.7,-air.y)
 var height:=smoothstep(.3,3.2,water.strength)
 var wind_gain:float=(.014+.089*gust+.039*g.weather.storm)*(1.-.63*barrel)
 var wash:float=(.42+.13*water.foam+.035*absf(water.velocity.y))*(1.-.48*barrel)
 var sea:=.06+.081*height+.045*surf_power+.033*absf(water.normal.x)
 _layer(g.game_audio,minf(wash,.68)*duck,.91+.086*height+.032*sin(g.clock*.34),dt)
 _layer(swell,sea*duck,.73+.17*height+.058*sin(g.clock*.21),dt)
 _layer(wind,wind_gain*duck,.82+.35*gust,dt)
 _layer(rain,g.weather.rain*(.13+.074*g.weather.storm)*duck,.91+.13*g.weather.rain,dt)
 _layer(breaker,.197*surf_power*(1.-.37*barrel)*duck,.60+.30*water.breaking,dt,2.35)
 _layer(tube,.233*barrel*duck,.46+.083*water.roughness,dt,5.17)
 _layer(spray,foam*duck,pitch,dt)
 # Engine RPM follows throttle. Water load tugs its pitch down on entry
 # and it free-revs briefly in the air. Drift alone never starts the motor.
 var rev:float=v.rev
 v.motor.volume_linear=maxf(FLOOR,rev*(.138+.034*contact)*duck)
 v.motor.pitch_scale=.865+.325*rev+.096*rev*(1.-contact)-.068*m.impact*rev
 _events(dt,distance_gain,duck)
