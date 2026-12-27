extends Node3D
const PEOPLE=preload("res://assets/residents.glb")
const CLOTH=preload("res://wardrobe.gdshader")
var art
var g
var things=[]
var colours={}
var last_status=-1
var lamp
func assemble(site):
 art=site
 g=site.g
 var pack=PEOPLE.instantiate()
 add_child(pack)
 for m in pack.find_children("*","MeshInstance3D",true,false):
  for i in m.mesh.get_surface_count():
   var src=m.mesh.surface_get_material(i)
   var k=src.resource_name
   if not colours.has(k):colours[k]=make_material(k,src.albedo_color)
   m.set_surface_override_material(i,colours[k])
  m.lod_bias=2.3
 for k in ["Sina","Manu"]:
  var data={"inside":false,"greeting":-10.,"angle":0.,"pitch":.0,"chat":.0,"turn":.0}
  for piece in ["Root","Head","Torso","UpperL","UpperR","ForeL","ForeR"]:
   data[piece]=pack.find_child(k+piece,true,false)
  things.append(data)
 # The cook works beneath the canopy, where the sea bounces soft fill onto her face.
 lamp=OmniLight3D.new()
 lamp.position=Vector3(-2.123,1.71,-10.366)
 lamp.omni_range=2.367
 lamp.omni_attenuation=1.36
 lamp.light_color=Color("ffdbb0")
 lamp.light_energy=.359
 art.piers[0].add_child(lamp)
 arrange()
func make_material(k,color):
 var m=ShaderMaterial.new()
 m.shader=CLOTH
 var kind=0
 if k in ["ChefSkin","MarinerSkin"]:kind=1
 if k in ["Grizzle","Ash","Salt","Strand","Chestnut"]:kind=2
 if k in ["WhiteEye","Spark","Iris","Pupil"]:kind=3
 if k in ["Brass","Zinc","Metal","Copper"]:kind=4
 if k in ["Oilskin","Suntrim","Leather"]:kind=5
 m.set_shader_parameter("old",k=="MarinerSkin")
 m.set_shader_parameter("kind",kind)
 m.set_shader_parameter("pigment",color)
 m.set_shader_parameter("weave",g.tex("cord.png"))
 m.set_shader_parameter("fleck",g.tex("surf.png"))
 return m

func arrange():
 var status=0 if g.diary.chapter<3 else (1 if art.running_tug else 2)
 if g.diary.actor_notes in [2,3]:
  status=3 if not art.running_tug else 4
 elif art.running_tug and art.start_tug.distance_to(art.pier_cove)<1.:status=4
 if last_status==status:return
 last_status=status
 var cook=things[0].Root
 var host=things[1].Root
 cook.visible=status!=4
 host.visible=status not in [1,4]
 cook.position=art.piers[0].position+Vector3(-2.235,.008,-11.288)
 cook.rotation.y=0.
 if status==0:
  host.position=art.piers[1].position+Vector3(-1.445,.012,-5.721)
  host.rotation.y=.333
 elif status==2:
  host.position=art.piers[0].position+Vector3(3.393,.008,-9.391)
  host.rotation.y=-.396
 elif status==3:
  var aim=art.piers[2].position
  cook.position=aim+Vector3(.992,.009,-8.416)
  host.position=aim+Vector3(1.639,.006,-8.416)
  cook.rotation.y=-.104
  host.rotation.y=-.452
 for actor in things:
  actor.angle=0.
  actor.pitch=0.
  actor.inside=false
func in_portrait(camera):
 if last_status!=3 or g.nav.moored!=2 or g.pos.y< -7.6:return false
 for actor in things:
  var h=actor.Head.global_position+Vector3.UP*.075
  if not camera.in_frame(h,.042) or not camera.in_frame(h-Vector3.UP*.33,.018):return false
 return true
func tick(dt):
 arrange()
 var t=g.clock
 for idx in 2:
  var actor=things[idx]
  var model=actor.Root
  if not model.visible:continue
  var head=actor.Head
  var v=g.camera.global_position-head.global_position
  var dist=v.length()
  if dist>43.:continue
  var male=idx==1
  var talking=g.voyage.in_talk and g.voyage.speaker==("马努" if male else "西娜")
  var phase=t+idx*1.6
  var target=wrapf(atan2(v.x,v.z)-model.rotation.y,-PI,PI)
  var watch=dist<(5.5 if actor.inside else 4.49) and absf(target)<2.21
  if watch and not actor.inside:actor.greeting=t
  actor.inside=watch
  var since=t-actor.greeting
  var greet=smoothstep(.03,.46,since)*(1.-smoothstep(1.04,1.75,since))
  if last_status==3 and g.voyage.camera_mode and not male:greet=.734+.178*cos(t*3.)
  var pitch=clampf(-asin(v.normalized().y),-.246,.357)
  var look_at=clampf(target,-1.056,1.056) if watch else .223*sin(t*.718+idx)
  var lean=pitch if watch else (.06 if male else .235+.104*sin(.97*t))
  var k=1.-exp(-dt*5.27)
  actor.turn=lerpf(actor.turn,clampf(look_at*.247,-.197,.197),k)
  actor.pitch=lerpf(actor.pitch,lean,k)
  actor.angle=lerpf(actor.angle,look_at*.74,k)
  actor.chat=move_toward(actor.chat,1. if talking else 0.,dt*6.2)
  actor.Torso.rotation=Vector3(.0076*sin(2.7*phase),actor.turn,.019*sin(1.16*phase))
  actor.Torso.position.y=(.913 if male else .876)+.0036*sin(2.9*phase)
  var nod=.016*sin(2.62*phase)+greet*.059*sin(6.7*since)+.024*actor.chat*sin(t*4.8)
  head.rotation=Vector3(actor.pitch+nod,actor.angle,.024*sin(1.69*phase)+.023*actor.chat)
  var blink=pow(maxf(.0,cos(phase*1.441+sin(phase*.371)*.2)),245.)
  var jaw=actor.chat*smoothstep(-.678,.14,sin(t*4.1))*absf(sin(t*10.4)+.41*sin(t*17.6))
  head.set_instance_shader_parameter("chat",jaw)
  head.set_instance_shader_parameter("blink",blink)
  # Elbow and shoulder have different arcs. Keep the lower hand at the till.
  var work=.5+.5*sin(2.4*phase)
  var gesture=actor.chat*(.4+.41*cos(phase*2.35))
  actor.UpperR.rotation.x=-.114*greet-.08*gesture
  actor.UpperR.rotation.z=-.55*greet-.17*gesture
  actor.ForeR.rotation.x=-(.137*gesture+(1.95 if male else .882)*greet)
  actor.ForeR.rotation.y=(-.34*greet if not male else .067)
  actor.ForeR.rotation.z=-.061-.243*greet*sin(8.7*since)
  actor.UpperL.rotation.x=.043*sin(phase*1.171)
  actor.ForeL.rotation.x=-.185*work-.14*gesture if male else -.06*work
  actor.ForeL.rotation.y=.1*sin(phase*1.537)

