extends Node3D
# Camera-space grip drives both the rod and the deckhand's right arm.
const Fish=preload("res://fish_model.gd")
const SPLASH=preload("res://assets/breach.wav")
const SEGMENTS=12
var fishing
var g
var tackle=Node3D.new()
var shaft=[]
var guides=[]
var line=MeshInstance3D.new()
var spool=Node3D.new()
var handle
var bobber=Node3D.new()
var float_water=preload("res://ocean_swell.gd").State.new()
var target=Node3D.new()
var model=Fish.new()
var hands=[]
var sleeves=[]
var grip=Vector3(.226,-.223,-.433)
var tip=Vector3.ZERO
var takeoff=Vector3.ZERO
var lift_start=Transform3D.IDENTITY
var spray=MultiMesh.new()
var drops=[]
var wet=AudioStreamPlayer.new()
var ratchet=AudioStreamPlayer.new()
var clicks=.0
var bend=.0
var crank=.0
var rng=RandomNumberGenerator.new()

func paint(hex,gloss=.52,metal=.0):
 var mat=StandardMaterial3D.new()
 mat.albedo_color=Color(hex)
 mat.roughness=gloss
 mat.metallic=metal
 return mat

func piece(parent,mesh,finish):
 var node=MeshInstance3D.new()
 node.mesh=mesh
 node.material_override=finish
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func tube(parent,r,h,finish,top=-1.):
 var mesh=CylinderMesh.new()
 mesh.radial_segments=16
 mesh.rings=1
 mesh.top_radius=r if top<0. else top
 mesh.bottom_radius=r
 mesh.height=h
 return piece(parent,mesh,finish)

func hoop(parent,radius,thickness,finish):
 var torus=TorusMesh.new()
 torus.inner_radius=radius-thickness
 torus.outer_radius=radius+thickness
 torus.rings=24
 torus.ring_segments=6
 return piece(parent,torus,finish)

func setup(host):
 fishing=host
 g=fishing.v.g
 add_child(tackle)
 add_child(bobber)
 add_child(target)
 add_child(model)
 add_child(wet)
 wet.stream=SPLASH
 add_child(ratchet)
 ratchet.stream=make_click()
 var graphite=paint("21434a",.24,.27)
 var brass=paint("e4aa59",.29,.54)
 var enamel=paint("e85931",.23)
 var ivory=paint("fff4ca",.31)
 var cork=paint("b17d47",.78)
 for i in SEGMENTS:
  var radius=.015-.00094*i
  shaft.append(tube(tackle,radius,1.,graphite if i>0 else cork,radius-.00094))
  if i in [2,5,8,11]:guides.append(hoop(tackle,.018-.0007*i,.0024,brass))
 handle=tube(tackle,.022,1.,cork,.019)
 tackle.add_child(spool)
 tube(spool,.048,.067,graphite).rotation.z=PI*.5
 tube(spool,.04,.084,ivory).rotation.z=PI*.5
 for s in [-1.,1.]:
  var cheek=tube(spool,.055,.008,brass)
  cheek.rotation.z=PI*.5
  cheek.position.x=.044*s
 tube(spool,.006,.084,graphite).position=Vector3(-.056,.029,0.)
 var knob=tube(spool,.01,.038,cork)
 knob.position=Vector3(-.073,.069,0.)
 knob.rotation.z=PI*.5
 line.mesh=ImmediateMesh.new()
 var mono=paint("f8efcd",.22)
 mono.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mono.cull_mode=BaseMaterial3D.CULL_DISABLED
 mono.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mono.albedo_color.a=.78
 line.material_override=mono
 line.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 tackle.add_child(line)
 var float_body=SphereMesh.new()
 float_body.radius=.066
 float_body.height=.183
 float_body.radial_segments=20
 float_body.rings=10
 piece(bobber,float_body,ivory)
 tube(bobber,.066,.05,enamel,.054).position.y=.031
 tube(bobber,.009,.31,graphite).position.y=.054
 tube(bobber,.016,.091,enamel).position.y=.159
 tube(bobber,.0165,.022,ivory).position.y=.153
 hoop(target,.34,.017,ivory)
 hoop(target,.073,.023,enamel)
 var mist=MultiMeshInstance3D.new()
 spray.transform_format=MultiMesh.TRANSFORM_3D
 spray.use_colors=true
 var drop=SphereMesh.new()
 drop.radius=.5
 drop.height=1.25
 drop.radial_segments=5
 drop.rings=3
 spray.mesh=drop
 spray.instance_count=64
 spray.visible_instance_count=0
 var salt=paint("d5f1ea",.19)
 salt.vertex_color_use_as_albedo=true
 mist.material_override=salt
 mist.multimesh=spray
 mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mist)
 hide_all()

func make_click():
 # One damped pawl tick. The reel speed controls the cadence.
 var sample=AudioStreamWAV.new()
 sample.format=AudioStreamWAV.FORMAT_16_BITS
 sample.mix_rate=22050
 var data=PackedByteArray()
 data.resize(1536)
 for i in 768:
  var t=i/22050.
  var tick=(sin(t*9920.)+.46*sin(t*13500.)+.58*rng.randf_range(-1.,1.))*exp(-t*173.)
  data.encode_s16(i*2,roundi(13900.*tick))
 sample.data=data
 return sample

func hush():
 wet.stop()
 ratchet.stop()

func hide_all():
 visible=false
 for hand in hands+sleeves:hand.visible=false
 drops.clear()
 spray.visible_instance_count=0
 g.sea_mat.set_shader_parameter("line_fish",Vector4.ZERO)
 g.sea_mat.set_shader_parameter("line_ring",Vector4.ZERO)
 bend=.0
 crank=.0
 clicks=.0
 hush()

func splash(point:Vector2,amount:float):
 var center=fishing.water(point)
 g.sea_mat.set_shader_parameter("line_ring",Vector4(point.x,point.y,g.clock,amount))
 for i in mini(64-drops.size(),int(8.+amount*24.)):
  var a=rng.randf_range(.0,TAU)
  var radial=Vector3(sin(a),0.,cos(a))
  var velocity=(radial*rng.randf_range(.24,1.34)+Vector3.UP*rng.randf_range(.68,2.85))*sqrt(amount)
  drops.append([center+radial*.053,velocity,rng.randf_range(.013,.049)*sqrt(amount),.0])
 if not g.quiet and not g.muted:
  wet.pitch_scale=clampf(2.7-amount,1.16,2.56)
  wet.volume_db=-23.+8.*amount
  wet.play()

func update_spray(dt):
 var count=0
 for j in range(drops.size()-1,-1,-1):
  var d=drops[j]
  d[3]+=dt
  var t=d[3]
  var at=d[0]+d[1]*t-Vector3.UP*4.905*t*t
  if at.y<d[0].y-.12 or t>.82:
   drops.remove_at(j)
   continue
  var r=d[2]*maxf(.1,1.-t)
  spray.set_instance_transform(count,Transform3D(Basis.from_scale(Vector3(r,r*1.4,r)),at))
  spray.set_instance_color(count,Color.WHITE)
  count+=1
 spray.visible_instance_count=count

func span(node,a,b):
 var axis=a.direction_to(b)
 var side=axis.cross(Vector3.BACK)
 if side.length_squared()<.001:side=axis.cross(Vector3.RIGHT)
 side=side.normalized()
 node.transform=Transform3D(Basis(side,b-a,side.cross(axis)),(a+b)*.5)

func draw_line(endpoint:Vector3,slack:float):
 var mesh=line.mesh
 mesh.clear_surfaces()
 var eye=g.camera.global_position
 var chord=endpoint-tip
 if chord.length_squared()<.0001:return
 var sag=minf(.59,chord.length()*.046)*slack
 mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
 for i in 19:
  var t=i/18.
  var belly=Vector3(.03*sin(g.clock*1.3),-sag,.0)
  var p=tip+chord*t+belly*4.*t*(1.-t)
  var across=(p-eye).cross(chord+belly*4.*(1.-2.*t)).normalized()
  var width=maxf(.0011,.00082*p.distance_to(eye))
  mesh.surface_add_vertex(p-across*width)
  mesh.surface_add_vertex(p+across*width)
 mesh.surface_end()

func draw_rod(dt:float,lift:float):
 var f=fishing
 var cam=g.camera
 var hauling=f.phase==f.FIGHT
 var pulling=hauling and f.held and f.fight.slip<=0.
 var charge=f.charge if f.phase==f.AIM else .0
 var cast_back=(1.-smoothstep(.0,.235,f.age))*f.charge if f.phase==f.FLIGHT else charge
 var cast_down=sin(PI*smoothstep(.0,.47,f.age)) if f.phase==f.FLIGHT else .0
 var hook=1.-smoothstep(.0,.43,f.age) if hauling else .0
 var kick=(.46+.54*sin(f.age*13.)) if f.phase==f.BITE else .0
 var goal=f.fight.tension if hauling else kick*.4+lift*.65
 bend=lerpf(bend,goal,1.-exp(-dt*12.))
 var rod_length=.19*f.rod_type
 var raised=cast_back*.7+hook*.57+lift*.73
 var strain=sin(g.clock*22.)*.029*bend
 grip=Vector3(.21+.049*lift,-.218+raised*.106-.035*cast_down+strain*.35,-.439+.052*raised)
 var hand=cam.to_global(grip)
 var end=cam.to_global(Vector3(.43+.085*cast_back-.09*bend,.32+raised-.38*bend-.34*cast_down+strain,-2.17+.29*raised-rod_length))
 var middle=hand.lerp(end,.54)+cam.global_basis.y*(.048+.48*bend+.19*cast_down)
 var axis=hand.direction_to(middle)
 span(handle,hand-axis*.235,hand+axis*.151)
 spool.position=hand+axis*.126-cam.global_basis.y*.049
 if hauling and (pulling or f.fight.surging):
  crank+=dt*(10. if pulling else -14.)
  clicks-=dt
  if clicks<=0. and not g.quiet and not g.muted:
   clicks=.118 if pulling else .071
   ratchet.volume_db=-18. if pulling else -12.
   ratchet.pitch_scale=1. if pulling else 1.49
   ratchet.play()
 spool.basis=cam.global_basis*Basis(Vector3.RIGHT,crank)
 var last=hand
 var guide=0
 for i in SEGMENTS:
  var t=(i+1.)/SEGMENTS
  var pt=hand.bezier_interpolate(hand.lerp(middle,2./3.),end.lerp(middle,2./3.),end,t)
  span(shaft[i],last,pt)
  if i in [2,5,8,11]:
   var eye=guides[guide]
   eye.basis=shaft[i].basis.orthonormalized()
   eye.position=pt-cam.global_basis.y*.016
   guide+=1
  last=pt
 tip=guides[-1].position

func display_hands(lift:float,relative:Transform3D,length:float):
 if lift<=.61:
  for hand in hands+sleeves:hand.visible=false
  return
 if hands.is_empty():
  # Give the existing paper gloves normal depth testing behind the fish.
  for j in 2:
   var hand=g.body.piece("PaperHand",self)
   hands.append(hand)
   var cuff
   for k in hand.mesh.get_surface_count():
    var textile=hand.get_active_material(k).duplicate()
    textile.set_shader_parameter("near_paper",false)
    hand.set_surface_override_material(k,textile)
    if hand.mesh.surface_get_material(k).resource_name=="Cuff":cuff=textile
   sleeves.append(tube(self,.059,1.,cuff,.041))
 var rise=smoothstep(.61,1.,lift)
 var belly=-model.specimen.mesh.get_aabb().position.y*length
 for i in 2:
  var s=1. if i==0 else -1.
  var hand=hands[i]
  hand.visible=i==0 or length>.34
  var grip_x=-.067*length if length<=.34 else -s*minf(.221,length*.218)
  var where=Vector3(grip_x,-belly*.72-.013-.39*(1.-rise),-.006)
  var pose=Basis.from_euler(Vector3(-.19,.11*s,-s*.12))*Basis.from_scale(Vector3(s,1.,1.))
  hand.transform=g.camera.global_transform*relative*Transform3D(pose,where)
  sleeves[i].visible=hand.visible
  var cuff=hand.to_global(Vector3(-.083,-.199,.023))
  span(sleeves[i],g.camera.to_global(Vector3(-s*.34,-.55,-.15)),cuff)

func framing(length:float,pose:Basis,sway:float):
 # Account for the album's central 16:9 crop, including in narrow windows.
 var cam=g.camera
 var viewport=cam.get_viewport().get_visible_rect().size
 var crop=Vector2(minf(viewport.x,viewport.y*16./9.),minf(viewport.y,viewport.x*9./16.))
 var limits=crop/viewport.y*tan(deg_to_rad(cam.fov)*.5)*Vector2(.86,.73)
 var distance=maxf(.315,.212+.49*length)
 var box=model.specimen.mesh.get_aabb()
 for j in 8:
  var corner=pose*(box.get_endpoint(j)*length)
  var depth=maxf(absf(corner.x)/limits.x,absf(corner.y+sway)/limits.y)
  distance=maxf(distance,corner.z+depth+.016)
 return distance

func lift_fish(progress:float,length:float):
 var f=fishing
 var cam=g.camera
 var sway=.017*sin(g.clock*2.7)
 var pose=Basis.from_euler(Vector3(.038,.14*sin(g.clock*.97)+f.turn_view,-.056+sway))
 var distance=framing(length,pose,.017+sway*.31)
 var relative=Transform3D(pose,Vector3(.0,.017+sway*.31,-distance))
 var final=cam.global_transform*relative
 var t=smoothstep(.0,1.,progress)
 var start=lift_start.orthonormalized()
 var tr=start.interpolate_with(final,t)
 tr.origin+=Vector3.UP*(sin(t*PI)*1.23)
 tr.basis=tr.basis*Basis(Vector3.BACK,-.7*sin(t*PI))
 model.transform=tr.scaled_local(Vector3.ONE*length)
 display_hands(progress,relative,length)

func tick(dt):
 var f=fishing
 update_spray(dt)
 var lift=1. if f.phase==f.SHOW else (clampf(f.age/f.LIFT_TIME,.0,1.) if f.phase==f.LIFT else .0)
 tackle.visible=lift<.72
 bobber.visible=lift<.26
 target.visible=f.phase==f.AIM
 model.visible=f.phase in [f.WAITING,f.BITE,f.FIGHT,f.LIFT,f.SHOW]
 if tackle.visible:draw_rod(dt,lift)
 g.ocean.sample(f.point,g.clock,float_water)
 var water=g.nav.world(f.point,float_water.height)
 var aim=water+Vector3.UP*.043
 var slack=1.
 var dip=.0
 if f.phase==f.AIM:
  target.position=aim
  target.scale=Vector3.ONE*(1.+.071*sin(g.clock*5.))
  aim=tip-Vector3.UP*.55+g.camera.global_basis.x*(.04*sin(3.2*g.clock))
 elif f.phase==f.FLIGHT:
  var t=clampf(f.age/f.flight_time,.0,1.)
  aim=takeoff.lerp(aim,t)+Vector3.UP*(4.*t*(1.-t)*(.91+1.53*f.charge))
  slack=.31
 elif f.phase==f.WAITING:
  dip=f.nibble()*.061
 elif f.phase==f.BITE:
  dip=.177+.042*sin(f.age*15.)
  slack=.27
 elif f.phase==f.FIGHT:
  dip=.11+.056*sin(f.age*11.)
  slack=1.-f.fight.tension
 bobber.position=aim-Vector3.UP*dip
 var normal=Vector3.UP.lerp(float_water.normal,.7).normalized() if f.phase>=f.WAITING else Vector3.UP
 bobber.basis=Basis(Quaternion(Vector3.UP,normal))*Basis(Vector3.BACK,dip*1.8)
 var endpoint=bobber.to_global(Vector3.UP*.175)
 if model.visible:
  var length=f.sample.mm*.001
  var moving=f.phase==f.FIGHT and f.fight.surging
  if f.phase in [f.LIFT,f.SHOW]:
   lift_fish(lift,length)
   endpoint=model.to_global(Vector3(-.494,.0,.0))
   bobber.position=endpoint.lerp(tip,.095)
   slack=.16
   g.sea_mat.set_shader_parameter("line_fish",Vector4.ZERO)
  else:
   var pos=f.fish_position()
   var direction=f.fish_heading()
   var heading=atan2(direction.y,-direction.x)
   var h=-.092-.19*length
   if moving:
    var leap=1.72 if f.species==2 else (.71 if f.species in [7,8,10] else 1.)
    h+=f.breach()*(.164+.32*length)*leap
   model.transform=Transform3D(Basis(Vector3.UP,heading)*Basis(Vector3.BACK,-.11*sin(f.age*11.)),f.water(pos)+Vector3.UP*h)
   model.scale=Vector3.ONE*length
   g.sea_mat.set_shader_parameter("line_fish",Vector4(pos.x,pos.y,heading,maxf(.32,length)))
   if f.phase==f.FIGHT:
    endpoint=model.to_global(Vector3(-.494,.0,.0))
    bobber.position=endpoint.lerp(tip,.067)
  var slow=lift>.48
  var clip="Breath" if slow else ("Thrash" if moving or f.phase in [f.BITE,f.LIFT] else "Glide")
  model.animate(clip,dt,clampf(1.28-length*.6,.63,1.2))
 if tackle.visible:draw_line(endpoint,slack)
