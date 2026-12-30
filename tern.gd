extends Node3D

const MODEL=preload("res://assets/tern.glb")
const SLIP=preload("res://pilot.gd").TERN_SLIP
const STERN=Vector3(1.036,1.04,-2.38)
var hull=MODEL.instantiate()
var pennant:ShaderMaterial
var spot=SpotLight3D.new()
var cable=MeshInstance3D.new()
var lens=StandardMaterial3D.new()
var berth:Vector2
var wide_view=false
var helm=Node3D.new()
var lever=Node3D.new()
var gauges=[]
var frame=Transform3D.IDENTITY

func setup(site):
 berth=site.nav.BERTH[0]+SLIP
 position=site.nav.world(berth)
 add_child(hull)
 dress_hull(site.g)
 hull.add_child(helm)
 helm.position=Vector3(0,1.695,.481)
 for piece in ["Wheel","Spokes"]:
  hull.get_node(piece).reparent(helm)
 hull.add_child(lever)
 lever.position=Vector3(.48,1.741,.86)
 for piece in ["Throttle","Knob"]:
  hull.get_node(piece).reparent(lever)
 for x in [.378,-.275,-.423]:
  var dial=site.letters(hull,Vector3(x,1.816,.774),"",.029,Color("fff1ca"),0)
  dial.rotation.y=PI
  gauges.append(dial)
 update_instruments(0.,0.)
 for side in [-1,1]:
  var plate=site.stencil(hull,Vector3(1.022*side,2.411,.129),"T E R N   •   07",.165,Color("ffe5a6"))
  plate.rotation.y=PI*.5*side
 var cabin=OmniLight3D.new()
 cabin.position=Vector3(0,2.19,.08)
 cabin.light_color=Color("ffbf78")
 cabin.light_energy=1.34
 cabin.omni_range=1.38
 cabin.distance_fade_enabled=true
 cabin.distance_fade_begin=18.
 cabin.distance_fade_length=6.
 hull.add_child(cabin)
 site.lamp_points.append(cabin)
 hull.get_node("CabinLight").material_override=site.mats.Bulb
 lens.albedo_color=Color("ffe3a0")
 lens.emission=Color("ffca74")
 lens.emission_energy_multiplier=5.
 hull.get_node("Lens").material_override=lens
 hull.add_child(spot)
 spot.position=Vector3(0,2.822,1.18)
 spot.rotation=Vector3(-.48,PI,0)
 spot.spot_angle=27.
 spot.spot_range=14.
 spot.light_color=Color("ffdb98")
 spot.light_energy=5.
 spot.visible=false
 var line=CylinderMesh.new()
 line.top_radius=.022
 line.bottom_radius=.022
 line.height=1.
 line.radial_segments=8
 cable.mesh=line
 var hemp=StandardMaterial3D.new()
 hemp.albedo_color=Color("b58751")
 cable.material_override=hemp
 add_child(cable)

func toggle():
 spot.visible=not spot.visible
 lens.emission_enabled=spot.visible

func float_at(g):
 position=g.nav.world(berth)
 hull.rotation.y=0.
 if not cable.visible:update_instruments(0.,0.)
 cable.visible=true
 helm.rotation.z=0.
 visible=g.nav.point.distance_squared_to(berth)<140.*140.
 if not visible:return
 var front=g.surface_y(berth+Vector2(0,2.4))
 var aft=g.surface_y(berth-Vector2(0,2.4))
 var across=g.surface_y(berth+Vector2.RIGHT)-g.surface_y(berth-Vector2.RIGHT)
 hull.position.y=(front+aft)*.5
 hull.rotation=Vector3(atan2(aft-front,4.8),0,atan2(across,2.))*.72
 # Stern line to the red-banded post at the inland end of the gangway.
 var a=hull.transform*STERN
 var b=Vector3(-1.613-SLIP.x,.414+.5,-6.728-SLIP.y)
 cable.position=(a+b)*.5
 cable.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b))).scaled_local(Vector3(1,a.distance_to(b),1))

# The GLB uses solid swatches. Project textures in the mesh's own coordinates
# so they follow the boat without requiring UV islands on every Sculta part.
func dress_hull(game):
 var finishes={}
 var glass=ShaderMaterial.new()
 glass.shader=preload("res://tern_glass.gdshader")
 glass.set_shader_parameter("salt",game.tex("surf.png"))
 var swatches={
  "Ivory":"e1cc9e","Petrol":"12616a","Vermilion":"b84028",
  "Navy":"252c30","Bronze":"ce9345","Teak":"94502b","SeaGlass":"204557"
 }
 var textures={"grain":"timber_albedo.jpg","oxide":"oxide_albedo.jpg","fleck":"surf.png"}
 for part in hull.find_children("*","MeshInstance3D",true,false):
  if part.name=="Lens":continue
  if part.name in ["Windshield","SideWindows","RearWindows","DoorPane"]:
   part.material_override=glass
   continue
  var color=part.mesh.surface_get_material(0).resource_name
  var finish=0
  match color:
   "Teak":finish=2
   "SeaGlass":finish=3
   "Bronze":finish=4
   "Navy":finish=5
  match part.name:
   "Deck","Slats":finish=1
   "Hull","Keel","Stripe":finish=6
   "House":finish=7
   "Roof","Ribs":finish=8
   "Awning","Stripes","Valance","Tabs":finish=9
   "Pennant":finish=12
   "Warp":finish=10
   "Rope":finish=11
  var sheer=part.name in ["Bulwark","Rail","Stays","MidRail","TopRail","Footings","Chocks","Pins","Stem"]
  var key=color+str(finish)+str(sheer)
  if not finishes.has(key):
   var paint=ShaderMaterial.new()
   match finish:
    1,2:
     var pair=game.wood_map("timber")
     if pair:
      paint.shader=preload("res://tern_timber_pair.gdshader")
      paint.set_shader_parameter("wood_arm",pair)
     else:
      paint.shader=preload("res://tern_timber.gdshader")
      paint.set_shader_parameter("wood_arm",game.tex("timber_arm.jpg"))
      paint.set_shader_parameter("wood_n",game.tex("timber_normal.jpg"))
    3,4,5,10,11:paint.shader=preload("res://tern_hardware.gdshader")
    9,12:paint.shader=preload("res://tern_canvas.gdshader")
    _:paint.shader=preload("res://tern.gdshader")
   paint.set_shader_parameter("pigment",Color(swatches[color]))
   paint.set_shader_parameter("finish",finish)
   for map in textures:paint.set_shader_parameter(map,game.tex(textures[map]))
   paint.set_shader_parameter("sheer",sheer)
   finishes[key]=paint
  part.material_override=finishes[key]
  if part.name=="Pennant":pennant=finishes[key]

# Navigation looks down -Z. The Sculta model faces +Z.
func sail(g,plane:Transform3D):
 visible=true
 cable.visible=false
 frame=plane
 frame.origin.y-=.414
 position=frame.origin
 hull.transform=Transform3D(frame.basis*Basis(Vector3.UP,PI),Vector3.ZERO)
 helm.rotation.z=g.nav.turn*.68
 update_instruments(g.nav.speed,g.nav.course,g.motion.velocity.length())

func update_instruments(speed,course,actual:=0.):
 var power=clampf(speed/(preload("res://pilot.gd").TERN_BOOST if speed>=0. else 3.65),-1.,1.)
 lever.rotation.x=power*.72
 var values=[
  "KT\n%.1f"%(actual*1.94384),
  "HDG\n%03d"%posmod(roundi(-rad_to_deg(course)),360),
  "PWR\n%d%%"%roundi(absf(power)*100)
 ]
 for i in 3:
  if gauges[i].text!=values[i]:gauges[i].text=values[i]

func on_deck(p:Vector2):
 # The locker is on the starboard side when facing the bow.
 return p.y>=1.02 and p.y<=1.81 and absf(p.x)<.75 and (p.x<.22 or p.y>1.77)

func view(g,dt):
 var fov=75.
 if g.nav.steering:
  fov=g.boat_camera.chase(g,frame.origin,wide_view,dt)
 else:
  var eye=frame*Vector3(g.pos.x,1.945 if not g.low else 1.61,g.pos.y)
  g.boat_camera.deck(g,eye,.09 if g.voyage.camera_mode else .29,dt)
 if g.voyage.camera_mode:fov=g.voyage.lens
 elif g.zoom:fov=32.
 g.camera.fov=lerpf(g.camera.fov,fov,1.-exp(-dt*12.))
