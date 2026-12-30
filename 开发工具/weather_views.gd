extends "res://开发工具/sea_benchmark.gd"
# godot --resolution 1600x900 --script 开发工具/weather_views.gd -- sandbox shots /absolute/output
# Compare the same water, vessel and camera at one frozen instant. Readbacks
# and TAA settling frames are excluded from the separate performance runs.
const SKIES:=["clear","cloudy","rain","storm"]
const SETTLE:=18

func shot_count()->int:
 return 3*2*SKIES.size()+2+2 # Three lenses, two flashes, two player HUDs.

func capture_weather(label:String,previous:Image=null,flash:=false)->Image:
 var w=g.weather
 var fx=g.weather_fx
 fx.tick(0.)
 g.reflection.tick()
 for j in SETTLE:await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 if image==null or image.get_size()!=SIZE or image.save_png(output.path_join(label+".png"))!=OK:
  errors.append("Capture failed "+label)
  return null
 var info:=state()
 info.weather=w.label()
 info.weather_mode=w.mode
 info.weather_seconds=w.seconds
 info.settle_frames=SETTLE
 info.cloud=w.cloud
 info.rain=w.rain
 info.wind_m_s=[w.wind.x,w.wind.y]
 info.storm=w.storm
 info.flash=w.flash
 info.bolt_id=w.bolt_id
 info.thunder_id=w.thunder_id
 info.paused=g.paused_motion
 info.panel=g.voyage.panel
 info.rain_instances=fx.drops.multimesh.visible_instance_count
 info.black_pixels=black_pixels(image)
 if not g.voyage.hud.visible and info.black_pixels>8:errors.append(label+" has black pixels")
 if (info.rain_instances>0)!=(w.rain>.001) or fx.drops.visible!=(w.rain>.001):
  errors.append(label+" rain visibility mismatch")
 if fx.bolt.visible!=flash:errors.append(label+" lightning visibility mismatch")
 if flash:
  var strike:Vector3=w.bolt_position
  var pixel:Vector2=g.camera.unproject_position(strike)
  info.bolt_m=[strike.x,strike.y,strike.z]
  info.bolt_px=[pixel.x,pixel.y]
  info.thunder_delay_s=w.thunder_due
  if not g.camera.is_position_in_frustum(strike):errors.append(label+" offscreen lightning")
 # Sample the rendered result too, so a detached weather shader cannot pass
 # just by publishing the right values in the controller.
 var luminance:=0.
 var change:=0.
 var samples:=0
 for y in range(4,SIZE.y,10):
  for x in range(4,SIZE.x,10):
   var c:=image.get_pixel(x,y)
   luminance+=c.get_luminance()
   if previous!=null:
    var diff:=c-previous.get_pixel(x,y)
    change+=absf(diff.r)+absf(diff.g)+absf(diff.b)
   samples+=1
 info.mean_luma=luminance/samples
 if previous!=null:
  info.mean_rgb_change=change/(3.*samples)
  if info.mean_rgb_change<.002:errors.append(label+" weather change invisible")
 results[label]=info
 print("WEATHER ",label," at ",g.clock," luma ",info.mean_luma)
 return image

func series(view:String,eye:Vector3,aim:Vector3,fov:float)->void:
 for dusk in [false,true]:
  g.set_sun(dusk)
  var suffix:="_dusk" if dusk else "_day"
  var previous:Image=null
  for i in SKIES.size():
   g.weather.select(i+1,true)
   g._process(0.)
   g.camera.look_at_from_position(eye,aim)
   g.camera.set_cull_mask_value(g.body.HEAD_LAYER,view!="spawn")
   g.camera.fov=fov
   previous=await capture_weather(view+"_"+SKIES[i]+suffix,previous)
  if view=="tern":
   # Strike from the final camera. Reuse the preceding storm exposure.
   g.weather.strike()
   g.weather.tick(0.)
   await capture_weather(view+"_flash"+suffix,previous,true)

func press(key:Key)->void:
 var event:=InputEventKey.new()
 event.keycode=key
 event.pressed=true
 g.voyage.input(event)

func player_views()->void:
 # Use the normal player's camera on the moored raft, including HUD and
 # the actual pause path. The rain must stay frozen while the HUD updates.
 g.voyage.hud.visible=true
 g.weather.select(3,true)
 g.camera.fov=65.
 g.camera.set_cull_mask_value(g.body.HEAD_LAYER,false)
 g.yaw=.26
 press(KEY_P)
 var at:float=g.clock
 var seconds:float=g.weather.seconds
 var rain:float=g.weather.rain
 var wind:Vector2=g.weather.wind
 for i in 12:g._process(STEP)
 if not g.paused_motion or g.clock!=at or g.weather.seconds!=seconds or g.weather.rain!=rain or g.weather.wind!=wind:
  errors.append("Weather advanced while paused")
 await capture_weather("mana_pov_rain_paused_dusk")
 press(KEY_P)
 press(KEY_F1)
 g._process(0.)
 if g.voyage.panel!=g.voyage.HELP or g.paused_motion:errors.append("Cannot open help after pause")
 await capture_weather("mana_help_rain_dusk")
 press(KEY_ESCAPE)
 g.voyage.hud.visible=false

func shots()->void:
 g.voyage.hud.visible=false
 place(Vector2.ZERO,3.7)
 await series("spawn",Vector3(.065,2.,1.445),Vector3(.065,.24,-10.95),65.)
 place(nav.BERTH[0],6.7,false,true)
 await series("mana",Vector3(1.28,2.21,-51.2),Vector3(5.95,.98,-62.1),61.)
 await player_views()
 # Wake and island in one frame. Simulate once, then vary only the sky.
 g.weather.select(1,true)
 place(Vector2(17.,14.),7.,true)
 sail(Vector2.UP)
 for i in 180:g._process(STEP)
 var center:Vector3=nav.world(nav.point)
 await series("tern",center+Vector3(-6.9,3.6,10.3),center+Vector3(1.,1.35,-3.8),58.)
