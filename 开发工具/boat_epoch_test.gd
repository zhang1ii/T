extends "res://开发工具/boat_wake_test.gd"
# Exercise the signed birth times submitted to the shaders. Headless
# tests inspect the CPU launch mirror, never the dummy GPU's buffer.
const Ocean=preload("res://ocean_swell.gd")
const STEP=1./60.
const START=Vector2(12288.,-12288.)
var archive:Array=[]
var largest_knot:=.0
var largest_drop:=.0

func sample(t:float,speed:float,dt:=STEP):
 clock=t
 nav.speed=speed
 motion.velocity=nav.forward()*nav.speed
 motion.relative_velocity=motion.velocity
 nav.point+=motion.velocity*dt
 camera.position=nav.world(nav.point,3.)
 wake.tick(dt)

func restart():
 wake.clear()
 wake.rng.seed=3107
 nav.point=START
 nav.tern=false
 nav.course=.0

func crossing(center:float,reference:bool):
 restart()
 for j in range(-165,61):
  var t:=center+j*STEP
  sample(t,19.)
  var now:float=t-Ocean.epoch_at(t)
  var bound:float=wake.mist.get_shader_parameter("clock")
  var tip:Vector4=sea_mat.get_shader_parameter("wake_tip")
  var track:PackedVector4Array=sea_mat.get_shader_parameter("wake_track")
  var ages:=PackedFloat64Array()
  for i in wake.count:ages.append(now-track[i].z)
  var active:=wake.pool.visible_instance_count
  for i in active:ages.append(bound-wake.launches[i].a)
  if reference:
   archive.append(ages)
  else:
   var previous:PackedFloat64Array=archive[j+165]
   if previous.size()!=ages.size():
    check(false,"history length at %s"%(t))
    return
   for i in ages.size():
    var err:=absf(ages[i]-previous[i])
    if i<wake.count:largest_knot=maxf(largest_knot,err)
    else:largest_drop=maxf(largest_drop,err)
  if j in [-1,0,1,60]:
   check(absf(now-bound)<.00001 and absf(tip.z-now)<.00001,"shared clock at %s"%t)
   check(wake.count==Wake.KNOTS and track==wake.track and active==Wake.DROPS,"full pool at %s"%t)
   check(ages[0]>=-.00001 and ages[0]<.201 and ages[11]>2.19 and ages[11]<2.401,"continuous knots at %s"%t)
  if j==0:
   var snapshot:=wake.launches.duplicate()
   var path:=wake.track.duplicate()
   var cursor:=wake.cursor
   for k in 10:wake.tick(.0)
   check(wake.track==path and snapshot==wake.launches and cursor==wake.cursor,"freeze at %s"%center)

func sparse(center:float):
 restart()
 for i in range(-210,-135):sample(center+i*STEP,23.)
 for i in range(-135,0):sample(center+i*STEP,2.6)
 var old:=wake.launches.duplicate()
 var cursor:=wake.cursor
 sample(center,2.6)
 var n:=0
 var live:=0
 var failures_here:=0
 var born:float=wake.mist.get_shader_parameter("clock")
 for i in Wake.DROPS:
  if posmod(i-cursor,Wake.DROPS)<posmod(wake.cursor-cursor,Wake.DROPS):continue
  var original:=128.-old[i].a
  var age:=born-wake.launches[i].a
  if original>.82:
   n+=1
   if age<.82:failures_here+=1
  else:
   live+=1
   if absf(original-age)>.00001:failures_here+=1
 check(failures_here==0 and n>180 and live>=1,"sparse expired/live at %s"%center)
 print("SPARSE ",center," expired ",n," live ",live," revived or shifted ",failures_here)
 for i in range(1,62):sample(center+i*STEP,.0)
 check(wake.pool.visible_instance_count==0,"idle spray disappears")
 sample(center+62*STEP,19.)
 check(wake.pool.visible_instance_count>0 and wake.pool.visible_instance_count<16,"restart only shows new launches")
 nav.tern=true
 wake.tick(.0)
 check(wake.pool.visible_instance_count==0 and wake.count==0,"switch at rest")
 sample(center+63*STEP,19.)
 check(wake.count==1 and wake.pool.visible_instance_count>0,"new vessel fresh history")
 sample(center-5.,19.,.0)
 check(wake.pool.visible_instance_count==0 and wake.count==0,"rewind clears old pool")
 sample(center-5.+STEP,19.)
 check(wake.count==1 and wake.pool.visible_instance_count>0 and absf(wake.track[0].z-(123.+STEP))<.00001,"rewind to previous epoch")
 nav.point=-START
 sample(center-5.+2.*STEP,19.)
 check(wake.count==1 and wake.track[0].x<0.,"teleport clears old stern")
 sample(center+600.,19.)
 check(wake.count==1 and wake.pool.visible_instance_count<16,"time skip clears old drops")

func run():
 root.add_child(wake)
 root.add_child(camera)
 sea_mat.shader=load("res://water.gdshader")
 wake.setup(self)
 motion.contacts.fill(1.)
 crossing(64.,true)
 for t in [128.,768.,86400.,604800.]:
  crossing(t,false)
  sparse(t)
 check(largest_knot<.00002 and largest_drop<.00002,"agreement within 20 us")
 print("BOAT EPOCH ",checks," checks ",failures," failures max knot us ",largest_knot*1e6," max drop us ",largest_drop*1e6)
 wake.free()
 camera.free()
 quit(1 if failures else 0)
