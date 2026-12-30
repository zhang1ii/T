extends Node3D
const PACK=preload("res://assets/harbor.glb")
const QUAY=preload("res://assets/mana.glb")
const PIER_LANTERN=preload("res://assets/pier_lantern.glb")
const SHORE=preload("res://shore.gdshader")
var title_font=SystemFont.new()
var island=preload("res://island.gd").new()
const NAV=preload("res://pilot.gd")
var people=preload("res://residents.gd").new()
var g
var nav
var diary
var meshes={}
var mats={}
var piers=[]
var bridge
var studio_root=Node3D.new()
var vent
var boardprints=[]
var boardstock=[]
var wheel
var throttle
var knots_label
var pilot_label
var heading_label
var bell
var bell_time=8.
var chime=AudioStreamPlayer3D.new()
var needle
var launch
var tern=preload("res://tern.gd").new()
var print_image
var absent
var poles=[]
var light_house
var look
var beam
var disc
var mother
var keeper
var blur:ShaderMaterial
var beacon_light
var caption
var col=[]
var steam=[]
var sprout=[]
var moor_tug=1.
var running_tug=false
var launch_eta=0.
var launch_from=Vector2.ZERO
var launch_ctrl=Vector2.ZERO
var launch_to=Vector2.ZERO
var last_sun=false
var lamp_points=[]
var subs=[]
var table_print
var cup
var mug_hand
var sailing=0
var zone=0
var start_tug=Vector2.ZERO
var destination_tug=Vector2.ZERO
var pier_cove=Vector2.ZERO
var family_print
var print_mount
var walk_home=false
var have_tray=false
var tug_speed=0.
var font
const GOLD=Color("f8ce81")
const MILK=Color("fff0d3")
const TEAL=Color("94e5ce")
func setup(game):
 g=game
 island.g=g
 nav=g.nav
 diary=g.diary
 font=game.font
 var pack=PACK.instantiate()
 for m in pack.find_children("*","MeshInstance3D",true,false):
  meshes[m.name]=m.mesh
  for i in m.mesh.get_surface_count():
   var src=m.mesh.surface_get_material(i)
   var k=src.resource_name
   if not mats.has(k):mats[k]=material(k,src)
 pack.free()
 pack=QUAY.instantiate()
 for m in pack.find_children("*","MeshInstance3D",true,false):
  meshes[m.name]=m.mesh
  for i in m.mesh.get_surface_count():
   var src=m.mesh.surface_get_material(i)
   var k=src.resource_name
   if not mats.has(k):mats[k]=material(k,src)
 pack.free()
 nav.index_sand(meshes.Motu)
 g.sea_mat.set_shader_parameter("tidebed",nav.shore_map())
 title_font.font_names=PackedStringArray(["Arial","Bahnschrift"])
 title_font.font_weight=710
 for i in 3:
  var root=Node3D.new()
  add_child(root)
  root.name=["Sunny","Beacon","Cove"][i]
  root.position=nav.world(nav.BERTH[i],.414)
  piers.append(root)
  for k in [["Jetty","Store","Slipway","Motu","Village","Village0","Village1","Village2","Village3","Village4","Village5","Studio","Canopy","Hills","Fittings","ShoreDetails"],["Station"],["Lookout"]][i]:
   var p=spawn(k,root)
   p.lod_bias=2.1 if i or k in ["Jetty","Store","Slipway"] else .89
   p.extra_cull_margin=1.56
 add_pier_lanterns()
 piers[0].add_child(island)
 island.build(self)
 bridge=spawn("Gangway",self)
 bridge.visible=false
 spawn("Helm",g.raft)
 throttle=spawn("Throttle",g.raft)
 throttle.position=Vector3(-.183,1.068,1.274)
 var panel=Node3D.new()
 g.raft.add_child(panel)
 panel.position=Vector3(-.543,1.145,.959)
 panel.rotation.x=-.38
 knots_label=letters(panel,Vector3(-.045,.012,.055),"0.0",.054,TEAL,0)
 letters(panel,Vector3(-.045,-.032,.055),"K N O T S",.017,TEAL,0)
 pilot_label=letters(panel,Vector3(.076,.021,.055),"STBY",.023,GOLD,0)
 heading_label=letters(panel,Vector3(.076,-.02,.055),"000°",.024,MILK,0)
 bell=spawn("CallBell",piers[0])
 bell.position=Vector3(2.224,1.599,-7.357)
 bell.add_child(chime)
 chime.stream=preload("res://assets/bell.wav")
 chime.unit_size=2.2
 chime.max_distance=42.
 chime.volume_db=-14.
 wheel=spawn("Wheel",g.raft)
 wheel.position=Vector3(-.581,.958,1.311)
 needle=spawn("Needle",g.raft)
 needle.position=Vector3(-.796,1.175,.938)
 cup=spawn("Mug",g.raft)
 cup.position=Vector3(1.603,.47,2.104)
 cup.visible=diary.coffees>0
 family_print=MeshInstance3D.new()
 family_print.mesh=QuadMesh.new()
 family_print.mesh.size=Vector2(.336,.189)
 family_print.material_override=StandardMaterial3D.new()
 family_print.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 family_print.material_override.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 print_mount=spawn("Photomount",g.raft)
 print_mount.basis=Basis(Vector3.UP,-.186)*Basis(Vector3.BACK,-.038)
 print_mount.position=Vector3(-1.284,.257,-1.128)+Basis(Vector3.UP,-.186)*Vector3(.007,.0,.308)
 family_print.position=Vector3(0,.006,.0031)
 print_mount.add_child(family_print)
 launch=spawn("Homebird",self)
 add_child(tern)
 tern.setup(self)
 launch_from=nav.BERTH[1]+Vector2(7.85,-3.04)
 launch_to=nav.BERTH[0]+Vector2(9.68,-9.104)
 pier_cove=nav.BERTH[2]+Vector2(5.62,-6.99)
 zone=2 if diary.actor_notes in [2,3] else (0 if diary.chapter>=3 else 1)
 moor_tug=1.
 setup_shop()
 setup_studio()
 tower()
 add_child(people)
 people.assemble(self)
 preload("res://pier_lighting.gd").configure(self)
 refresh()
 lights()
func material(k,src):
 var exterior=island.architectural(k,src)
 if exterior!=null:return exterior
 if k in ["ReefSand","PalmWood","Peak","Thatch"]:return island.ground_material(k)
 var code=0
 if k in ["Shell","Lagoon","ShellBlue","Patrol","Cobalt","Plank","OldRed","GlassT"]:code=1
 if k in ["Galvanized","TinDark","RustTin","Tin","SandRoof","Copper"]:code=2
 if k in ["Pandanus","Torch","Young","Banana","Koa","Mossy","SeaGrass"]:code=3
 if k=="ReefSand":code=4
 if k in ["ReefRock","Lavastone","Husk"]:code=5
 if k in ["BlueInk","GoldFoil","FoamWhite"]:code=6
 if code>0:
  var paint=ShaderMaterial.new()
  paint.shader=SHORE
  paint.set_shader_parameter("pigment",src.albedo_color)
  paint.set_shader_parameter("grain",g.tex("timber_albedo.jpg"))
  # The normal map uses RG. Use the same texels as the timber on deck.
  var detail=g.wood_map("timber")
  paint.set_shader_parameter("detail",detail if detail else g.tex("timber_normal.jpg"))
  paint.set_shader_parameter("fleck",g.tex("surf.png"))
  paint.set_shader_parameter("iron",g.tex("oxide_albedo.jpg"))
  paint.set_shader_parameter("kind",code)
  if code==3:sprout.append(paint)
  return paint
 if k in ["Moss","Lime","Herb","Stem","Heart","Flower","Petal","Clay","Fresh","Shade","Olive","Linen","CanvasRed","Sailcloth","Reef","Soil"]:
  var m=ShaderMaterial.new()
  m.shader=preload("res://ornament.gdshader")
  m.set_shader_parameter("tint",src.albedo_color)
  m.set_shader_parameter("leaves",k in ["Moss","Lime","Herb","Stem","Heart","Flower","Petal","Clay","Fresh","Shade","Olive"])
  m.set_shader_parameter("cotton",k in ["Linen","CanvasRed","Sailcloth","Reef"])
  m.set_shader_parameter("fleck",g.tex("surf.png"))
  m.set_shader_parameter("fiber",g.tex("cord.png"))
  sprout.append(m)
  return m
 var m=g.surface_material(k,src.albedo_color)
 if k in ["Mullion","SeaGlass","Tug","Milk","Mullion","Vermilion","Gold","Navy","Teak"]:
  m.set_shader_parameter("patina",.265)
  m.set_shader_parameter("shine",.5)
 if k in ["Cup","Coffee","Toast","Tomato","Egg","Bread","Bottle","Pot","Bulb","Beacon","Neon","Chalkboard"]:
  m.set_shader_parameter("patina",.018)
  m.set_shader_parameter("shine",.27)
 if k=="Gunmetal":
  m.set_shader_parameter("metal",.72)
 if k=="Quarry":
  m.set_shader_parameter("patina",.39)
 return m
func spawn(k,parent):
 var m=MeshInstance3D.new()
 m.mesh=meshes[k]
 for i in m.mesh.get_surface_count():
  m.set_surface_override_material(i,mats[m.mesh.surface_get_material(i).resource_name])
 parent.add_child(m)
 m.name=k
 return m
func letters(parent,p,txt,scale,colr=MW,stroke=1):
 var l=Label3D.new()
 l.text=txt
 l.font=font
 l.font_size=68
 l.outline_size=stroke
 l.outline_modulate=Color(.012,.036,.048,.8)
 l.pixel_size=scale/68.
 l.position=p
 l.modulate=colr
 l.no_depth_test=false
 l.double_sided=false
 l.alpha_cut=Label3D.ALPHA_CUT_DISABLED
 l.shaded=false
 parent.add_child(l)
 return l
const MW=Color("f7efcf")
func add_pier_lanterns():
 # Jetty pile positions and oak cap height from mana.py.
 for x in [-1.613,1.613]:
  for z in [-3.724,-6.728]:
   var lamp=PIER_LANTERN.instantiate()
   piers[0].add_child(lamp)
   lamp.position=Vector3(x,.907+.046+.011*.5,z)
   lamp.get_node("Lens").material_override=mats.Bulb
   light_at(lamp,Vector3(0,.167,0),2.35,.78,Color("ffbf79"))
func light_at(parent,p,range_,en,color):
 var l=OmniLight3D.new()
 l.position=p
 l.omni_range=range_
 l.omni_attenuation=1.34
 l.light_energy=en
 l.light_color=color
 l.distance_fade_enabled=true
 l.distance_fade_begin=28.
 l.distance_fade_length=8.
 parent.add_child(l)
 lamp_points.append(l)
 return l
func stencil(where,pt,text,size_,ink):
 var mesh=TextMesh.new()
 mesh.font=title_font
 mesh.font_size=98
 mesh.pixel_size=size_/98.
 mesh.text=text
 mesh.depth=.001
 var sign=MeshInstance3D.new()
 sign.mesh=mesh
 sign.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 where.add_child(sign)
 sign.position=pt
 var base=StandardMaterial3D.new()
 base.albedo_color=ink
 sign.material_override=material("BlueInk",base)
 return sign
func setup_studio():
 piers[0].add_child(studio_root)
 studio_root.name="ShapingRoom"
 studio_root.position=Vector3(NAV.STUDIO.x,.864,-NAV.STUDIO.y)
 studio_root.rotation.y=NAV.STUDIO_ANGLE
 vent=spawn("Ventilator",studio_root)
 vent.position=Vector3(0.,2.211,0.)
 for p in [Vector3(-1.28,1.906,.841),Vector3(1.322,1.904,-1.303)]:
  var lamp=light_at(studio_root,p,3.54,1.317,Color("ffc989"))
  lamp.omni_attenuation=1.21
 var light=OmniLight3D.new()
 light.position=Vector3(-.052,1.911,.731)
 light.light_color=Color("fce2bc")
 light.light_energy=.29
 light.omni_range=3.12
 light.distance_fade_enabled=true
 light.distance_fade_begin=12.
 light.distance_fade_length=6.
 studio_root.add_child(light)
 var paper=StandardMaterial3D.new()
 paper.albedo_color=Color("f7ead1")
 paper.roughness=.887
 var copper=StandardMaterial3D.new()
 copper.albedo_color=Color("d1642e")
 copper.metallic=.63
 copper.roughness=.314
 for i in 4:
  var card=MeshInstance3D.new()
  card.mesh=BoxMesh.new()
  card.mesh.size=Vector3(.833,.508,.009)
  card.position=Vector3(.866+.901*(i%2),2.013-.541*floori(i*.5),-2.034+.004*i)
  card.rotation.z=[.039,-.05,-.023,.014][i]
  card.material_override=paper
  card.name="Print"+str(i)
  studio_root.add_child(card)
  var picture=MeshInstance3D.new()
  picture.mesh=QuadMesh.new()
  picture.mesh.size=Vector2(.769,.43256)
  picture.position=Vector3(0.,-.001,.006)
  picture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var mat=StandardMaterial3D.new()
  mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
  mat.roughness=.87
  mat.metallic_specular=.071
  mat.emission_enabled=true
  mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
  mat.emission=Color.WHITE
  mat.emission_energy_multiplier=.141
  picture.material_override=mat
  card.add_child(picture)
  var pin=MeshInstance3D.new()
  pin.mesh=SphereMesh.new()
  pin.mesh.radius=.017
  pin.mesh.height=.034
  pin.mesh.radial_segments=12
  pin.mesh.rings=5
  pin.position=Vector3(.0,.229,.011)
  pin.material_override=copper
  card.add_child(pin)
  boardstock.append(g.tex("island/card_"+["canoe","lantern","mana","coast"][i]+".jpg"))
  boardprints.append(mat)
func pin_prints():
 g.reflection.invalidate()
 for i in boardprints.size():
  var image=diary.photo(diary.film[i].file) if i<2 and i<diary.film.size() else null
  if image==null:image=boardstock[i]
  var mat=boardprints[i]
  mat.albedo_texture=image
  mat.emission_texture=image
func setup_shop():
 var c=piers[0]
 title_font.font_names=PackedStringArray(["Georgia","Cambria"])
 title_font.font_weight=710
 stencil(c,Vector3(-3.163,3.143,-9.243),"MANA  WHARF",.366,Color("f7e6be"))
 title_font=SystemFont.new()
 title_font.font_names=PackedStringArray(["Arial","Trebuchet MS"])
 title_font.font_weight=710
 stencil(c,Vector3(4.311,3.11,-10.281),"B O A T   R E P A I R",.245,Color("103747"))
 stencil(c,Vector3(-2.13,.804,-10.738),"M A R I N E   S U P P L I E S",.117,Color("e5c992"))
 stencil(c,Vector3(-4.885,.453,-9.788),"M N  -  0 7",.092,Color("eddcaf"))
 absent=Node3D.new()
 c.add_child(absent)
 var mesh=QuadMesh.new()
 mesh.size=Vector2(.534,.30)
 print_image=MeshInstance3D.new()
 print_image.mesh=mesh
 print_image.position=Vector3(-2.095,.546,-10.728)
 c.add_child(print_image)
 var m=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 m.roughness=1.
 print_image.material_override=m
 for x in [-4.753,-2.085]:light_at(c,Vector3(x,3.431,-8.77),1.473,.837,Color("ffbf6a"))
 for x in [3.039,5.585]:light_at(c,Vector3(x,3.338,-9.764),1.49,.784,Color("ffd287"))
 for x in [-6.346,-3.505,-.342]:
  light_at(c,Vector3(x,2.493,-10.032),5.31,1.56,Color("ffbb79"))
 light_at(c,Vector3(-2.101,2.041,-11.51),4.092,2.3,Color("ffcd88"))
 light_at(c,Vector3(-3.364,3.413,-8.029),4.164,1.91,Color("ffda9d"))
 for x in [3.27,5.349]:light_at(c,Vector3(x,2.41,-11.307),5.831,2.12,Color("ffc177"))
 light_at(c,Vector3(2.62,2.267,-8.89),4.114,1.64,Color("ffb971"))
 light_at(piers[2],Vector3(0,2.17,-4.461),4.,1.24,Color("ffb365"))
func tower():
 var p=piers[1]
 stencil(p,Vector3(.366,2.718,-6.999),"KORO    1986",.166,MILK)
 light_at(p,Vector3(.37,2.992,-6.648),3.72,2.32,Color("ffa864"))
 light_house=p.position+Vector3(.366,13.067,-8.723)
 beacon_light=light_at(p,Vector3(.366,13.11,-8.723),5.734,5.25,Color("ffd597"))
 disc=Sprite3D.new()
 disc.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 disc.no_depth_test=false
 disc.transparent=true
 disc.pixel_size=.0671
 var halo=Gradient.new()
 halo.colors=PackedColorArray([Color(1.,.876,.623,.97),Color(1.,.642,.244,.193),Color(1.,.701,.308,.038),Color(1.,.538,.21,.0)])
 halo.offsets=PackedFloat32Array([0.,.21,.416,1.])
 var image=GradientTexture2D.new()
 image.gradient=halo
 image.width=192
 image.height=192
 image.fill=GradientTexture2D.FILL_RADIAL
 image.fill_from=Vector2(.5,.5)
 image.fill_to=Vector2(.999,.5)
 disc.texture=image
 add_child(disc)
 beam=MeshInstance3D.new()
 var cone=CylinderMesh.new()
 cone.top_radius=4.2
 cone.bottom_radius=.439
 cone.height=73.
 cone.cap_top=false
 cone.cap_bottom=false
 beam.mesh=cone
 var fog=ShaderMaterial.new()
 fog.shader=preload("res://shaft.gdshader")
 beam.material_override=fog
 beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(beam)
func lights():
 last_sun=g.evening
 island.sundown(last_sun)
 for l in lamp_points:l.visible=last_sun
 mats.Bulb.set_shader_parameter("emit_power",3.72 if last_sun else .31)
 mats.Led.set_shader_parameter("emit_power",2.4 if last_sun else .04)
 mats.Beacon.set_shader_parameter("emit_power",9.7 if last_sun else .32)
 disc.visible=last_sun
 beam.visible=last_sun
func refresh():
 pin_prints()
 var image=diary.photo(diary.gift) if diary.chapter>=4 else null
 print_image.visible=image!=null
 absent.visible=not print_image.visible
 if image:print_image.material_override.albedo_texture=image
 family_print.visible=diary.family!="" and diary.photo(diary.family)!=null
 print_mount.visible=family_print.visible
 if family_print.visible:family_print.material_override.albedo_texture=diary.photo(diary.family)
 bridge.visible=nav.moored>=0 and not nav.tern
 if bridge.visible:bridge.position=piers[nav.moored].position
func position_at(place):
 return [launch_to,launch_from,pier_cove][place]
func sail_to(place):
 if place==zone and not running_tug:return
 start_tug=position_at(zone)
 destination_tug=position_at(place)
 zone=place
 running_tug=true
 launch_eta=0.
 moor_tug=0.
func tug_home():
 sail_to(0)
func arrive(place=0):
 zone=place
 running_tug=false
 moor_tug=1.
func update_tug(dt):
 var p=position_at(zone)
 var dir=Vector2(0,1)
 if running_tug:
  launch_eta+=dt
  moor_tug=clampf(launch_eta/(19. if zone==0 else 16.),.0,1.)
  var a=start_tug
  var b=a+Vector2(2.,33.)
  var d=destination_tug
  var c=d+Vector2(0.,-33.)
  if zone==2:
   b=a+Vector2(5.,-33.)
   c=d+Vector2(5.,-31.)
  elif a.distance_to(pier_cove)<1.:
   b=a+Vector2(16.,32.)
   c=d+Vector2(12.,-25.)
  p=a.bezier_interpolate(b,c,d,moor_tug)
  dir=a.bezier_derivative(b,c,d,moor_tug).normalized()
  if moor_tug>=1.:arrive(zone)
 tug_speed=move_toward(tug_speed,.88 if running_tug else 0.,dt*1.35)
 var roll=.046*sin(g.clock*1.64+.3)
 launch.position=nav.world(p,.031+g.height(p)*.78)
 launch.basis=Basis(Vector3.UP,nav.angle(dir))*Basis.from_euler(Vector3(.026*sin(g.clock*1.36),0,roll))
 g.sea_mat.set_shader_parameter("launch",p)
 g.sea_mat.set_shader_parameter("launch_bow",dir)
 g.sea_mat.set_shader_parameter("launch_power",tug_speed)

func ring_bell():
 if bell_time<.7:return
 bell_time=0.
 if not g.muted and not g.quiet:
  chime.pitch_scale=randf_range(.986,1.013)
  chime.play()
func tick(dt):
 island.tick(g.clock)
 vent.rotation.y=g.clock*1.547
 update_tug(dt)
 if not nav.tern:tern.float_at(g)
 if tern.visible:tern.pennant.set_shader_parameter("clock",g.clock)
 bell_time+=dt
 if bell_time<4.4:bell.rotation.z=.52*sin(bell_time*11.18)*exp(-bell_time*1.76)
 throttle.rotation.x=lerpf(throttle.rotation.x,-.81*clampf(nav.speed/nav.BOOST_SPEED,-.68,1.),1.-exp(-dt*5.3))
 var knots="%.1f"%(g.motion.velocity.length()*1.9438)
 if knots_label.text!=knots:knots_label.text=knots
 var mode="AUTO" if nav.cruise else ("STBY" if not nav.steering else ("REV" if nav.speed<-.1 else "MAN"))
 if pilot_label.text!=mode:
  pilot_label.text=mode
  pilot_label.modulate=GOLD if mode!="AUTO" else TEAL
 var heading="%03d°"%posmod(roundi(rad_to_deg(-nav.course)),360)
 if heading_label.text!=heading:heading_label.text=heading
 people.tick(dt)
 if last_sun!=g.evening:lights()
 wheel.rotation.z=lerp_angle(wheel.rotation.z,clampf(nav.turn,-1.,1.)*.645,1.-exp(-dt*5.7))
 needle.rotation.y=-nav.course
 for mat in sprout:mat.set_shader_parameter("time",g.clock)
 if g.evening:
  var ray=Vector3(sin(g.clock*.638),-.0288,cos(g.clock*.638)).normalized()
  var aim=(g.camera.global_position-light_house).normalized()
  var amount=pow(maxf(.0,aim.dot(ray)),22.)
  disc.position=light_house+aim*1.39
  disc.modulate=Color(1.,.983,.936,.33+.63*amount)
  disc.pixel_size=.046+.036*amount
  beam.position=light_house+ray*36.94
  beam.basis=Basis(Quaternion(Vector3.UP,ray))

func serve():
 cup.visible=true
