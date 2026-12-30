extends Node3D
# First Drift • metres, north at -Z
const SURFACE = preload("res://salt.gdshader")
const SEA = preload("res://water.gdshader")
const SKY = preload("res://sky.gdshader")
const HULL = preload("res://assets/raft.glb")
const WASH = preload("res://assets/wash.wav")
const DAY = preload("res://assets/morning.hdr")
const GOLD = preload("res://assets/gold.hdr")
var camera := Camera3D.new()
var raft := Node3D.new()
var rocks:Node3D
var rock_mats:={}
var sky_mat := ShaderMaterial.new()
# Always publish the same frame to both meshes, including writes made
# between simulation ticks (weather, shots, late camera and wake updates).
class WaterMaterials:
 var pacific:=ShaderMaterial.new()
 var reef:=ShaderMaterial.new()
 func set_shader_parameter(key:StringName,value):
  pacific.set_shader_parameter(key,value)
  reef.set_shader_parameter(key,value)
 func get_shader_parameter(key:StringName):
  return pacific.get_shader_parameter(key)
var sea_mat := WaterMaterials.new()
var light := DirectionalLight3D.new()
var env := Environment.new()
var flame:MeshInstance3D
var lantern := OmniLight3D.new()
var mats := {}
var ocean=preload("res://ocean_swell.gd").new()
var motion=preload("res://boat_motion.gd").new()
var wake=preload("res://boat_wake.gd").new()
var boat_camera=preload("res://boat_camera.gd").new()
var clock:=3.7
var pitch:=-.141
var yaw:=0.0
var eye:=1.57
var pos:=Vector2(.065,1.445)
var vel:=Vector2.ZERO
var pace:=0.0
var low:=false
var evening:=false
var lit:=false
var stable:=false
var zoom:=false
var dimmer:ColorRect
var changing_seat:=false
var testing:=false
var birds=preload("res://terns.gd").new()
var planks:=AudioStreamPlayer.new()
var clips=[]
var sand_steps=[]
var foot_gap=0.
var previous_step=-1
var muted=false
var weather=preload("res://weather_system.gd").new()
var weather_fx=preload("res://weather_fx.gd").new()
var soundscape=preload("res://ocean_audio.gd").new()
var game_audio:=AudioStreamPlayer.new()
var sitting:=false
var ui:Control
var status:Label
var status_left:=0.0
var args=OS.get_cmdline_user_args()
var leaving:=false
var paused_motion:=false
var nav=preload("res://pilot.gd").new()
var diary=preload("res://diary.gd").new()
var site=preload("res://port_art.gd").new()
var reflection=preload("res://reflections.gd").new()
var voyage=preload("res://voyage.gd").new()
var pod=preload("res://dolphins.gd").new()
var font=SystemFont.new()
var ocean_mesh:MeshInstance3D
var extra_fov=0.
var bob=Basis.IDENTITY
var player_lock=false
var body=preload("res://body.gd").new()
var surf=preload("res://surf.gd").new()
var quiet=false
var sandbox=false

func _ready():
 testing=args.has("checks")
 sandbox=testing or args.has("sandbox")
 quiet=sandbox
 diary.start(sandbox)
 nav.target=diary.target
 if diary.place>=0:nav.moor(diary.place)
 if diary.tern:
  nav.tern=true
  pos=Vector2(0,-4.32)
 font.font_names=PackedStringArray(["Noto Sans SC","Noto Sans CJK SC","DengXian","Microsoft YaHei UI"])
 font.font_weight=530
 get_tree().auto_accept_quit=false
 if not sandbox:
  Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
  set_window_label.call_deferred()
 var world:=WorldEnvironment.new()
 world.environment=env
 env.background_mode=Environment.BG_SKY
 env.sky=Sky.new()
 sky_mat.shader=SKY
 env.sky.sky_material=sky_mat
 env.sky.radiance_size=Sky.RADIANCE_SIZE_256
 env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
 env.ambient_light_sky_contribution=.85
 env.ambient_light_color=Color("acd3ef")
 env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
 env.tonemap_mode=Environment.TONE_MAPPER_ACES
 env.tonemap_white=6.6
 env.ssao_enabled=true
 env.ssao_radius=.47
 env.ssao_intensity=3.15
 env.ssao_detail=.86
 env.ssao_power=1.35
 env.ssao_sharpness=.88
 env.ssao_light_affect=.26
 env.glow_enabled=true
 env.glow_intensity=.238
 env.glow_hdr_threshold=1.32
 env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
 env.adjustment_enabled=true
 env.adjustment_saturation=1.013
 add_child(world)
 light.shadow_enabled=true
 light.directional_shadow_max_distance=56.
 light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
 light.directional_shadow_split_1=.21
 light.directional_shadow_blend_splits=true
 light.shadow_bias=.027
 light.shadow_normal_bias=.59
 light.light_angular_distance=.51
 light.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
 add_child(light)
 add_child(raft)
 var model=HULL.instantiate()
 raft.add_child(model)
 for m in model.find_children("*","MeshInstance3D",true,false):
  for i in m.mesh.get_surface_count():
   if m.name=="FlameCore":flame=m
   var src=m.mesh.surface_get_material(i)
   var k=src.resource_name
   if not mats.has(k):
    mats[k]=surface_material(k,src.albedo_color)
   m.set_surface_override_material(i,mats[k])
 lantern.position=Vector3(-.614,.251,-1.216)
 lantern.light_color=Color("ffab5d")
 lantern.omni_range=3.9
 lantern.omni_attenuation=1.65
 lantern.light_energy=.518
 lantern.shadow_enabled=false
 raft.add_child(lantern)
 prepare_sea()
 add_child(wake)
 wake.setup(self)
 prepare_land()
 set_sun(diary.sunset)
 camera.near=.038
 camera.far=9900.
 camera.fov=65.
 add_child(camera)
 camera.current=true
 game_audio.stream=WASH
 game_audio.volume_db=-60.
 add_child(birds)
 planks.volume_db=-16.
 add_child(planks)
 for i in 6:
  clips.append(load("res://assets/board%d.wav"%i))
  sand_steps.append(load("res://assets/sand%d.wav"%i))
 add_child(game_audio)
 add_child(site)
 site.setup(self)
 add_child(pod)
 pod.setup(self)
 add_child(voyage)
 voyage.setup(self)
 place_raft()
 move_player(.016)
 site.tick(.0)
 add_child(body)
 body.setup(self)
 add_child(surf)
 surf.setup(self)
 add_child(reflection)
 reflection.setup(self)
 weather.setup(self)
 add_child(weather_fx)
 weather_fx.setup(self)
 add_child(soundscape)
 soundscape.setup(self)
 if args.has("checks"):self_check()

func tex(asset:String)->Texture2D:
 return load("res://assets/"+asset)

# Store normal XY, AO and roughness in one linear texture. Keep the
# original mip bytes, including the very last 1x1. Rebuilding mips after
# packing would change the imported normals and their roughness response.
var wood_maps:Dictionary={}
func wood_map(key:String)->Texture2D:
 if not wood_maps.has(key):
  var normal:=tex(key+"_normal.jpg").get_image()
  var arm:=tex(key+"_arm.jpg").get_image()
  var combined:=join_wood(normal,arm)
  wood_maps[key]=ImageTexture.create_from_image(combined) if combined else null
 return wood_maps[key]

static func join_wood(normal:Image,arm:Image)->Image:
 if not normal or not arm or normal.get_size()!=arm.get_size() or normal.get_mipmap_count()!=arm.get_mipmap_count():return null
 if normal.is_empty() or not normal.has_mipmaps():return null
 # A different target format may require compression or wider channels.
 # Leave it on the two-sampler path instead of converting its precision.
 var sheet:Image
 var column:=0
 for source:Image in [normal,arm]:
  var fmt:=source.get_format()
  if fmt not in [Image.FORMAT_RG8,Image.FORMAT_RGB8,Image.FORMAT_RGBA8]:return null
  var stride:=2 if fmt==Image.FORMAT_RG8 else (3 if fmt==Image.FORMAT_RGB8 else 4)
  @warning_ignore("integer_division")
  var pixels:=source.get_data_size()/stride
  if pixels>Image.MAX_HEIGHT:return null
  # Treat all imported levels as one column. Joining the two RG8
  # columns side by side produces one RGBA8 texel per row.
  if not sheet:sheet=Image.create_empty(2,pixels,false,Image.FORMAT_RG8)
  var flat:=Image.create_from_data(1,pixels,false,fmt,source.get_data())
  flat.convert(Image.FORMAT_RG8)
  sheet.blit_rect(flat,Rect2i(0,0,1,pixels),Vector2i(column,0))
  column+=1
 return Image.create_from_data(normal.get_width(),normal.get_height(),true,Image.FORMAT_RGBA8,sheet.get_data())

func surface_material(k:String,al:Color):
 var m=ShaderMaterial.new()
 if k=="Lamp":
  m.shader=preload("res://glass.gdshader")
  return m
 var kind=0
 var timber="timber"
 var wear=.21
 var smooth=.58
 var metallic=0.
 if k in ["Deck","Spar","Timber","Oak"]:
  kind=2 if k=="Deck" else 1
  al={"Deck":Color(1.20,1.12,1.04),"Spar":Color(.84,.72,.63),"Timber":Color(.83,.79,.69),"Oak":Color(.98,.96,.93)}[k]
  if k=="Oak":timber="oak"
 elif k in ["Rope","Line"]:
  kind=3
 elif k in ["Canvas","Signal"]:
  kind=4
 elif k in ["Iron","Zinc","Nails","Brass"]:
  wear=.57 if k=="Iron" else .28
  metallic=.77
  smooth=.405
 elif k in ["Paint","Faded","Stripe"]:
  wear=.47
  smooth=.425
  metallic=.105
 elif k in ["Glass","Led","Lamp","Stencil"]:
  wear=.0
  smooth=.22
 elif k in ["Buoy","Chalk"]:
  wear=.18
  smooth=.47
 # Split once at creation. Only the cloth needs vertex animation and backlighting.
 match kind:
  1,2:
   var pair:=wood_map(timber)
   if pair:
    m.shader=preload("res://salt_timber_pair.gdshader")
    m.set_shader_parameter("arm",pair)
   else:
    m.shader=preload("res://salt_timber.gdshader")
    m.set_shader_parameter("arm",tex(timber+"_arm.jpg"))
    m.set_shader_parameter("relief",tex(timber+"_normal.jpg"))
  3:m.shader=preload("res://salt_cord.gdshader")
  4:m.shader=preload("res://salt_canvas.gdshader")
  _:
   m.shader=SURFACE
   m.set_shader_parameter("relief",tex("oxide_normal.jpg"))
 if k=="Flame":m.set_shader_parameter("emit_power",8.)
 if k=="Led":m.set_shader_parameter("emit_power",1.33)
 m.set_shader_parameter("surface",kind)
 m.set_shader_parameter("tint",al)
 m.set_shader_parameter("metal",metallic)
 m.set_shader_parameter("shine",smooth)
 m.set_shader_parameter("patina",wear)
 m.set_shader_parameter("grain",tex(timber+"_albedo.jpg"))
 m.set_shader_parameter("oxide",tex("oxide_albedo.jpg"))
 m.set_shader_parameter("strand",tex("cord.png"))
 m.set_shader_parameter("freckle",tex("surf.png"))
 return m

func prepare_sea():
 sea_mat.pacific.shader=SEA
 sea_mat.reef.shader=preload("res://water_break.gdshader")
 sea_mat.set_shader_parameter("focus_map",tex("focusing.png"))
 sea_mat.set_shader_parameter("detail",tex("ripples.png"))
 sea_mat.set_shader_parameter("lather",tex("surf.png"))
 var parts:=[]
 ocean_mesh=sea_piece(preload("res://ocean_grid.gd").build(parts))
 ocean_mesh.name="Pacific"
 add_child(ocean_mesh)
 for sector:ArrayMesh in parts:ocean_mesh.add_child(sea_piece(sector))

func sea_piece(part:ArrayMesh)->MeshInstance3D:
 var piece:=MeshInstance3D.new()
 piece.mesh=part
 piece.material_override=sea_mat.pacific
 # Pacific vertices shift vertically with the swell and horizon drop.
 var bounds:=part.get_aabb()
 bounds.position.y=-12.
 bounds.size.y=24.
 piece.custom_aabb=bounds
 piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return piece

func prepare_land():
 rocks=preload("res://assets/skerries.glb").instantiate()
 add_child(rocks)
 for m in rocks.find_children("*","MeshInstance3D",true,false):
  m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  m.lod_bias=2.3
  for i in m.mesh.get_surface_count():
   var k=m.mesh.surface_get_material(i).resource_name
   if not rock_mats.has(k):
    var material=ShaderMaterial.new()
    material.shader=preload("res://rock.gdshader")
    material.set_shader_parameter("fleck",tex("surf.png"))
    material.set_shader_parameter("kind",["Shore","Brush","Trunk","Frond","Stone"].find(k))
    rock_mats[k]=material
   m.set_surface_override_material(i,rock_mats[k])

func set_sun(golden:bool):
 evening=golden
 var azimuth=deg_to_rad(15.4 if golden else 126.)
 var el=deg_to_rad(5.2 if golden else 42.6)
 var direction=Vector3(sin(azimuth)*cos(el),sin(el),-cos(azimuth)*cos(el))
 light.look_at(-direction)
 light.light_color=Color("ffbe80") if golden else Color("fff3dc")
 light.light_energy=1.39 if golden else 2.06
 env.ambient_light_energy=.64 if golden else .73
 env.tonemap_exposure=.78 if golden else .93
 for m in [sky_mat,sea_mat]+rock_mats.values():
  m.set_shader_parameter("sun",direction)
  m.set_shader_parameter("angle",(.613 if golden else .595)-azimuth/TAU)
  m.set_shader_parameter("dusk",float(golden))
  m.set_shader_parameter("dome",GOLD if golden else DAY)
  m.set_shader_parameter("exposure",.58 if golden else 1.26)
 set_lamp(golden)
 weather.relight()

func set_lamp(on:bool):
 lit=on
 lantern.visible=lit
 if flame:flame.visible=on
 if mats.has("Lamp"):mats.Lamp.set_shader_parameter("power",1. if on else 0.)

func height(p:Vector2)->float:
 return ocean.height(p,clock)

func sea_center()->Vector2:
 return surf.sea_center() if surf.active else nav.point

func surface_y(p:Vector2)->float:
 return ocean.height(p,clock)

func set_window_label():
 get_window().title="漂流小镇   •   MANA"
 DisplayServer.window_set_title(get_window().title)

func anchored()->bool:
 return nav.moored>=0 or surf.active or voyage.camera_mode or voyage.fishing.phase!=0 or (not nav.steering and nav.anchored)

func place_raft():
 # Teleports, vessel changes and the initial frame also need a valid pose.
 motion.step(nav,ocean,clock,0.,anchored())
 var face=nav.forward()
 bob=Basis.from_euler(Vector3(motion.pitch,0.,motion.roll))
 var plane=Transform3D(Basis(Vector3.UP,nav.course)*bob,nav.world(nav.point,.414+motion.heave))
 if nav.tern:
  # Keep the wooden raft at its own berth, including the wheel, radio and lights.
  raft.transform=Transform3D(Basis.IDENTITY,nav.world(nav.BERTH[0],.414))
  site.tern.sail(self,plane)
 else:raft.transform=plane
 voyage.motor.global_position=plane*Vector3(0,.01,2.77)
 sea_mat.set_shader_parameter("pilot_boat",nav.tern)
 var center=sea_center()
 ocean_mesh.position=nav.world(center)
 sea_mat.set_shader_parameter("sea_center",center)
 sea_mat.set_shader_parameter("hull",nav.point if raft.visible else Vector2(9999.,9999.))
 sea_mat.set_shader_parameter("bow",face)
 sea_mat.set_shader_parameter("hull_inverse",plane.basis.transposed())
 sea_mat.set_shader_parameter("hull_height",motion.heave if nav.tern else plane.origin.y)
 if lit:
  var variation=sin(clock*7.31)*.049+sin(clock*24.736)*.053+sin(clock*10.812)*.036
  lantern.light_energy=.45*(1.+variation)
  mats.Lamp.set_shader_parameter("power",1.+variation)
  if flame:flame.scale.y=1.+variation*.29
 for k in ["Signal","Canvas"]:
  if mats.has(k):mats[k].set_shader_parameter("clock",clock)

func walkable(p:Vector2)->bool:
 if nav.aboard_tern():return site.tern.on_deck(p)
 if nav.tern and p.y> -3.96:return false
 return nav.walkable(p)
func move_player(dt):
 var wish=Vector2.ZERO
 if not sitting and not changing_seat and not sandbox and not nav.steering and not player_lock and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
  wish=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
  wish+=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
  wish=wish.limit_length(1.).rotated(-yaw)
 vel=vel.move_toward(wish*(.95 if low else 2.26),dt*8.6)
 for i in 2:
  var q=pos
  q[i]+=vel[i]*dt
  if walkable(q):pos=q
  else:vel[i]=0.
 pace+=vel.length()*dt*5.45
 eye=lerpf(eye,voyage.eye_height() if sitting else (.965 if low else (1.48 if nav.steering else 1.57)),1.-exp(-dt*8.))
 foot_gap-=vel.length()*dt
 if foot_gap<0. and vel.length()>.24 and not sitting:
  foot_gap=.56 if low else .713
  if not muted and not quiet:
   previous_step=(previous_step+randi_range(1,5))%6
   var sand=nav.on_sand(pos)
   planks.stream=sand_steps[previous_step] if sand else clips[previous_step]
   planks.pitch_scale=randf_range(.876,1.05)
   planks.volume_db=(-21. if low else -16.)-(5.92 if sand else 0.)
   planks.play()
 if nav.aboard_tern():
  site.tern.view(self,dt)
  return
 var sway=0. if stable else vel.length()*.011*sin(pace)
 var shore=smoothstep(2.24,3.8,-pos.y) if nav.moored>=0 else 0.
 var gangway=.072*smoothstep(2.29,2.77,-pos.y)*(1.-smoothstep(3.38,3.845,-pos.y)) if nav.moored>=0 else 0.
 gangway+=nav.dock_height(pos)
 var base=eye+sway+gangway
 var anchor=raft.global_transform*Vector3(pos.x,base,pos.y)
 if shore>0.:anchor=anchor.lerp(nav.world(nav.point+pos,.414+base),shore)
 if stable and nav.moored>=0:anchor.y=eye+.414+gangway
 var yaw_basis=Basis(Vector3.UP,nav.course)
 var follow=(0. if stable else (.09 if voyage.camera_mode else (.21 if nav.steering else .32)))*(1.-shore)
 boat_camera.deck(self,anchor+yaw_basis*body.eye_offset(self,dt),follow,dt)
 var target_fov=voyage.lens if voyage.camera_mode else (32. if zoom else (68. if nav.steering else 65.))
 if not zoom and not voyage.camera_mode:target_fov=lerpf(target_fov,46.5,voyage.talk_focus)
 camera.fov=lerpf(camera.fov,target_fov,1.-exp(-dt*12.))

func _process(delta):
 if leaving:return
 var dt=minf(delta,.05)
 var flow=dt if not paused_motion and not voyage.frozen() else 0.
 weather.tick(flow)
 if flow>0.:
  # Both helm thrust and external displacement use the same short step
  # and collision sweep. Scene, spray and profile uploads run once per draw.
  var ticks=maxi(1,ceili(flow*60.-.000001))
  var step:float=flow/ticks
  for j in ticks:
   clock+=step
   if not surf.active:
    if nav.steering:voyage.drive(step)
    else:nav.tick(step)
   motion.step(nav,ocean,clock,step,anchored() or changing_seat)
   if changing_seat:break
  if surf.active:surf.tick_motion(flow)
 if not rocks.visible and nav.near_reef():
  rocks.visible=true
  sea_mat.set_shader_parameter("land",true)
 place_raft()
 birds.position=nav.world(nav.point*.63)
 birds.tick(clock,flow,not muted and not quiet and flow>0.)
 surf.sea.update(sea_center())
 if surf.active:surf.render(flow)
 else:
  move_player(dt)
  surf.on_deck()
 wake.tick(flow)
 var lens:=camera.global_position
 sea_mat.set_shader_parameter("chase_lens",Vector4(lens.x,lens.y,lens.z,float(nav.tern and nav.steering)))
 site.tick(flow)
 if not surf.active or pod.age>=0.:pod.tick(flow)
 voyage.tick(dt)
 weather_fx.tick(flow)
 soundscape.tick(dt)
 body.visible=not surf.active and not nav.aboard_tern()
 if body.visible:body.tick(dt)
 else:body.page_hands()
 reflection.tick()
func leave_scene(exit_code=0):
 if leaving:return
 leaving=true
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 soundscape.detach()
 weather_fx.detach()
 weather.detach()
 voyage.close_game()
 surf.hush()
 game_audio.stop()
 planks.stop()
 birds.sound.stop()
 pod.hush()
 var drained_at=Time.get_ticks_msec()+242
 var fade=create_tween()
 fade.tween_property(dimmer,"modulate:a",1.,.231)
 await fade.finished
 # A fast GPU can finish the fade before the audio mix thread retires the last cue.
 while Time.get_ticks_msec()<drained_at:await get_tree().process_frame
 reflection.detach()
 raft.queue_free()
 await get_tree().process_frame
 get_tree().quit(exit_code)

func _notification(what):
 if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree() and is_node_ready():
  leave_scene()
  return
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not sandbox and is_node_ready() and not leaving:
  voyage.lose_focus()

func _unhandled_input(event):
 if testing or changing_seat or leaving:return
 voyage.input(event)

func notify_user(message):
 voyage.say(message)

func self_check():
 var fails=[]
 if not walkable(Vector2(.065,1.445)) or not walkable(Vector2(.91,1.36)):fails.append("spawn")
 if not (mats.size()==26 and rock_mats.size()==5 and site.meshes.size()>=9):fails.append("materials")
 for p in [Vector2(-1.28,-1.13),Vector2(-.61,-1.21),Vector2(1.43,-1.54),Vector2(.94,2.06),Vector2(-1.47,1.94),Vector2(0,2.68),Vector2(1.95,0),Vector2(0,-2.62)]:
  if walkable(p):fails.append(p)
 for i in 200:
  clock=i*.2
  place_raft()
  if raft.position.y<.01 or raft.position.y>.85 or raft.rotation.length()>.19:fails.append("swell")
 if game_audio.stream.loop_mode!=AudioStreamWAV.LOOP_FORWARD:fails.append("audio loop")
 print("SCENE CHECK  ",fails,"  •  ",mats.size()," surfaces  /  ",rock_mats.size()," island surfaces")
 get_tree().quit(1 if fails.size() else 0)
