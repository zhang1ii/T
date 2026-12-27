extends Node3D
# Wind-riding terns use two wing joints. Phase shifts make the primaries trail the shoulder.
var flock=[]
var pearl:StandardMaterial3D
var dark:StandardMaterial3D
var beak:StandardMaterial3D
var sound:=AudioStreamPlayer3D.new()
var gap=11.
func coat(c:Color):
 var m=StandardMaterial3D.new()
 m.albedo_color=c
 m.roughness=.86
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m

func _ready():
 pearl=coat(Color("c3cbca"))
 dark=coat(Color("22282b"))
 beak=coat(Color("ba6e31"))
 for i in range(6):create_gull(i)
 sound.stream=preload("res://assets/gull.wav")
 sound.max_distance=126
 sound.unit_size=18.
 sound.volume_db=-18.
 sound.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
 add_child(sound)

func create_gull(index):
 var gull=Node3D.new()
 add_child(gull)
 var arms=[]
 var tips=[]
 for side in [-1,1]:
  var arm=Node3D.new()
  gull.add_child(arm)
  var tip=Node3D.new()
  arm.add_child(tip)
  tip.position=Vector3(side*.438,.082,-.042)
  arms.append(arm)
  tips.append(tip)
  airfoil(arm,side,[[0.,0.,-.108,.214],[.198,.054,-.112,.162],[.438,.082,-.127,.059]],pearl)
  airfoil(tip,side,[[0.,0.,-.085,.101],[.15,-.027,-.035,.13],[.241,-.056,.034,.155]],pearl)
  airfoil(tip,side,[[.241,-.056,.034,.155],[.323,-.078,.119,.201],[.409,-.11,.232,.235]],dark)
  airfoil(gull,side,[[0.,.04,.101,.371],[.113,.036,.259,.414]],pearl)
 body(gull,Vector3.ZERO,Vector3(.171,.157,.563),pearl)
 body(gull,Vector3(0,.044,-.231),Vector3(.131,.126,.159),pearl)
 body(gull,Vector3(0,.075,-.222),Vector3(.136,.089,.151),dark)
 body(gull,Vector3(0,.034,-.335),Vector3(.041,.032,.171),beak)
 flock.append([gull,arms,tips,index])

func body(p,center,dims,material):
 var m=MeshInstance3D.new()
 var mesh=SphereMesh.new()
 mesh.radial_segments=9
 mesh.rings=5
 m.mesh=mesh
 m.scale=dims
 m.material_override=material
 m.position=center
 p.add_child(m)

func airfoil(parent,side,rings,material):
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var vv=[]
 for item in rings:
  vv.append(Vector3(side*item[0],item[1],item[2]))
  vv.append(Vector3(side*item[0],item[1],item[3]))
  vv.append(Vector3(side*item[0],item[1]-.031,.44*item[2]+.56*item[3]))
 for i in range(1,rings.size()):
  for j in 3:
   var a=(i-1)*3+j
   var b=(i-1)*3+(j+1)%3
   for k in [a,a+3,b,b,b+3,a+3]:
    st.add_vertex(vv[k])
 st.generate_normals()
 var m=MeshInstance3D.new()
 m.mesh=st.commit()
 m.material_override=material
 parent.add_child(m)

func tick(t:float,dt:float,audible:bool):
 gap-=dt
 var dist=10000.
 var nearest=Vector3.ZERO
 for f in flock:
  var bird:Node3D=f[0]
  var i:int=f[3]
  var phase=.091*t+[-.72,-.56,-.39,1.58,1.81,3.8][i]
  var hgt=[9.,8.35,11.3,6.,5.,12.][i]+sin(t*.72+i)*.76
  var radius=46.+8.*sin(i*4.3)
  var loc=Vector3(radius*sin(phase),hgt,-radius*cos(phase)-6.-i*3.)
  loc+=Vector3(13.2*i if i<3 else 0.,0.,0.)
  bird.position=loc
  bird.look_at(loc+Vector3(cos(phase),.048*cos(.72*t+i),sin(phase)))
  bird.rotate_object_local(Vector3.FORWARD,.22+.18*sin(phase*6.+i*1.7))
  var a=15.3*t+i*3.7
  var flap=smoothstep(.04,.77,sin(epoch(t)+i*2.35))
  for j in 2:
   f[1][j].rotation.z=(j*2-1)*(.51*sin(a)*flap+.04*sin(a*.25))
   f[2][j].rotation.z=(j*2-1)*(.46*sin(a-1.11)*flap+.1*sin(a*.15))
  if loc.length()<dist:
   nearest=loc
   dist=loc.length()
 if audible and gap<0.:
  gap=randf_range(24.,48.)
  sound.position=nearest
  sound.pitch_scale=randf_range(.83,1.02)
  sound.play()
func epoch(t):return t*1.39+sin(t*.71)

