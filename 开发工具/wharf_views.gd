extends "res://开发工具/tide_focus_views.gd"
# Run with an isolated HOME and an empty output directory.
# godot --path /absolute/project --resolution 1600x900 --audio-driver Dummy --script 开发工具/wharf_views.gd -- sandbox shots /absolute/output
# Add --headless --fixed-fps 60 and use "logic" for a non-rendering dress rehearsal.
# The first four tracks are wharf in benchmark order. Two more tracks cover
# a complete turn, a weather strike reflected on the water, and room lighting.
const ENDS := WARMUP + SAMPLES
const PULSE := 211
const FORWARD := {WARMUP:"",PULSE:"_flash",ENDS:"_end"}
const TOUR := {90:"lamp_day",91:"lamp_dusk",124:"shop",144:"hull",165:"left",
 211:"mirror",315:"right",336:"shore",362:"foliage",390:"return"}
const EXTRA := [
 "tern_y","tern_pitch","tern_roll","tern_visible","raft_lamp","raft_energy","lamp_count","lamp_on","lamp_energy",
 "bulb_power","led_power","beacon_power","ambient","exposure","bolt_visible","rain_visible","reflection",
 "mirror_x","mirror_y","mirror_z","mirror_fov","mirror_ambient","mirror_width","mirror_height","mirror_lights",
 "foliage_instances","foliage_s","glass_dusk","sun_x","sun_y","sun_z","shadow_distance"]
const HEADER := COLUMNS + EXTRA

func shot_count()->int:
 return SKY.size()*(2*FORWARD.size()+TOUR.size())

# Same headless stand-in as port_reflection_test.gd. The production camera,
# update decisions, time and lamp identities are used, without claiming pixels.
func mock_display()->void:
 # Godot headless defaults to a square 64 x 64 window despite --resolution.
 root.size=SIZE
 if root.get_visible_rect().size!=Vector2(SIZE):errors.append("Headless viewport aspect mismatch")
 var r=g.reflection
 r.target=SubViewport.new()
 r.target.size=Vector2i(576,324)
 r.add_child(r.target)
 r.env=Environment.new()
 r.mirror=Camera3D.new()
 r.target.add_child(r.mirror)
 r.tick()

func frame()->Array:
 var data:=super.frame()
 var site=g.site
 var hull=site.tern.hull
 var r=g.reflection
 var mirror:Vector3=r.mirror.global_position
 var sun:Vector3=g.light.global_basis.z
 var on:=0
 var energy:=0.
 for point in site.lamp_points:
  if point.visible:
   on+=1
   energy+=point.light_energy
 data.append_array([hull.global_position.y,hull.rotation.x,hull.rotation.z,int(site.tern.visible),
  int(g.lit),g.lantern.light_energy if g.lit else 0.,site.lamp_points.size(),on,energy,
  site.mats.Bulb.get_shader_parameter("emit_power"),site.mats.Led.get_shader_parameter("emit_power"),
  site.mats.Beacon.get_shader_parameter("emit_power"),g.env.ambient_light_energy,g.env.tonemap_exposure,
  int(g.weather_fx.bolt.visible),int(g.weather_fx.drops.visible),int(r.enabled),
  mirror.x,mirror.y,mirror.z,r.mirror.fov,r.env.ambient_light_energy,r.target.size.x,r.target.size.y,r.last_lights,
  site.island.records,site.island.green[0].get_shader_parameter("time"),site.island.glazing[0].get_shader_parameter("dusk"),
  sun.x,sun.y,sun.z,g.light.directional_shadow_max_distance])
 return data

func triple(v:Vector3)->Array:
 return [v.x,v.y,v.z]

func state()->Dictionary:
 var info:=super.state()
 var row:=frame()
 for j in EXTRA.size():info[EXTRA[j]]=row[COLUMNS.size()+j]
 var r=g.reflection
 info.lantern=g.lantern.visible
 info.sun_energy=g.light.light_energy
 info.reflection_size=[r.target.size.x,r.target.size.y]
 info.mirror_eye=triple(r.mirror.global_position)
 info.mirror_direction=triple(-r.mirror.global_basis.z)
 info.mirror_time_s=r.captured
 info.wind=[g.weather.wind.x,g.weather.wind.y]
 info.sky_s=g.weather.seconds
 info.cloud=g.weather.cloud
 info.storm=g.weather.storm
 info.bolt_id=g.weather.bolt_id
 info.bolt_visible=g.weather_fx.bolt.visible
 info.strike=triple(g.weather.bolt_position)
 info.tern_eye=triple(g.site.tern.hull.global_position)
 info.settle_frames=SETTLE
 return info

# Framing is defined in world metres, not recomputed from optimized meshes.
# These cuts are taken only after all benchmark tracks have finished.
func lens(eye:Vector3,aim:Vector3,fov:float)->void:
 g.camera.look_at_from_position(eye,aim)
 g.camera.fov=fov
 g.camera.set_cull_mask_value(g.body.HEAD_LAYER,true)
 g.weather_fx.tick(0.)
 g.reflection.tick()

func detail(label:String)->void:
 match label:
  "lamp_day","lamp_dusk":lens(Vector3(5.908,1.79,-56.996),Vector3(6.613,1.537,-57.724),47.)
  "shop":
   var room=g.site.studio_root
   lens(room.to_global(Vector3(1.21,1.56,1.733)),room.to_global(Vector3(-.505,1.328,-.31)),68.)
  "hull":lens(Vector3(-3.697,1.65,-52.704),Vector3(.62,1.495,-57.52),49.)
  "mirror":lens(Vector3(9.187,.742,-59.970),Vector3(5.63,.693,-55.068),64.)
  "shore":lens(Vector3(21.324,2.138,-72.951),Vector3(8.394,.768,-64.274),59.)
  "foliage":lens(Vector3(18.716,1.8,-75.736),Vector3(19.646,2.31,-79.235),57.)

func inspect_frame(id:String,storm:bool,tick:int)->void:
 var r=g.reflection
 var fx=g.weather_fx
 var expected:=storm and tick==PULSE
 if fx.drops.visible!=storm or fx.drops.multimesh.visible_instance_count!=(fx.DROPS if storm else 0):
  errors.append(id+" rain count")
 if fx.bolt.visible!=expected or g.weather.flash!=(1. if expected else 0.):
  errors.append(id+" flash timing")
 if g.evening!=g.lit or g.lantern.visible!=g.evening or g.site.last_sun!=g.evening:
  errors.append(id+" relighting")
 if nav.moored!=0 or not g.site.tern.visible or not g.site.tern.cable.visible:
  errors.append(id+" mooring")
 var flip:=Vector3(1.,-1.,1.)
 if not r.enabled or r.captured!=g.clock or not is_equal_approx(r.mirror.fov,g.camera.fov) or not r.mirror.global_position.is_equal_approx(g.camera.global_position*flip):
  errors.append(id+" stale reflection")
 if id.ends_with("_mirror") and expected and not g.camera.is_position_in_frustum(g.weather.bolt_position):
  errors.append(id+" strike outside the mirror view")

func record(leg:String,storm:bool)->void:
 var sky:String=SKY[int(storm)]
 var track:=leg+"_"+sky
 var tour:=leg=="tour"
 var dusk:=leg=="mana_dusk"
 var rows:=[]
 var prefix:="mana_"+sky+"_"
 var picks:=TOUR if tour else FORWARD
 g.weather.select(g.weather.Mode.STORM if storm else g.weather.Mode.CLEAR,true)
 place(nav.BERTH[0],6.7,false,true)
 if dusk:
  g.yaw=0.
  g.voyage.sunset()
 for tick in range(1,ENDS+1):
  if tour:
   # A full orbit from the passenger's deck at the same time step.
   # Keep a clear gap beside the hull at 211 for the real storm strike.
   g.yaw=deg_to_rad(72.*smoothstep(90.,165.,tick)+70.*smoothstep(165.,210.,tick)+
    146.*smoothstep(212.,315.,tick)+72.*smoothstep(315.,390.,tick))
   if tick in [91,369]:g.voyage.sunset()
  g._process(STEP)
  var label:=""
  var pose:Transform3D=g.camera.global_transform
  var fov:float=g.camera.fov
  var mask:int=g.camera.cull_mask
  if picks.has(tick):
   label=picks[tick] if tour else ("dusk" if dusk else "day")+picks[tick]
   if tour:detail(label)
  var row:=frame()
  if row.size()!=HEADER.size() or row.has(null) or not g.camera.global_transform.is_finite():
   errors.append("Invalid trace "+track+" tick "+str(tick))
   return
  rows.append(row)
  if label.is_empty():continue
  var id:=prefix+label
  inspect_frame(id,storm,tick)
  await capture("mana_"+sky,tick,label)
  if results.has(id):
   results[id].track=track
   results[id].label=label
   if results[id].dusk and results[id].lamp_on==0:errors.append(id+" no lamps lit")
   if not results[id].dusk and results[id].lamp_on>0:errors.append(id+" lights stayed on")
  if tour:
   g.camera.global_transform=pose
   g.camera.fov=fov
   g.camera.cull_mask=mask
   g.weather_fx.tick(0.)
   g.reflection.tick()
 tracks[track]=rows

func write_report(path:String,info:Dictionary)->void:
 var f:=FileAccess.open(output.path_join(path),FileAccess.WRITE)
 if not f:
  errors.append("Cannot write "+path)
  return
 f.store_string(JSON.stringify(info,"",true,true))
 f.close()

func shots()->void:
 if logic:mock_display()
 if not g.reflection.target:
  errors.append("Missing planar reflection")
  return
 g.voyage.hud.visible=false
 g.weather.select(g.weather.Mode.CLEAR,true)
 if AudioServer.get_driver_name()=="Dummy":
  g.quiet=false
  g.soundscape.sync()
 for storm in [false,true]:
  await record("mana",storm)
  await record("mana_dusk",storm)
 for storm in [false,true]:await record("tour",storm)
 if tracks.size()!=6 or results.size()!=shot_count():errors.append("Incomplete wharf capture")
 write_report("trace.json",{"step_s":STEP,"columns":HEADER,"tracks":tracks})
 if logic:
  write_report("logic.json",{"settings":{"headless":true,"reflection_stub":true,"sandbox":g.diary.read_only},
   "results":results,"errors":errors})
 print("WHARF tracks=",tracks.size()," frames=",ENDS*tracks.size()," fields=",HEADER.size()," shots=",results.size())
