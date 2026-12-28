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
var sea_mat := ShaderMaterial.new()
var light := DirectionalLight3D.new()
var env := Environment.new()
var flame:MeshInstance3D
var lantern := OmniLight3D.new()
var mats := {}
var wave_list:=PackedVector4Array()
var speeds:=PackedVector2Array()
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
var rise=.0
var roll=.0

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
 prepare_land()
 set_sun(diary.sunset)
 camera.near=.038
 camera.far=9900.
 camera.fov=65.
 add_child(camera)
 camera.current=true
 game_audio.stream=WASH
 game_audio.volume_db=-.2
 add_child(birds)
 planks.volume_db=-16.
 add_child(planks)
 for i in 6:
  clips.append(load("res://assets/board%d.wav"%i))
  sand_steps.append(load("res://assets/sand%d.wav"%i))
 add_child(game_audio)
 if not quiet:game_audio.play()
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
 if args.has("checks"):self_check()

func tex(asset:String)->Texture2D:
 return load("res://assets/"+asset)

func surface_material(k:String,al:Color):
 var m=ShaderMaterial.new()
 if k=="Lamp":
  m.shader=preload("res://glass.gdshader")
  return m
 m.shader=SURFACE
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
 if k=="Flame":m.set_shader_parameter("emit_power",8.)
 if k=="Led":m.set_shader_parameter("emit_power",1.33)
 m.set_shader_parameter("surface",kind)
 m.set_shader_parameter("tint",al)
 m.set_shader_parameter("metal",metallic)
 m.set_shader_parameter("shine",smooth)
 m.set_shader_parameter("patina",wear)
 m.set_shader_parameter("grain",tex(timber+"_albedo.jpg"))
 m.set_shader_parameter("arm",tex(timber+"_arm.jpg"))
 m.set_shader_parameter("relief",tex((timber if kind in [1,2] else "oxide")+"_normal.jpg"))
 m.set_shader_parameter("oxide",tex("oxide_albedo.jpg"))
 m.set_shader_parameter("strand",tex("cord.png"))
 m.set_shader_parameter("freckle",tex("surf.png"))
 return m

func prepare_sea():
 sea_mat.shader=SEA
 var lengths=[36.,23.4,16.9,12.6,9.73,7.63,6.17,4.87,3.8,2.77,2.14,1.67,1.28,1.08,.87]
 var heights=[.101,.079,.049,.048,.042,.034,.029,.026,.023,.017,.013,.012,.008,.006,.005]
 var directions=[47.,-13.,76.,12.,32.,98.,-28.,72.,11.,140.,34.,87.,52.,-17.,14.]
 for i in lengths.size():
  var k:float=TAU/lengths[i]
  var a:float=deg_to_rad(directions[i])
  wave_list.append(Vector4(cos(a),sin(a),k,heights[i]))
  speeds.append(Vector2(sqrt(9.81*k),fmod(13.45*i*i+1.6*i,TAU)))
 sea_mat.set_shader_parameter("waves",wave_list)
 sea_mat.set_shader_parameter("motion",speeds)
 sea_mat.set_shader_parameter("focus_map",tex("focusing.png"))
 sea_mat.set_shader_parameter("detail",tex("ripples.png"))
 sea_mat.set_shader_parameter("lather",tex("surf.png"))
 # Continuous grid with dense, near-field crests and a curved horizon
 var res:=384
 var vertices:=PackedVector3Array()
 var ids:=PackedInt32Array()
 for row in res+1:
  for col in res+1:
   var p=Vector2(col-res/2,row-res/2)
   var d=p.length()
   var f=d/(res*.50)
   var dist=.083*d+25.*pow(f,4.)+73.*pow(f,8.)+5700.*pow(f,27.)
   var q=p.normalized()*min(6200.,dist)
   vertices.append(Vector3(q.x,0.,q.y))
   if row<res and col<res:
    var j=row*(res+1)+col
    ids.append_array(PackedInt32Array([j,j+1,j+res+1,j+1,j+res+2,j+res+1]))
 var a=[]
 a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=vertices
 a[Mesh.ARRAY_INDEX]=ids
 var am=ArrayMesh.new()
 am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 var mesh=MeshInstance3D.new()
 mesh.mesh=am
 mesh.name="Pacific"
 ocean_mesh=mesh
 sea_mat.set_shader_parameter("pier",PackedVector2Array(nav.BERTH))
 mesh.material_override=sea_mat
 mesh.extra_cull_margin=6.
 mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mesh)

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

func set_lamp(on:bool):
 lit=on
 lantern.visible=lit
 if flame:flame.visible=on
 if mats.has("Lamp"):mats.Lamp.set_shader_parameter("power",1. if on else 0.)

func height(p:Vector2)->float:
 var h:=0.
 for i in 12:
  var w=wave_list[i]
  var theta=w.z*(p.x*w.x+p.y*w.y)-speeds[i].x*clock+speeds[i].y
  h+=w.w*sin(theta)
 return h

func sea_center()->Vector2:
 return surf.sea_center() if surf.active else nav.point

func surface_y(p:Vector2):
 # Invert the horizontal Gerstner warp to keep the floating props on the rendered surface.
 var q=p
 var y=0.
 var lift=surf.sea.swell(p,clock)
 var center=sea_center()
 for j in 2:
  var offset=Vector2.ZERO
  var radial=(q-center).length()
  var detail=smoothstep(6.,35.,radial)*1.61
  y=0.
  for i in wave_list.size():
   var w=wave_list[i]
   var phase=w.z*(q.x*w.x+q.y*w.y)+detail*sin((-q.x*w.y*.171+q.y*w.x*.183)+.21*clock+i)-speeds[i].x*clock+speeds[i].y
   var amplitude=w.w*(1.-smoothstep(80.,290.,radial*w.z))
   y+=amplitude*sin(phase)
   if not j:offset+=Vector2(w.x,w.y)*(.61*amplitude*cos(phase))
  if not j:
   # The folded sheet sheds horizontal chop as the wall gets steeper.
   q=p-offset*(1.-smoothstep(.05,4.,lift))
   if lift>0.:lift=surf.sea.swell(q,clock)
 return y*(1.-.64*smoothstep(.05,4.,lift))+lift

func set_window_label():
 get_window().title="漂流小镇   •   MANA"
 DisplayServer.window_set_title(get_window().title)

func place_raft():
 var face=nav.forward()
 var side=Vector2(-face.y,face.x)
 var half_beam=1.09 if nav.tern else 1.88
 var length_sample=2.67 if nav.tern else 2.36
 var left=height(nav.point-side*half_beam)
 var right=height(nav.point+side*half_beam)
 var bow=height(nav.point+face*length_sample)
 var stern=height(nav.point-face*length_sample)
 var anchoring=.088 if nav.moored>=0 else 1.
 var throttle=clampf(absf(nav.speed)/nav.BOOST_SPEED,0.,1.)
 var tilt=clampf(nav.speed*nav.turn*.0045,-.043,.043)
 var chop=anchoring*(1.-.4*throttle)
 var target_y=(left+right+bow+stern)*.25*chop

 bob=Basis.from_euler(Vector3((bow-stern)*.205*chop+.027*throttle,0,(right-left)*.245*chop-tilt))
 var plane=Transform3D(Basis(Vector3.UP,nav.course)*bob,nav.world(nav.point,.414+target_y))
 if nav.tern:
  # Keep the wooden raft at its own berth, including the wheel, radio and lights.
  raft.transform=Transform3D(Basis.IDENTITY,nav.world(nav.BERTH[0],.414))
  site.tern.sail(self,plane,throttle)
 else:raft.transform=plane
 voyage.motor.global_position=plane*Vector3(0,.01,2.77)
 sea_mat.set_shader_parameter("pilot_boat",nav.tern)
 var center=sea_center()
 ocean_mesh.position=nav.world(center)
 sea_mat.set_shader_parameter("sea_center",center)
 sea_mat.set_shader_parameter("clock",clock)
 sea_mat.set_shader_parameter("hull",nav.point if raft.visible else Vector2(9999.,9999.))
 sea_mat.set_shader_parameter("bow",face)
 sea_mat.set_shader_parameter("throttle",throttle)
 sea_mat.set_shader_parameter("raft_plane",Vector4(plane.basis.y.x,plane.basis.y.y,plane.basis.y.z,plane.origin.y))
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
 if stable:anchor.y=eye+.414+gangway
 var yaw_basis=Basis(Vector3.UP,nav.course)
 camera.global_position=anchor+yaw_basis*body.eye_offset(self,dt)
 var view=Basis.from_euler(Vector3(pitch,yaw,0.))
 var follow=(0. if stable else (.09 if voyage.camera_mode else (.21 if nav.steering else .32)))*(1.-shore)
 camera.global_basis=yaw_basis*Basis().slerp(bob,follow)*view
 var target_fov=voyage.lens if voyage.camera_mode else (32. if zoom else (68. if nav.steering else 65.))
 if not zoom and not voyage.camera_mode:target_fov=lerpf(target_fov,46.5,voyage.talk_focus)
 camera.fov=lerpf(camera.fov,target_fov,1.-exp(-dt*12.))

func _process(delta):
 if leaving:return
 var dt=minf(delta,.05)
 var flow=dt if not paused_motion and not voyage.frozen() else 0.
 if flow>0.:clock+=flow
 if surf.active:surf.tick_motion(flow)
 else:voyage.drive(flow)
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
 site.tick(flow)
 if not surf.active or pod.age>=0.:pod.tick(flow)
 voyage.tick(dt)
 body.visible=not surf.active and not nav.aboard_tern()
 if body.visible:body.tick(dt)
 else:body.page_hands()
 reflection.tick()
func leave_scene(exit_code=0):
 if leaving:return
 leaving=true
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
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

