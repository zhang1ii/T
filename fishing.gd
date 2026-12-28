extends Node3D
# Inventory keys stay stable even if the labels on the paper change.
const KEYS=["fish_silver","fish_parrot","fish_flying","fish_bonito","fish_amber","fish_pennant"]
const NAMES=["银鳞沙丁","青衣鹦嘴鱼","蓝翼飞鱼","条纹鲣","金背鰤","白帆蝶鱼"]
const WATERS=["近岸","外海"]
const POOLS=[[0,1],[2,3],[4,2,3],[5,2,3]]
const WINDOW=2.6
enum {IDLE, WAITING, BITE}
var phase=IDLE
var age=0.
var delay=0.
var v
var rig=Node3D.new()
var buoys=[]
var rod
var line
var bobber
var ripple
var aim
var landing
var previous_view
var zone=0

func zone_name(k):
 return WATERS[k] if k<2 else v.nav.SHOALS[k-2]

func count(i):
 return v.diary.bag.get(KEYS[i],0)

func collected():
 var seen=0
 for i in KEYS.size():
  if count(i)>0:seen+=1
 return seen

func setup(host):
 v=host
 add_child(rig)
 rig.visible=false
 rod=tube(rig,.014,1.,"a26432")
 rod.mesh.top_radius=.005
 line=tube(rig,.003,1.,"f6edd1")
 bobber=tube(rig,.066,.19,"ff4925")
 tube(bobber,.069,.061,"fff1cc").position.y=.016
 tube(bobber,.014,.15,"ffb43c").position.y=.145
 ripple=MeshInstance3D.new()
 var ring=TorusMesh.new()
 ring.inner_radius=.94
 ring.outer_radius=1.
 ring.rings=24
 ring.ring_segments=6
 ripple.mesh=ring
 ripple.material_override=paint("c1f3df")
 rig.add_child(ripple)
 for i in v.nav.GROUNDS.size():
  var color=["de562c","358e9e"][i]
  var buoy=tube(self,.58,.67,color)
  tube(buoy,.595,.16,"fff0c4")
  tube(buoy,.081,2.1,"50483e").position.y=1.28
  for j in 3:tube(buoy,.25,.24,color if j!=1 else "fff0c4").position.y=1.78+j*.24
  buoys.append(buoy)

func paint(hex):
 var mat=StandardMaterial3D.new()
 mat.albedo_color=Color(hex)
 mat.roughness=.64
 return mat

func tube(parent,r,h,hex):
 var node=MeshInstance3D.new()
 var mesh=CylinderMesh.new()
 mesh.radial_segments=12
 mesh.rings=1
 mesh.top_radius=r
 mesh.bottom_radius=r
 mesh.height=h
 node.mesh=mesh
 node.material_override=paint(hex)
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func span(mesh,a,b):
 var axis=a.direction_to(b)
 var side=axis.cross(Vector3.BACK)
 if side.length_squared()<.001:side=axis.cross(Vector3.RIGHT)
 side=side.normalized()
 mesh.transform=Transform3D(Basis(side,b-a,side.cross(axis)),(a+b)*.5)

func cast():
 var g=v.g
 var n=v.nav
 if n.steering or absf(n.speed)>.01:
  v.say("按 X 停船离舵，再按 G 抛竿")
  return
 if g.sitting or g.pos.y< -2.154 or v.in_talk or v.camera_mode or v.panel or g.changing_seat:
  v.say("站在甲板上，收起相机后按 G 抛竿")
  return
 # Choose open water near the current view, even when looking into the pier.
 var origin=n.point+g.pos.rotated(-n.course)
 for turn in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,PI]:
  aim=g.yaw+turn
  var dir=Vector2.UP.rotated(-n.course-aim)
  landing=origin+dir*6.8
  if n.valid(landing,.8) and n.valid(origin+dir*4.):break
  if turn==PI:
   v.say("离礁石再远一点试试")
   return
 previous_view=Vector2(g.yaw,g.pitch)
 g.player_lock=true
 g.vel=Vector2.ZERO
 g.zoom=false
 g.paused_motion=false
 v.first=0.
 v.remain=0.
 zone=n.fishing_zone()
 phase=WAITING
 delay=randf_range(2.4,5.1)
 age=0.
 rig.visible=true
 update_line()

func cancel():
 if phase==IDLE:return
 phase=IDLE
 rig.visible=false
 v.g.player_lock=false
 v.g.yaw=previous_view.x
 v.g.pitch=previous_view.y

func reel():
 if phase==IDLE:return
 var hooked=phase==BITE
 cancel()
 if not hooked:
  v.say("收早了，等浮漂下沉时再按 G")
  return
 var pool=POOLS[zone]
 # The first visit rewards exploration. Repeats stack after discovering the local fish.
 var fish=pool.pick_random()
 for i in pool:
  if count(i)==0:
   fish=i
   break
 var fresh=count(fish)==0
 v.diary.bag[KEYS[fish]]=mini(count(fish)+1,100000000)
 if v.save():
  v.say(("初遇  " if fresh else "")+NAMES[fish]+"   × %d  ·  B 查看背包"%count(fish),3.3)

func buoy_point(i):
 return v.nav.GROUNDS[i]+Vector2(9,-12)

func tick(dt):
 var g=v.g
 for i in buoys.size():
  var p=buoy_point(i)
  var buoy=buoys[i]
  buoy.visible=p.distance_to(v.nav.point)<1100.
  if buoy.visible:
   buoy.position=v.nav.world(p,g.surface_y(p)+.16)
   buoy.rotation.z=.074*sin(g.clock*1.6+i)
 if phase==IDLE:return
 age+=dt
 if age>=delay+WINDOW:
  cancel()
  v.say("鱼游远了   ·   G 再抛一竿")
  return
 if age>=delay:phase=BITE
 var blend=1.-exp(-dt*11.)
 g.yaw=lerp_angle(g.yaw,aim,blend)
 g.pitch=lerpf(g.pitch,-.29,blend)
 update_line()

func update_line():
 var g=v.g
 var cam=g.camera
 var dip=.11+.06*sin(age*16.) if phase==BITE else .0
 var hand=cam.to_global(Vector3(.24,-.36,-.39))
 var tip=cam.to_global(Vector3(.41,.36+.45*(1.-smoothstep(.0,.54,age))-dip,-2.16))
 var water=v.nav.world(landing,g.surface_y(landing)+.052)
 var t=smoothstep(.0,.67,age)
 bobber.position=tip.lerp(water,t)+Vector3.UP*(sin(PI*t)*.81-dip)
 ripple.visible=age>.67
 ripple.position=water
 ripple.scale=Vector3.ONE*(.17+.39*fposmod(age*(2.5 if phase==BITE else .69),1.))
 span(rod,hand-(tip-hand)*.14,tip)
 span(line,tip,bobber.position+Vector3.UP*.15)
