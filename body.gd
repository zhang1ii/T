extends Node3D
# Grounded first-person rig. Local -Z is forward, +Y is up. Eye and arm aiming are independent.
const PERSON=preload("res://assets/deckhand.glb")
const WEAR=preload("res://seawear.gdshader")
var g
var geometry={}
var paints={}
var jacket
const HEAD_LAYER=8
var head:MeshInstance3D
var neck_yaw=.0
var limbs=[]
var hands=[]
var stride=.0
var gait=.0
var facing=.0
var time=.0
var move_dir=Vector3.FORWARD
var body_y=.889
var wrist=[]
var steering=0.
var lever_reach=0.
var foot_lift=[0.,0.]
var last_berth=-2
var preview=false
var spine
func setup(game):
 g=game
 var pack=PERSON.instantiate()
 for piece in pack.find_children("*","MeshInstance3D",true,false):
  geometry[piece.name]=piece.mesh
 pack.free()
 jacket=piece("Jacket")
 # Keep a complete silhouette without rendering the inside of the face.
 var source=g.site.people.things[1].Head
 head=MeshInstance3D.new()
 head.name="Head"
 head.mesh=source.mesh
 for i in head.mesh.get_surface_count():
  head.set_surface_override_material(i,source.get_active_material(i))
 head.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 head.layers=1<<(HEAD_LAYER-1)
 g.camera.set_cull_mask_value(HEAD_LAYER,false)
 # Godot also culls shadows on layers hidden by this camera.
 var shadow=MeshInstance3D.new()
 shadow.name="HeadShadow"
 shadow.mesh=head.mesh
 shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
 head.add_child(shadow)
 jacket.add_child(head)
 head.position=Vector3(0,.566,-.025)
 for i in 2:
  var leg={}
  for k in ["Thigh","Shin","DeckShoe","Upper","Fore","Loose","Fist"]:
   leg[k]=piece(k)
  if i==0:leg.Watch=piece("Watch")
  limbs.append(leg)
  var glove=piece("PaperHand",g.voyage.kit.root)
  glove.visible=false
  glove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  hands.append(glove)
  wrist.append(Vector3.ZERO)
 tick(.016)
func piece(k,holder=null):
 var prop=MeshInstance3D.new()
 prop.name=k
 prop.mesh=geometry[k]
 prop.lod_bias=2.3
 for i in prop.mesh.get_surface_count():
  var src=prop.mesh.surface_get_material(i)
  var tag=src.resource_name
  var pk=tag+("_front" if k=="PaperHand" else "")
  if not paints.has(pk):
   var mat=ShaderMaterial.new()
   mat.shader=WEAR
   var finish=0
   if tag in ["Thumb","Nail","Skin","Palm","Skinfold"]:finish=1
   elif tag in ["Toe","Oak","Grain","Hide","Gum","Tread"]:finish=2
   elif tag in ["Hem","Steel","Rim"]:finish=3
   elif tag=="Face":finish=4
   mat.set_shader_parameter("finish",finish)
   mat.set_shader_parameter("dye",src.albedo_color)
   mat.set_shader_parameter("near_paper",k=="PaperHand")
   mat.set_shader_parameter("wool",g.tex("cord.png"))
   mat.set_shader_parameter("stains",g.tex("surf.png"))
   paints[pk]=mat
  prop.set_surface_override_material(i,paints[pk])
 if holder==null:add_child(prop)
 else:holder.add_child(prop)
 return prop
func joint(a:Vector3,c:Vector3,pole:Vector3,upper:float,lower:float):
 var ac=c-a
 var d=ac.length()
 var n=ac/maxf(d,.0001)
 var scale_=maxf(1.,d/(upper+lower)*1.015)
 var foot=(d*d+(upper*upper-lower*lower)*scale_*scale_)/(2.*maxf(d,.0001))
 var arc=sqrt(maxf(0.,upper*upper*scale_*scale_-foot*foot))
 return a+n*foot+(pole-n*pole.dot(n)).normalized()*arc
func span(node,a,b,rest,side=1.,axis=Vector3.BACK):
 var y=(a-b).normalized()
 var x=y.cross(axis)
 if x.length_squared()<.005:x=y.cross(Vector3.UP)
 x=x.normalized()
 var z=x.cross(y).normalized()
 node.transform=Transform3D(Basis(x*side,y*(a.distance_to(b)/rest),z),a)
func page_hands():
 var kit=g.voyage.kit
 for i in 2:
  var glove=hands[i]
  glove.visible=kit.lift>.01 and (kit.style!=3 or i==0)
  if not glove.visible:continue
  var s=-1. if i==0 else 1.
  var ratio=kit.dims.x/maxf(kit.dims.y,.001)
  var scale_=[1.,1.76,2.13,2.74][kit.style]
  var height=(-.352 if i==0 else -.28) if kit.style==1 else (-.292 if i==0 else -.257)
  if kit.style==3:height=-.293
  var contact=Vector3(s*.493,height,-.002)
  glove.transform=Transform3D(Basis.from_scale(Vector3(-s,ratio,1.)*scale_),contact)
  if kit.style==2 and kit.flipping>.001:
   glove.position+=kit.page.position*(.46 if s==kit.turn else .72)
# Rotate the eye about the collar when the torso lags or is locked to a seat.
# The neutral eye position stays unchanged for aiming and walking.
func eye_offset(game,dt:float)->Vector3:
 var nav=game.nav
 var stand=not game.sitting and not nav.steering
 var desired=game.yaw if not nav.steering else .0
 if game.sitting:desired=[0.,.201,-.062,-2.785,2.754][game.voyage.pose]
 facing=lerp_angle(facing,desired,1.-exp(-dt*17.)) if stand else desired
 var radius=.13 if nav.steering else .18
 var back=Basis(Vector3.UP,game.yaw).z
 # Lean past the near shoulder only when looking down over it.
 var turn=game.yaw-facing
 var lean=smoothstep(.85,1.5,-game.pitch)*(.13*absf(sin(turn))+.05*(1.-cos(turn)))
 return (Basis(Vector3.UP,facing).z-back)*radius-back*lean

func tick(dt):
 time+=dt
 page_hands()
 var nav=g.nav
 var stand=not g.sitting and not nav.steering
 var on_pier=smoothstep(2.24,3.8,-g.pos.y) if nav.moored>=0 else 0.
 var boat=Basis(Vector3.UP,nav.course)*Basis().slerp(g.bob,1.-on_pier)
 var plank=.072*smoothstep(2.29,2.77,-g.pos.y)*(1.-smoothstep(3.38,3.845,-g.pos.y)) if nav.moored>=0 else 0.
 plank+=nav.dock_height(g.pos)
 var sole=g.raft.to_global(Vector3(g.pos.x,plank,g.pos.y))
 if on_pier>0.:sole=sole.lerp(nav.world(nav.point+g.pos,.414+plank),on_pier)
 if last_berth!=nav.moored:
  last_berth=nav.moored
  foot_lift=[0.,0.]
 var underway=nav.steering and absf(nav.speed)>.092 and not g.voyage.camera_mode
 lever_reach=move_toward(lever_reach,1. if underway else 0.,dt*(3.28 if underway else 2.71))
 if not nav.steering:lever_reach=0.
 global_transform=Transform3D(boat*Basis(Vector3.UP,facing),sole)
 var speed=g.vel.length() if stand else 0.
 gait=move_toward(gait,clampf(speed/2.26,0.,1.),dt*6.8)
 if speed>.038:
  var relative=g.vel.rotated(facing)
  move_dir=Vector3(relative.x,0,relative.y).normalized()
  stride+=speed*dt*TAU/(1.426 if not g.low else 1.12)
 var crouch=clampf((1.57-g.eye)/.605,.0,1.) if stand else 0.
 var hip=.875-.45*crouch-.017*gait*absf(sin(stride))
 if g.sitting:
  # Align the pelvis with the planks, accounting for the sand below the beach seat.
  hip=[.575,.574,.489,.59,.841-plank+.111][g.voyage.pose]
 if nav.steering:hip=.841
 var hip_z=.199+(.093*crouch if stand else .014)
 if nav.steering:hip_z=.176
 var tilt=.043+.257*crouch+(.053 if nav.steering else .0)
 var swivel=cos(stride)*.093*gait
 jacket.transform=Transform3D(Basis.from_euler(Vector3(-tilt,swivel,.016*sin(stride)*gait)),Vector3(.0,hip,hip_z))
 var turn=wrapf(g.yaw-facing-swivel,-PI,PI)
 if absf(turn)>2.95:turn=signf(neck_yaw)*absf(turn)
 neck_yaw=move_toward(neck_yaw,clampf(turn,-1.22,1.22),dt*6.)
 head.rotation=Vector3(-clampf(g.pitch,-.55,.45),PI+neck_yaw,0.)
 for i in 2:
  var s=-1. if i==0 else 1.
  var leg=limbs[i]
  var phase=fposmod(stride+PI*i,TAU)
  var u=phase/PI
  var w=2.*u-1. if u<1. else cos((u-1.)*PI)
  var height=.087*gait*maxf(0.,-sin(phase))
  var sole_p=Vector3(s*(.142+crouch*.042),.0,.105+s*.056)
  if stand:sole_p+=Vector3.UP*height-move_dir*(w*.342*gait)
  if g.sitting:sole_p=Vector3(s*.172,.0,(-.337 if g.voyage.pose==2 else -.244)+s*.032)
  if nav.steering:sole_p=Vector3(s*.211,.0,-.102-s*.061)
  var target_floor=0.
  if nav.moored==0 and g.pos.y< -15.21:
   var p=g.pos+Vector2(sole_p.x,sole_p.z).rotated(-facing)
   target_floor=clampf(nav.dock_height(p)-plank,-.114,.114)
  foot_lift[i]=lerpf(foot_lift[i],target_floor,1.-exp(-dt*29.))
  sole_p.y+=foot_lift[i]
  var foot=leg.DeckShoe
  foot.transform=Transform3D(Basis.from_euler(Vector3(-height*1.65,-s*.139,0.))*Basis.from_scale(Vector3(s,1.,1.)),sole_p)
  var ankle=sole_p+Vector3.UP*.096
  var pelvis=jacket.transform*Vector3(.098*s,-.005,0.)
  var knee=joint(pelvis,ankle,Vector3(.25*s,0.,-1.),.406,.407)
  span(leg.Thigh,pelvis,knee,.406,s)
  span(leg.Shin,knee,ankle,.407,s)
  arm(i,s,leg,crouch,swivel,pelvis,knee)
func arm(i,s,leg,crouch,swivel,pelvis,knee):
 var shoulder=jacket.transform*Vector3(s*.191,.377,-.119 if g.nav.steering else -.03)
 var pole=Vector3(s*.58,-.67,.67)
 var hand=leg.Loose
 var fishing=g.voyage.fishing
 var angling=s>0. and fishing.phase!=0
 var gripping=g.nav.steering or angling
 leg.Loose.visible=not gripping
 leg.Fist.visible=gripping
 var target=Vector3(.307*s,shoulder.y-.54,.079+sin(time*1.5+s)*.012)
 target.z+=swivel*2.013*s
 target.y+=absf(swivel)*.43
 if g.sitting:
  target=pelvis.lerp(knee,.675+s*.022)+Vector3(.009*s,.118,.0)
  pole=Vector3(s*.375,-.91,.54)
 elif crouch>.0:target+=Vector3(s*.042,.135,-.25)*crouch
 var reading=g.voyage.kit.lift>.129
 if angling:
  hand=leg.Fist
  var grip=to_local(g.camera.to_global(fishing.rig.grip))
  hand.transform=Transform3D(Basis.from_euler(Vector3(-.2,.0,-.12)),grip)
  target=grip+Vector3(.018,-.015,.087)
 elif gripping:
  hand=leg.Fist
  var wheel=global_transform.affine_inverse()*g.site.wheel.global_transform
  var reach=.415*s
  var rotation=Basis(Vector3.BACK,reach)
  hand.transform=wheel*Transform3D(rotation*Basis.from_scale(Vector3(s,1.,1.)),rotation*Vector3(.207*s,0.,.0))
  if s>0. and lever_reach>.001:
   var t=smoothstep(.0,1.,lever_reach)
   var knob=to_local(g.site.throttle.to_global(Vector3(0.,.102,-.025)))
   var dest=Transform3D(Basis.from_euler(Vector3(-.278,.036,.152)),knob)
   hand.transform=hand.transform.interpolate_with(dest,t)
   hand.position+=Vector3(.048,.107,.099)*sin(PI*t)
   shoulder.z-=.066*t
   shoulder.y+=.015*t
  target=hand.transform*Vector3(.018,-.015,.087)
  pole=Vector3(s*.512,-1.,.254)
 else:
  var rest=Basis.from_euler(Vector3(.093,.233*s,.094*s))
  if g.sitting:
   var along=(knee-pelvis+Vector3(-.052*s,-.013,.0)).normalized()
   var outward=Vector3(.184*s,1.,0.)
   var sideways=along.cross(outward).normalized()*s
   rest=Basis(sideways.cross(along),-along,sideways)
  elif crouch>.001:
   rest=rest.slerp(Basis.from_euler(Vector3(.915,.181*s,.033*s))*Basis(Vector3.UP,.684*s),smoothstep(.0,1.,crouch))
  hand.transform=Transform3D(rest*Basis.from_scale(Vector3(s,1.,1.)),target)
 wrist[i]=target
 var elbow=joint(shoulder,target,pole,.292,.271)
 span(leg.Upper,shoulder,elbow,.288,s)
 span(leg.Fore,elbow,target,.268,s,Vector3.DOWN if g.sitting else Vector3.BACK)
 if i==0:leg.Watch.transform=leg.Fore.transform
 if reading or fishing.phase==fishing.SHOW or (fishing.phase==fishing.LIFT and fishing.age>fishing.LIFT_TIME*.69):
  hand.visible=false
  leg.Fore.visible=false
  leg.Upper.visible=false
  if i==0:leg.Watch.visible=false
 else:
  leg.Fore.visible=true
  leg.Upper.visible=true
  if i==0:leg.Watch.visible=true

